import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:heart_health_score/features/auth/application/auth_providers.dart';
import 'package:heart_health_score/core/router/app_router.dart';
import 'package:heart_health_score/core/theme/app_colors.dart';
import 'package:heart_health_score/core/widgets/gradient_card.dart';
import 'package:heart_health_score/core/widgets/gradient_text_field.dart';
import 'package:heart_health_score/core/widgets/primary_button.dart';
import 'package:heart_health_score/core/widgets/selectable_chip.dart';
import 'package:heart_health_score/features/onboarding/application/onboarding_providers.dart';
import 'package:heart_health_score/features/onboarding/domain/onboarding_data.dart';
import 'package:heart_health_score/features/onboarding/presentation/onboarding_scaffold.dart';

class ProfileSetupScreen extends ConsumerStatefulWidget {
  const ProfileSetupScreen({super.key});

  @override
  ConsumerState<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends ConsumerState<ProfileSetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _dobController = TextEditingController(); DateTime? _dob;
  final _weightController = TextEditingController();
  final _heightController = TextEditingController();
  BiologicalSex _sex = BiologicalSex.female;

  @override
  void initState() {
    super.initState();
    final draft = ref.read(onboardingControllerProvider);
    final signupName = ref.read(currentUserProvider)?.name ?? '';
    // Draft wins (user may have edited it and come back); otherwise use the
    // name from signup.
    _nameController.text =
    (draft.fullName?.isNotEmpty ?? false) ? draft.fullName! : signupName;

    _nameController.text = draft.fullName ?? '';
    _phoneController.text = draft.phone ?? '';
    _dob = draft.dateOfBirth; if (_dob != null) _dobController.text = _formatDob(_dob!);
    _weightController.text = draft.weightKg?.toString() ?? '';
    _heightController.text = draft.heightCm?.toString() ?? '';
    _sex = draft.sex ?? BiologicalSex.female;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _dobController.dispose();
    _weightController.dispose();
    _heightController.dispose();
    super.dispose();
  }

  String _formatDob(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  Future<void> _pickDob() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dob ?? DateTime(now.year - 30, now.month, now.day),
      firstDate: DateTime(now.year - 120, now.month, now.day),
      // API rejects age < 1 ("age must be between 1 and 120")
      lastDate: DateTime(now.year - 1, now.month, now.day),
      helpText: 'Date of birth',
    );
    if (picked != null) {
      setState(() {
        _dob = picked;
        _dobController.text = _formatDob(picked);
      });
    }
  }
  void _handleContinue() {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    ref.read(onboardingControllerProvider.notifier).updateProfile(
          fullName: _nameController.text.trim(),
          phone: _phoneController.text.trim(),
          sex: _sex,
      dateOfBirth: _dob,
      weightKg: double.tryParse(_weightController.text.trim()),
          heightCm: double.tryParse(_heightController.text.trim()),
        );
    context.push(AppRoutes.dailyActivity);
  }


  @override
  Widget build(BuildContext context) {
    return OnboardingScaffold(
      heading: 'Profile Setup',
      subtitle: 'Configure your baselines for accurate health insights.',
      topBarTitle: 'Create Profile',
      body: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GradientCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LabeledGradientField(
                    label: 'Full Name',
                    child: GradientTextField(
                      controller: _nameController,
                      hintText: 'Enter full name',
                      validator: (value) =>
                          (value == null || value.trim().isEmpty) ? 'Enter your full name' : null,
                    ),
                  ),
                  const SizedBox(height: 22),
                  Text('BIOLOGICAL SEX', style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                    color: AppColors.inputText,
                  )),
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
                  LabeledGradientField(
                    label: 'Date of Birth',
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _pickDob,
                      child: AbsorbPointer(
                        child: GradientTextField(
                          controller: _dobController,
                          hintText: 'DD/MM/YYYY',
                          suffixIcon: const Padding(
                            padding: EdgeInsets.only(right: 16),
                            child: Icon(Icons.calendar_today_outlined, size: 18),
                          ),
                          validator: (_) => _dob == null ? 'Select your date of birth' : null,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  LabeledGradientField(
                    label: 'Mobile Number (optional)',
                    child: GradientTextField(
                      controller: _phoneController,
                      hintText: '10-digit mobile number',
                      keyboardType: TextInputType.phone,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(10),
                      ],
                      validator: (value) {
                        final v = value?.trim() ?? '';
                        if (v.isEmpty) return null; // optional (schema default "")
                        if (v.length != 10) return 'Enter a valid 10-digit number';
                        return null;
                      },
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            GradientCard(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: LabeledGradientField(
                      label: 'Weight',
                      trailingLabel: 'KG',
                      child: GradientTextField(
                        controller: _weightController,
                        hintText: '00',
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(RegExp(r'^\d{0,3}\.?\d{0,1}')),
                        ],
                        validator: (value) {
                          final v = double.tryParse(value?.trim() ?? '');
                          if (v == null) return 'Required';
                          if (v < 5 || v > 300) return 'Enter weight between 5 and 300 kg';
                          return null;
                        },
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: LabeledGradientField(
                      label: 'Height',
                      trailingLabel: 'CM',
                      child: GradientTextField(
                        controller: _heightController,
                        hintText: '00',
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(RegExp(r'^\d{0,3}\.?\d{0,1}')),
                        ],
                        validator: (value) {
                          final v = double.tryParse(value?.trim() ?? '');
                          if (v == null) return 'Required';
                          if (v < 50 || v > 250) return 'Enter height between 50 and 250 cm';
                          return null;
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomButton: PrimaryButton(label: 'Create Profile', onPressed: _handleContinue),
    );
  }
}
