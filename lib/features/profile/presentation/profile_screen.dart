import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:heart_health_score/core/constants/app_assets.dart';
import 'package:heart_health_score/core/router/app_router.dart';
import 'package:heart_health_score/core/theme/app_colors.dart';
import 'package:heart_health_score/core/theme/app_text_styles.dart';
import 'package:heart_health_score/core/utils/app_dates.dart';
import 'package:heart_health_score/core/widgets/gradient_text_field.dart';
import 'package:heart_health_score/core/widgets/selectable_chip.dart';
import 'package:heart_health_score/core/widgets/stepper_field.dart';
import 'package:heart_health_score/features/auth/application/auth_providers.dart';
import 'package:heart_health_score/features/auth/domain/auth_exception.dart';
import 'package:heart_health_score/features/onboarding/domain/onboarding_data.dart';
import 'package:heart_health_score/features/profile/application/profile_providers.dart';
import 'package:heart_health_score/features/profile/domain/profile_data.dart';
import 'package:heart_health_score/features/profile/domain/profile_repository.dart';

const _dash = '—';

/// Figma tokens for this screen.
/// TODO: move into AppColors once the designer's palette is settled.
class _T {
  _T._();
  static const blueStart = Color(0xFFE6EFF9);
  static const blueEnd = Color(0xFFF5F8FC);
  static const border = Color(0xFFDCE6F2);
  static const danger = Color(0xFFC62F3A);
  static const dangerBg = Color(0xFFFDEEEF);
  static const dangerBorder = Color(0xFFF3C6C9);
}

/// Profile tab: one screen, View Mode <-> Edit Mode.
///
/// Data: `GET /me/profile` (via [profileProvider]); Save sends ONE
/// `PATCH /me/profile` with only the fields that changed. Anything the API
/// has no value for shows "—". Nothing is defaulted, derived into a clinical
/// category, or mocked.
///
/// Deliberately NOT shown (no API source): avg steps, "Consistent cycle",
/// status chips (Optimal / Normal / In Range / Active Habit), "Last reading"
/// time, and the "specific hours" sleep/activity inputs (the API stores
/// sleep as 4 buckets and activity as 4 lifestyle types).
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _editing = false;
  bool _saving = false;
  bool _deleting = false;

  // ---- edit draft (populated by _startEdit) ----
  final _nameCtrl = TextEditingController();
  final _weightCtrl = TextEditingController();
  final _heightCtrl = TextEditingController();
  final _dobCtrl = TextEditingController();
  final _ecNameCtrl = TextEditingController();
  final _ecRelationCtrl = TextEditingController();
  final _ecPhoneCtrl = TextEditingController();
  final _ecEmailCtrl = TextEditingController();
  BiologicalSex? _sex;
  DateTime? _dob;
  SleepBand? _sleep;
  ActivityBand? _activity;
  // Stay null until the user touches vitals, so untouched stepper defaults
  // (120/80/72) are never saved as real measurements.
  int? _sbp;
  int? _dbp;
  int? _hr;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _weightCtrl.dispose();
    _heightCtrl.dispose();
    _dobCtrl.dispose();
    _ecNameCtrl.dispose();
    _ecRelationCtrl.dispose();
    _ecPhoneCtrl.dispose();
    _ecEmailCtrl.dispose();

    super.dispose();
  }

  // ------------------------------------------------------------------
  // helpers
  // ------------------------------------------------------------------

  static String _fmt(double? v) {
    if (v == null) return '';
    return v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);
  }

  static String _fmtOrDash(double? v) => v == null ? _dash : _fmt(v);

  static double? _parse(String s) => double.tryParse(s.trim().replaceAll(',', '.'));

  static String _formatDob(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  static bool _sameDay(DateTime? a, DateTime? b) =>
      a != null && b != null && a.year == b.year && a.month == b.month && a.day == b.day;

  static String? _sleepLabel(SleepBand? b) => switch (b) {
    SleepBand.lessThan6 => 'Less than 6 hours',
    SleepBand.sixToEight => '6 – 8 hours',
    SleepBand.eightToTen => '8 – 10 hours',
    SleepBand.moreThan10 => 'More than 10 hours',
    _ => null,
  };

  static String? _activityLabel(ActivityBand? b) => switch (b) {
    ActivityBand.mostlySitting => 'Mostly Sitting',
    ActivityBand.oftenStanding => 'Often Standing',
    ActivityBand.regularlyWalking => 'Regularly Walking',
    ActivityBand.physicallyIntense => 'Physically Intense Work',
    _ => null,
  };

  static String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts[0][0].toUpperCase();
    return (parts[0][0] + parts[1][0]).toUpperCase();
  }

  static String _subtitle(UserProfile? p) {
    final sex = ProfileWire.sex(p?.biologicalSex);
    final age = p?.age;
    if (sex == null && age == null) return _dash;
    return [if (sex != null) sex, if (age != null) '$age'].join(', ');
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _launch(Uri uri) async {
    try {
      if (!await launchUrl(uri)) _toast("Couldn't open this on your device.");
    } catch (_) {
      _toast("Couldn't open this on your device.");
    }
  }

  // ------------------------------------------------------------------
  // edit mode
  // ------------------------------------------------------------------

  void _startEdit(UserProfile p, String name) {
    _nameCtrl.text = name;
    _weightCtrl.text = _fmt(p.weightKg);
    _heightCtrl.text = _fmt(p.heightCm);
    _sex = p.biologicalSex;
    _dob = p.dateOfBirth;
    _dobCtrl.text = _dob == null ? '' : _formatDob(_dob!);
    _sleep = p.sleepBand;
    _activity = p.activityBand;
    _sbp = p.sbp;
    _dbp = p.dbp;
    _hr = p.restingHr;
    final ec = p.emergencyContact;
    _ecNameCtrl.text = ec.name;
    _ecRelationCtrl.text = ec.relation;
    _ecPhoneCtrl.text = ec.phone;
    _ecEmailCtrl.text = ec.email;
    setState(() => _editing = true);
  }

  void _cancelEdit() => setState(() => _editing = false);

  Future<void> _pickDob() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dob ?? DateTime(now.year - 30, now.month, now.day),
      firstDate: DateTime(now.year - 120, now.month, now.day),
      // The API rejects age < 1 ("age must be between 1 and 120").
      lastDate: DateTime(now.year - 1, now.month, now.day),
      helpText: 'Date of birth',
    );
    if (picked != null) {
      setState(() {
        _dob = picked;
        _dobCtrl.text = _formatDob(picked);
      });
    }
  }

  Future<void> _onSave(UserProfile profile, String currentName) async {
    FocusScope.of(context).unfocus();
    final fields = <String, Object?>{};

    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      _toast('Enter your full name.');
      return;
    }
    if (name != currentName) fields[ProfileKeys.name] = name;

    // Only send sex if the user picked one and it differs from the server's.
    if (_sex != null && _sex != profile.biologicalSex) {
      fields[ProfileKeys.biologicalSex] = ProfileWire.sex(_sex);
    }

    if (_dob == null) {
      _toast('Select your date of birth.');
      return;
    }
    final age = ageFromDob(_dob!);
    if (age < 1 || age > 120) {
      _toast('Enter a valid date of birth.');
      return;
    }
    if (!_sameDay(_dob, profile.dateOfBirth)) {
      fields[ProfileKeys.dateOfBirth] = toApiDate(_dob!);
    }

    // Same ranges as Profile Setup, inside the API's own limits.
    final weight = _parse(_weightCtrl.text);
    if (weight == null || weight < 20 || weight > 300) {
      _toast('Enter a weight between 20 and 300 kg.');
      return;
    }
    if (weight != profile.weightKg) fields[ProfileKeys.weightKg] = weight;

    final height = _parse(_heightCtrl.text);
    if (height == null || height < 100 || height > 250) {
      _toast('Enter a height between 100 and 250 cm.');
      return;
    }
    if (height != profile.heightCm) fields[ProfileKeys.heightCm] = height;

    // null clears the answer on the server, which is how a deselected chip
    // is saved.
    if (_sleep != profile.sleepBand) {
      fields[ProfileKeys.sleepOption] = ProfileWire.sleep(_sleep);
    }
    if (_activity != profile.activityBand) {
      fields[ProfileKeys.activityOption] = ProfileWire.activity(_activity);
    }

    // The server validates the merged profile, so a half blood-pressure
    // reading is rejected: always send sbp and dbp together.
    if ((_sbp != profile.sbp || _dbp != profile.dbp) && _sbp != null && _dbp != null) {
      if (_sbp! <= _dbp!) {
        _toast('Systolic should be higher than diastolic.');
        return;
      }
      fields[ProfileKeys.sbp] = _sbp;
      fields[ProfileKeys.dbp] = _dbp;
    }
    if (_hr != profile.restingHr) fields[ProfileKeys.restingHr] = _hr;
    final ec = EmergencyContact(
      name: _ecNameCtrl.text.trim(),
      relation: _ecRelationCtrl.text.trim(),
      phone: _ecPhoneCtrl.text.trim(),
      email: _ecEmailCtrl.text.trim(),
    );
    if (ec.phone.isNotEmpty && ec.phone.replaceAll(RegExp(r'\D'), '').length < 7) {
      _toast('Enter a valid emergency contact phone number.');
      return;
    }
    if (ec.email.isNotEmpty &&
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(ec.email)) {
      _toast('Enter a valid emergency contact email.');
      return;
    }
    if (ec != profile.emergencyContact) {
      fields[ProfileKeys.emergencyContact] = ec.toJson();
    }
    if (fields.isEmpty) {
      setState(() => _editing = false);
      return;
    }
    setState(() => _saving = true);
    try {
      await ref.read(profileProvider.notifier).patch(fields);
      if (mounted) setState(() => _editing = false);
      _toast('Profile updated');
    } on ProfileException catch (e) {
      _toast(e.message);
    } catch (_) {
      _toast('Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  // ------------------------------------------------------------------
  // delete account
  // ------------------------------------------------------------------

  Future<void> _onDeleteTap() async {
    final password = await showDialog<String>(
      context: context,
      builder: (_) => const _DeleteAccountDialog(),
    );
    if (password == null || !mounted) return;

    setState(() => _deleting = true);
    try {
      await ref.read(authRepositoryProvider).deleteAccount(password: password);
      if (!mounted) return;
      ref.read(currentUserProvider.notifier).state = null;
      context.go(AppRoutes.auth);
    } on AuthException catch (e) {
      _toast(e.message);
    } catch (_) {
      _toast('Could not delete your account. Please try again.');
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  // ------------------------------------------------------------------
  // build
  // ------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final profileAsync = ref.watch(profileProvider);
    final name = user?.name ?? '';

    return Scaffold(
      backgroundColor: AppColors.scaffoldBackground,
      body: SafeArea(
        bottom: false,
        child: profileAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => _ErrorState(
            message: error is ProfileException ? error.message : "Couldn't load your profile.",
            onRetry: () => ref.read(profileProvider.notifier).refresh(),
          ),
          data: (profile) {
            final canEdit = profile != null;
            return RefreshIndicator(
              onRefresh: () => ref.read(profileProvider.notifier).refresh(),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 120),
                children: [
                  _TitleBar(
                    editing: _editing,
                    saving: _saving,
                    enabled: canEdit,
                    onEdit: () => _startEdit(profile!, name),
                    onCancel: _cancelEdit,
                    onSave: () => _onSave(profile!, name),
                  ),
                  const SizedBox(height: 16),
                  _IdentityCard(
                    initials: _initials(name),
                    name: name.isEmpty ? _dash : name,
                    subtitle: _subtitle(profile),
                    synced: canEdit,
                  ),
                  const SizedBox(height: 16),
                  if (!canEdit) ...[
                    _SetupBanner(onTap: () => context.push(AppRoutes.profileSetup)),
                    const SizedBox(height: 16),
                  ],
                  if (_editing)
                    ..._editSections()
                  else
                    ..._viewSections(profile, name),
                  const SizedBox(height: 16),
                  _AccountCard(deleting: _deleting, onDelete: _onDeleteTap),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  // ------------------------------------------------------------------
  // View Mode
  // ------------------------------------------------------------------
  List<Widget> _emergencySection(UserProfile? p) {
    final ec = p?.emergencyContact ?? const EmergencyContact();
    String orDash(String s) => s.isEmpty ? _dash : s;

    return [
      const SizedBox(height: 16),
      _SectionCard(
        title: 'EMERGENCY CONTACT',
        subtitle: 'Designated primary responder',
        children: [
          _TileRow(
            left: _InfoTile(
              label: 'CONTACT NAME',
              child: _BigText(orDash(ec.name), size: 15),
            ),
            right: _InfoTile(
              label: 'RELATIONSHIP',
              child: _BigText(orDash(ec.relation), size: 15),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: _InfoTile(
              label: 'PHONE NUMBER',
              actionLabel: ec.phone.isEmpty ? null : 'Call',
              onAction: () => _launch(
                Uri(scheme: 'tel', path: ec.phone.replaceAll(RegExp(r'[^\d+]'), '')),
              ),
              child: _BigText(orDash(ec.phone), size: 17),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: _InfoTile(
              label: 'EMAIL ADDRESS',
              actionLabel: ec.email.isEmpty ? null : 'Email',
              onAction: () => _launch(Uri(scheme: 'mailto', path: ec.email)),
              child: _BigText(orDash(ec.email), size: 17),
            ),
          ),
        ],
      ),
    ];
  }

  List<Widget> _viewSections(UserProfile? p, String name) {
    final sex = p?.biologicalSex;
    final sexText = ProfileWire.sex(sex);
    final bp = (p?.sbp != null && p?.dbp != null) ? '${p!.sbp} / ${p.dbp}' : null;
    final hr = p?.restingHr;

    return [
      _SectionCard(
        title: 'PERSONAL & LIFESTYLE BASELINES',
        subtitle: 'Physical metrics & daily habits',
        children: [
          _TileRow(
            left: _InfoTile(
              label: 'FULL NAME',
              child: _BigText(name.isEmpty ? _dash : name, size: 15),
            ),
            right: _InfoTile(
              label: 'BIOLOGICAL SEX',
              child: Row(
                children: [
                  if (sex != null) ...[
                    Icon(
                      sex == BiologicalSex.female ? Icons.female : Icons.male,
                      size: 16,
                      color: AppColors.accentColor,
                    ),
                    const SizedBox(width: 4),
                  ],
                  Flexible(child: _BigText(sexText ?? _dash, size: 15)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          _TileRow(
            left: _InfoTile(
              label: 'WEIGHT',
              child: _BigText(_fmtOrDash(p?.weightKg), unit: p?.weightKg == null ? null : 'kg', size: 20),
            ),
            right: _InfoTile(
              label: 'HEIGHT & BMI',
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _BigText(_fmtOrDash(p?.heightCm),
                      unit: p?.heightCm == null ? null : 'cm', size: 20),
                  if (p?.bmi != null) _Chip('${p!.bmi!.toStringAsFixed(1)} BMI'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          _HabitCard(
            asset: AppAssets.sleep,
            fallbackIcon: Icons.bedtime_outlined,
            title: 'Daily Sleep',
            value: _sleepLabel(p?.sleepBand) ?? _dash,
            caption: p?.sleepBand == null ? null : 'per night',
          ),
          const SizedBox(height: 12),
          _HabitCard(
            asset: AppAssets.physicalActivity,
            fallbackIcon: Icons.directions_walk,
            title: 'Physical Activity',
            value: _activityLabel(p?.activityBand) ?? _dash,
          ),
        ],
      ),
      const SizedBox(height: 16),
      _SectionCard(
        title: 'CLINICAL VITALS & HEALTH DATA',
        subtitle: 'Readings & record management',
        children: [
          _HabitCard(
            asset: AppAssets.bloodPressure,
            fallbackIcon: Icons.favorite,
            title: 'Blood Pressure',
            value: bp ?? _dash,
            unit: bp == null ? null : 'mmHg',
            valueSize: 22,
          ),
          const SizedBox(height: 12),
          _HeartRateCard(bpm: hr),
        ],
      ),
      ..._emergencySection(p),
    ];
  }

  // ------------------------------------------------------------------
  // Edit Mode
  // ------------------------------------------------------------------
  Widget _emergencyEditCard() {
    return _EditCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'EMERGENCY CONTACT',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.4,
              color: AppColors.inputText,
            ),
          ),
          const SizedBox(height: 18),
          LabeledGradientField(
            label: 'Contact Name',
            child: _EditField(controller: _ecNameCtrl, hintText: 'Enter contact name'),
          ),
          const SizedBox(height: 22),
          LabeledGradientField(
            label: 'Relationship',
            child: _EditField(controller: _ecRelationCtrl, hintText: 'e.g. Spouse'),
          ),
          const SizedBox(height: 22),
          LabeledGradientField(
            label: 'Phone Number',
            child: _EditField(
              controller: _ecPhoneCtrl,
              hintText: 'Enter phone number',
              keyboardType: TextInputType.phone,
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9+\-() ]'))],
            ),
          ),
          const SizedBox(height: 22),
          LabeledGradientField(
            label: 'Email Address',
            child: _EditField(
              controller: _ecEmailCtrl,
              hintText: 'Enter email address',
              keyboardType: TextInputType.emailAddress,
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _editSections() {
    return [
      _EditCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LabeledGradientField(
              label: 'Full Name',
              child: _EditField(
                controller: _nameCtrl,
                hintText: 'Enter full name',
              ),
            ),
            const SizedBox(height: 22),
            Text(
              'BIOLOGICAL SEX',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
                color: AppColors.inputText,
              ),
            ),
            const SizedBox(height: 10),
            SegmentedSelector(
              leftLabel: 'Female',
              rightLabel: 'Male',
              leftIcon: Icons.female,
              rightIcon: Icons.male,
              isLeftSelected: _sex == BiologicalSex.female,
              onChanged: (isFemale) => setState(() {
                _sex = isFemale ? BiologicalSex.female : BiologicalSex.male;
              }),
            ),
            const SizedBox(height: 22),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: LabeledGradientField(
                    label: 'Weight',
                    trailingLabel: 'KG',
                    child: _EditField(
                      controller: _weightCtrl,
                      hintText: '00',
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'^\d{0,3}\.?\d{0,1}')),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: LabeledGradientField(
                    label: 'Height',
                    trailingLabel: 'CM',
                    child: _EditField(
                      controller: _heightCtrl,
                      hintText: '00',
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'^\d{0,3}\.?\d{0,1}')),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            // The API stores date_of_birth, not age.
            LabeledGradientField(
              label: 'Date of Birth',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _pickDob,
                child: AbsorbPointer(
                  child: _EditField(
                    controller: _dobCtrl,
                    hintText: 'DD/MM/YYYY',
                    suffixIcon: const Padding(
                      padding: EdgeInsets.only(right: 16),
                      child: Icon(Icons.calendar_today_outlined, size: 18),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      _EditCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _EditHeader(
              asset: AppAssets.sleep,
              fallbackIcon: Icons.bedtime_outlined,
              title: 'How many hours do you sleep daily?',
            ),
            const SizedBox(height: 18),
            _ChipGrid<SleepBand>(
              items: const {
                SleepBand.lessThan6: 'Less than 6h',
                SleepBand.sixToEight: '6 - 8 hours',
                SleepBand.eightToTen: '8 - 10 hours',
                SleepBand.moreThan10: 'More than 10h',
              },
              selected: _sleep,
              // Tapping the selected chip again clears the answer.
              onSelected: (b) => setState(() => _sleep = _sleep == b ? null : b),
            ),
            const SizedBox(height: 22),
            _EditHeader(
              asset: AppAssets.physicalActivity,
              fallbackIcon: Icons.directions_walk,
              title: 'How active are you?',
            ),
            const SizedBox(height: 18),
            _ChipGrid<ActivityBand>(
              items: const {
                ActivityBand.mostlySitting: 'Mostly Sitting',
                ActivityBand.oftenStanding: 'Often Standing',
                ActivityBand.regularlyWalking: 'Regularly Walking',
                ActivityBand.physicallyIntense: 'Physically Intense Work',
              },
              selected: _activity,
              onSelected: (b) => setState(() => _activity = _activity == b ? null : b),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      _EditCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _EditHeader(
              asset: AppAssets.bloodPressure,
              fallbackIcon: Icons.favorite,
              title: 'BLOOD PRESSURE',
            ),
            const SizedBox(height: 18),
            LayoutBuilder(
              builder: (context, constraints) {
                final systolic = StepperField(
                  label: 'Systolic',
                  value: _sbp ?? 120,
                  unit: 'mmHg',
                  min: 70,
                  max: 220,
                  onChanged: (v) => setState(() {
                    _sbp = v;
                    _dbp ??= 80; // always saved as a pair
                  }),
                );
                final diastolic = StepperField(
                  label: 'Diastolic',
                  value: _dbp ?? 80,
                  unit: 'mmHg',
                  min: 40,
                  max: 140,
                  onChanged: (v) => setState(() {
                    _dbp = v;
                    _sbp ??= 120;
                  }),
                );

                // Very narrow card (small phone / large font scale): stack them.
                if (constraints.maxWidth < 240) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [systolic, const SizedBox(height: 16), diastolic],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: systolic),
                    const SizedBox(width: 12),
                    Expanded(child: diastolic),
                  ],
                );
              },
            ),
            const SizedBox(height: 22),
            Row(
              children: [
                _AssetBadge(
                  asset: AppAssets.restingHeartRate,
                  fallbackIcon: Icons.favorite,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'RESTING HEART RATE',
                      style: AppTextStyles.sectionLabel.copyWith(fontSize: 15),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text('${_hr ?? 72} ', style: AppTextStyles.statValue),
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    'BPM',
                    style: AppTextStyles.chipLabel.copyWith(color: AppColors.accentColor),
                  ),
                ),
              ],
            ),
            Slider(
              value: (_hr ?? 72).toDouble().clamp(40, 180),
              min: 40,
              max: 180,
              onChanged: (v) => setState(() => _hr = v.round()),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('40', style: AppTextStyles.hint),
                Text('110', style: AppTextStyles.hint),
                Text('180', style: AppTextStyles.hint),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),   // add this
      _emergencyEditCard(),
    ];
  }
}

// ======================================================================
// Private widgets
// ======================================================================

class _TitleBar extends StatelessWidget {
  const _TitleBar({
    required this.editing,
    required this.saving,
    required this.enabled,
    required this.onEdit,
    required this.onCancel,
    required this.onSave,
  });

  final bool editing;
  final bool saving;
  final bool enabled;
  final VoidCallback onEdit;
  final VoidCallback onCancel;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text('Profile', style: FitnessTextStyles.sectionHeading),
        const Spacer(),
        if (editing && !saving)
          TextButton(
            onPressed: onCancel,
            child: Text('Cancel', style: AppTextStyles.linkText),
          ),
        Material(
          color: AppColors.successGreen.withOpacity(enabled ? 0.12 : 0.05),
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: (!enabled || saving) ? null : (editing ? onSave : onEdit),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: saving
                  ? SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.greenText),
              )
                  : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!editing) ...[
                    Icon(Icons.edit_outlined, size: 16, color: AppColors.successGreen),
                    const SizedBox(width: 6),
                  ],
                  Text(
                    editing ? 'Save' : 'Edit Mode',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.successGreen,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _IdentityCard extends StatelessWidget {
  const _IdentityCard({
    required this.initials,
    required this.name,
    required this.subtitle,
    required this.synced,
  });

  final String initials;
  final String name;
  final String subtitle;
  final bool synced;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _T.border),
      ),
      child: Row(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: AppColors.successGreen.withOpacity(0.15),
                child: Text(
                  initials,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 18,
                    color: AppColors.inputText,
                  ),
                ),
              ),
              if (synced)
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      color: const Color(0xFF22C55E),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppColors.inputText,
                  ),
                ),
                const SizedBox(height: 2),
                Text(subtitle, style: AppTextStyles.hint),
              ],
            ),
          ),
          if (synced) const _Chip('Synced', green: true),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.subtitle,
    required this.children,
  });

  final String title;
  final String subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_T.blueStart, _T.blueEnd],
        ),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: _T.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.4,
              color: AppColors.inputText,
            ),
          ),
          const SizedBox(height: 2),
          Text(subtitle, style: AppTextStyles.hint),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Divider(height: 1, color: _T.border),
          ),
          ...children,
        ],
      ),
    );
  }
}

class _EditCard extends StatelessWidget {
  const _EditCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_T.blueStart, _T.blueEnd],
        ),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: _T.border),
      ),
      child: child,
    );
  }
}

/// Transparent outlined input for edit mode, so the card gradient shows through.
class _EditField extends StatelessWidget {
  const _EditField({
    required this.controller,
    required this.hintText,
    this.keyboardType,
    this.inputFormatters,
    this.suffixIcon,
  });

  final TextEditingController controller;
  final String hintText;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final Widget? suffixIcon;

  static OutlineInputBorder _border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: color, width: width),
      );

  @override
  Widget build(BuildContext context) {
    final base = AppColors.unselectedChipBorder.withOpacity(0.4);
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      style: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: AppColors.inputText,
      ),
      decoration: InputDecoration(
        filled: false, // overrides any theme-level fill
        isDense: true,
        hintText: hintText,
        hintStyle: TextStyle(color: AppColors.hintText),
        suffixIcon: suffixIcon,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: _border(base),
        enabledBorder: _border(base),
        focusedBorder: _border(AppColors.accentColor, 1.5),
      ),
    );
  }
}

class _TileRow extends StatelessWidget {
  const _TileRow({required this.left, required this.right});

  final Widget left;
  final Widget right;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: left),
          const SizedBox(width: 12),
          Expanded(child: right),
        ],
      ),
    );
  }
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({
    required this.label,
    required this.child,
    this.actionLabel,
    this.onAction,
  });

  final String label;
  final Widget child;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _T.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              if (actionLabel != null)
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onAction,
                  child: Text(
                    actionLabel!,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.assessmentGreen,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}

class _BigText extends StatelessWidget {
  const _BigText(this.value, {this.unit, this.size = 20});

  final String value;
  final String? unit;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: value,
            style: TextStyle(
              fontSize: size,
              fontWeight: FontWeight.w800,
              color: AppColors.inputText,
            ),
          ),
          if (unit != null)
            TextSpan(
              text: ' $unit',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AppColors.textSecondary,
              ),
            ),
        ],
      ),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(this.text, {this.green = false});

  final String text;
  final bool green;

  @override
  Widget build(BuildContext context) {
    final color = green ? AppColors.successGreen : AppColors.accentColor;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.35)),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: color),
      ),
    );
  }
}

class _AssetBadge extends StatelessWidget {
  const _AssetBadge({required this.asset, required this.fallbackIcon});

  final String asset;
  final IconData fallbackIcon;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 40,
      height: 40,
      child: Image.asset(
        asset,
        errorBuilder: (context, error, stackTrace) =>
            Icon(fallbackIcon, color: AppColors.successGreen, size: 20),
      ),
    );
  }
}

class _HabitCard extends StatelessWidget {
  const _HabitCard({
    required this.asset,
    required this.fallbackIcon,
    required this.title,
    required this.value,
    this.unit,
    this.caption,
    this.valueSize = 17,
  });

  final String asset;
  final IconData fallbackIcon;
  final String title;
  final String value;
  final String? unit;
  final String? caption;
  final double valueSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _T.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _AssetBadge(asset: asset, fallbackIcon: fallbackIcon),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.inputText,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Flexible(child: _BigText(value, unit: unit, size: valueSize)),
              if (caption != null) ...[
                const SizedBox(width: 8),
                Text(caption!, style: AppTextStyles.hint),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _HeartRateCard extends StatelessWidget {
  const _HeartRateCard({required this.bpm});

  final int? bpm;

  @override
  Widget build(BuildContext context) {
    final progress = bpm == null ? 0.0 : ((bpm! - 40) / 140).clamp(0.0, 1.0);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _T.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _AssetBadge(asset: AppAssets.restingHeartRate, fallbackIcon: Icons.favorite),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Resting Heart Rate',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.inputText,
                  ),
                ),
              ),
              Text(
                bpm == null ? _dash : '$bpm BPM',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: AppColors.accentColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: _T.border,
              color: AppColors.greenText,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('40 bpm', style: AppTextStyles.hint),
              Text('Resting (60-100)', style: AppTextStyles.hint),
              Text('180 bpm', style: AppTextStyles.hint),
            ],
          ),
        ],
      ),
    );
  }
}

class _EditHeader extends StatelessWidget {
  const _EditHeader({
    required this.asset,
    required this.fallbackIcon,
    required this.title,
  });

  final String asset;
  final IconData fallbackIcon;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _AssetBadge(asset: asset, fallbackIcon: fallbackIcon),
        const SizedBox(width: 14),
        Expanded(
          child: Text(
            title,
            style: AppTextStyles.cardTitle.copyWith(fontSize: 16, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

class _ChipGrid<T> extends StatelessWidget {
  const _ChipGrid({
    required this.items,
    required this.selected,
    required this.onSelected,
  });

  final Map<T, String> items;
  final T? selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 2.6,
      children: items.entries.map((entry) {
        return SelectableChip(
          label: entry.value,
          selected: selected == entry.key,
          onTap: () => onSelected(entry.key),
        );
      }).toList(),
    );
  }
}

class _AccountCard extends StatelessWidget {
  const _AccountCard({required this.deleting, required this.onDelete});

  final bool deleting;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _T.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'ACCOUNT MANAGEMENT',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: _T.dangerBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: _T.dangerBorder),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Delete Account',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppColors.inputText,
                        ),
                      ),
                      const SizedBox(height: 4),
                      // ASSUMPTION (needs privacy sign-off): DELETE /auth/me
                      // removes the login and sessions only; health records
                      // are kept. The copy says exactly that.
                      Text(
                        'Removes your login and signs you out. '
                            'Health records already saved are kept.',
                        style: AppTextStyles.hint,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                OutlinedButton.icon(
                  onPressed: deleting ? null : onDelete,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _T.danger,
                    side: const BorderSide(color: _T.dangerBorder),
                    backgroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                  icon: deleting
                      ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                      : const Icon(Icons.delete_outline, size: 18),
                  label: const Text('Delete'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DeleteAccountDialog extends StatefulWidget {
  const _DeleteAccountDialog();

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  final _controller = TextEditingController();
  bool _obscure = true;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Delete account?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'This deletes your login and signs you out everywhere. '
                'Previously recorded health data is kept and is not erased. '
                'Enter your password to confirm.',
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _controller,
            obscureText: _obscure,
            autofocus: true,
            decoration: InputDecoration(
              labelText: 'Password',
              suffixIcon: IconButton(
                icon: Icon(_obscure ? Icons.visibility_off : Icons.visibility),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
            ),
            onChanged: (_) => setState(() {}),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: _controller.text.isEmpty
              ? null
              : () => Navigator.of(context).pop(_controller.text),
          style: TextButton.styleFrom(foregroundColor: _T.danger),
          child: const Text('Delete'),
        ),
      ],
    );
  }
}

class _SetupBanner extends StatelessWidget {
  const _SetupBanner({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.accentColor.withOpacity(0.08),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          const Expanded(
            child: Text("Your profile isn't set up yet. Complete it to see and edit your details."),
          ),
          TextButton(onPressed: onTap, child: const Text('Set up')),
        ],
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            OutlinedButton(onPressed: onRetry, child: const Text('Try again')),
          ],
        ),
      ),
    );
  }
}