import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:heart_health_score/core/theme/app_colors.dart';
import 'package:heart_health_score/features/profile/application/profile_providers.dart';
import 'package:heart_health_score/features/profile/domain/profile_data.dart';
import 'package:heart_health_score/features/profile/domain/profile_repository.dart';

enum _Channel { email, push }

/// Reminder tab. Top card edits `notification_preferences` via
/// `PATCH /me/profile` (saved immediately on change). The reminders list
/// is empty-state only until its backend endpoint exists.
class ReminderScreen extends ConsumerStatefulWidget {
  const ReminderScreen({super.key});

  @override
  ConsumerState<ReminderScreen> createState() => _ReminderScreenState();
}

class _ReminderScreenState extends ConsumerState<ReminderScreen> {
  /// Values being saved right now, shown optimistically in the dropdowns.
  final Map<_Channel, bool> _pending = {};

  bool _valueOf(UserProfile? p, _Channel c) =>
      _pending[c] ??
          (c == _Channel.email ? p?.emailNotifications : p?.pushNotifications) ??
          true;

  Future<void> _save(_Channel channel, bool value) async {
    final profile = ref.read(profileProvider).valueOrNull;
    if (profile == null) return;

    setState(() => _pending[channel] = value);

    final email = channel == _Channel.email ? value : _valueOf(profile, _Channel.email);
    final push = channel == _Channel.push ? value : _valueOf(profile, _Channel.push);

    try {
      // Both keys are always sent so a partial object can't clear the other one.
      await ref.read(profileProvider.notifier).patch({
        ProfileKeys.notificationPreferences: {'email': email, 'push': push},
      });
    } on ProfileException catch (e) {
      _showError(e.message);
    } catch (_) {
      _showError("Couldn't update your preferences. Please try again.");
    } finally {
      if (mounted) setState(() => _pending.remove(channel));
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(profileProvider);
    final profile = profileAsync.valueOrNull;
    final enabled = profile != null;

    return Scaffold(
      backgroundColor: AppColors.scaffoldBackground,
      body: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Reminders Preferences', style: FitnessTextStyles.sectionHeading),
              const SizedBox(height: 20),
              if (profileAsync.isLoading && profile == null)
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: LinearProgressIndicator(minHeight: 2),
                ),
              if (profileAsync.hasError && profile == null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          "Couldn't load your preferences.",
                          style: FitnessTextStyles.statTarget,
                        ),
                      ),
                      TextButton(
                        onPressed: () => ref.read(profileProvider.notifier).refresh(),
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              Container(
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: AppColors.cardBorder),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
                child: Column(
                  children: [
                    _PreferenceRow(
                      iconPath: 'assets/icons/mail.png',
                      title: 'Receive Email Notifications',
                      subtitle: 'Weekly health digests & lab summary reports',
                      value: _valueOf(profile, _Channel.email),
                      onChanged: enabled && !_pending.containsKey(_Channel.email)
                          ? (v) => _save(_Channel.email, v)
                          : null,
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Divider(height: 1, color: AppColors.cardBorder),
                    ),
                    _PreferenceRow(
                      iconPath: 'assets/icons/push.png',
                      title: 'Receive Push Notifications',
                      subtitle: 'Instant vital alerts & check-in prompts',
                      value: _valueOf(profile, _Channel.push),
                      onChanged: enabled && !_pending.containsKey(_Channel.push)
                          ? (v) => _save(_Channel.push, v)
                          : null,
                    ),
                  ],
                ),
              ),
              const Expanded(child: _NoRemindersState()),
            ],
          ),
        ),
      ),
    );
  }
}

class _PreferenceRow extends StatelessWidget {
  const _PreferenceRow({
    required this.iconPath,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String iconPath;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 56,
          height: 56,
          alignment: Alignment.center,
          child: Image.asset(iconPath, fit: BoxFit.contain),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: FitnessTextStyles.body.copyWith(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(subtitle, style: FitnessTextStyles.statTarget),
            ],
          ),
        ),
        const SizedBox(width: 10),
        _YesNoDropdown(value: value, onChanged: onChanged),
      ],
    );
  }
}

class _YesNoDropdown extends StatelessWidget {
  const _YesNoDropdown({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.inputFieldBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.inputFieldBorder),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<bool>(
          value: value,
          isDense: true,
          borderRadius: BorderRadius.circular(14),
          dropdownColor: AppColors.white,
          icon: const Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.textSecondary),
          style: FitnessTextStyles.body.copyWith(fontSize: 16, fontWeight: FontWeight.w600),
          items: const [
            DropdownMenuItem(value: true, child: Text('Yes')),
            DropdownMenuItem(value: false, child: Text('No')),
          ],
          onChanged: onChanged == null
              ? null
              : (v) {
            if (v != null && v != value) onChanged!(v);
          },
        ),
      ),
    );
  }
}

class _NoRemindersState extends StatelessWidget {
  const _NoRemindersState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset('assets/icons/no_reminders.png', width: 56, height: 56),
          const SizedBox(height: 10),
          Text(
            'No Reminders yet',
            style: FitnessTextStyles.body.copyWith(
              fontSize: 16,
              fontWeight: FontWeight.w500,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}