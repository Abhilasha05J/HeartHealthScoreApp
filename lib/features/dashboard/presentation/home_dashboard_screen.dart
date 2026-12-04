import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:heart_health_score/features/dashboard/presentation/widgets/dashboard_insights_section.dart';
import 'package:heart_health_score/features/dashboard/presentation/widgets/domain_summary_card.dart';
import 'package:heart_health_score/core/theme/app_colors.dart';
import 'package:heart_health_score/core/theme/app_text_styles.dart';
import 'package:heart_health_score/app_root.dart';
import 'package:heart_health_score/features/auth/application/auth_providers.dart';
import 'package:heart_health_score/features/dashboard/application/dashboard_providers.dart';
import 'package:heart_health_score/features/dashboard/presentation/widgets/rewards_milestone_section.dart';
import 'package:heart_health_score/features/dashboard/presentation/widgets/score_history_sheet.dart';
import 'package:heart_health_score/features/dashboard/presentation/widgets/weekly_achievements_section.dart';
import 'package:heart_health_score/features/profile/application/profile_providers.dart';
import 'package:heart_health_score/features/profile/domain/profile_repository.dart';
import 'package:heart_health_score/features/wearable/application/wearable_providers.dart';
import 'package:heart_health_score/features/wearable/domain/wearable_models.dart' show WearableConnectionStatus;
import 'package:heart_health_score/core/router/app_router.dart';
import 'package:heart_health_score/features/ecg/presentation/ecg_report_sheet.dart';
import 'package:heart_health_score/features/profile/domain/profile_data.dart';
import 'widgets/burden_breakdown_chart.dart';
import 'widgets/condition_card.dart';
import 'widgets/health_score_card.dart';
import 'package:heart_health_score/features/dashboard/domain/dashboard_data.dart';
import 'package:heart_health_score/features/ecg/application/ecg_providers.dart';
import 'package:heart_health_score/features/ecg/domain/ecg_entities.dart';

class HomeDashboardScreen extends ConsumerStatefulWidget {
  const HomeDashboardScreen({super.key});

  @override
  ConsumerState<HomeDashboardScreen> createState() => _HomeDashboardScreenState();
}

class _HomeDashboardScreenState extends ConsumerState<HomeDashboardScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Re-read Health Connect when the app returns to the foreground.
  /// refresh() is a no-op unless already connected, so this never
  /// triggers a permission dialog.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(wearableControllerProvider.notifier).refresh();
    }
  }
  Future<void> _startEcg(DashboardData data) async {
    // Real data from GET /me/profile (already cached by profileProvider).
    UserProfile? profile;
    try {
      profile = await ref.read(profileProvider.future);
    } on ProfileException catch (e) {
      _showEcgSnack(e.message);
      return;
    } catch (_) {
      _showEcgSnack("Couldn't load your profile. Please try again.");
      return;
    }
    if (!mounted) return;

    final missing = <String>[
      if (profile?.biologicalSex == null) 'gender',
      if (profile?.age == null) 'date of birth',
      if (profile?.heightCm == null) 'height',
      if (profile?.weightKg == null) 'weight',
    ];
    if (profile == null || missing.isNotEmpty) {
      await _showIncompleteProfileDialog(missing, notSetUp: profile == null);
      return;
    }

    final user = ref.read(currentUserProvider);
    final userName = user?.name ?? '';

    ref.read(ecgControllerProvider.notifier).startTest(
      EcgPatientData.fromFullName(
        // Patient ID from the backend (GET /me/profile -> patient_id);
        // falls back to the signed-in user's id.
        patientId: profile.patientId ?? (user != null ? '${user.id}' : ''),
        fullName: userName.isNotEmpty ? userName : data.profileName,
        age: profile.age!,
        gender: ProfileWire.sex(profile.biologicalSex)!, // 'Female' / 'Male'
        heightCm: profile.heightCm!, // already cm
        weightKg: profile.weightKg!, // already kg
      ),
    );
  }

  void _showEcgSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  static String _joinWords(List<String> words) => words.length <= 1
      ? words.join()
      : '${words.sublist(0, words.length - 1).join(', ')} and ${words.last}';

  /// Dialog with a button that opens the Profile screen.
  Future<void> _showIncompleteProfileDialog(
      List<String> missing, {
        required bool notSetUp,
      }) async {
    final openProfile = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Complete your profile'),
        content: Text(
          notSetUp
              ? 'Set up your profile before recording an ECG. The report uses your details.'
              : 'To record an ECG we need your ${_joinWords(missing)}. '
              'Please add ${missing.length == 1 ? 'it' : 'them'} in your profile.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(notSetUp ? 'Set up profile' : 'Open profile'),
          ),
        ],
      ),
    );
    if (openProfile != true || !mounted) return;

    if (notSetUp) {
      context.push(AppRoutes.profileSetup); // same route your Profile banner uses
    } else {
      // ASSUMPTION: the Profile tab's constant is AppRoutes.profile. Rename if yours differs.
      context.go(AppRoutes.profile);
    }
  }

  Future<void> _confirmAndLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text('You will need to sign in again to see your health score.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Log out')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      // Revokes the session server-side (best effort) and clears the stored
      // tokens + onboarding flag.
      await ref.read(authRepositoryProvider).logout();
    } catch (_) {
      // Even if this throws, still sign out locally.
    }
    if (!mounted) return;

    // Disposes every provider and restarts the app at Splash, which finds no
    // session and routes to Auth. Nothing from this account survives in memory.
    AppRoot.restart(context);
  }

  @override
  Widget build(BuildContext context) {
    //final dashboardAsync = ref.watch(dashboardDataProvider);
    final dashboardAsync = ref.watch(mergedDashboardDataProvider);
    final wearableState = ref.watch(wearableControllerProvider);

    ref.listen(wearableControllerProvider, (previous, next) {
      if (previous?.status == next.status && previous?.errorMessage == next.errorMessage) return;

      switch (next.status) {
        case WearableConnectionStatus.storeUnavailable:
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Health Connect isn\'t installed on this device.'),
              action: SnackBarAction(
                label: 'Install',
                onPressed: () => ref.read(wearableControllerProvider.notifier).openStoreInstallPage(),
              ),
            ),
          );
          break;
        case WearableConnectionStatus.permissionDenied:
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Permission wasn\'t granted. Tap Connect Wearable to try again.')),
          );
          break;
        case WearableConnectionStatus.error:
          if (next.errorMessage != null) {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(next.errorMessage!)));
          }
          break;
        default:
          break;
      }
    });

    final ecgSupported = ref.watch(ecgSupportedProvider) && defaultTargetPlatform != TargetPlatform.iOS;
    final isEcgLaunching = ref.watch(ecgControllerProvider.select((s) => s.isLaunching));
    final lastEcgReport = ref.watch(ecgControllerProvider.select((s) => s.lastReport));

    ref.listen<EcgState>(ecgControllerProvider, (previous, next) {
      if (next.error != null && next.error != previous?.error) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(next.error!)));
        ref.read(ecgControllerProvider.notifier).clearError();
      }
      final report = next.lastReport;
      if (report != null && report != previous?.lastReport) {
        showEcgReportSheet(context, report);
      }
    });

    return Scaffold(
      backgroundColor: AppColors.scaffoldBackground,
      body: SafeArea(
        bottom: false,
        child: dashboardAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, stackTrace) => _ErrorState(
            onRetry: () => ref.invalidate(dashboardDataProvider),
          ),
          data: (data) => RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(dashboardDataProvider);
              // refresh() is a no-op when not connected, so pulling down
              // never opens the Health Connect permission dialog.
              await ref.read(wearableControllerProvider.notifier).refresh();
            },
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Row(
                  //   children: [
                  //     const CircleAvatar(
                  //       radius: 28,
                  //       backgroundColor: Color(0xFFE0E0E0),
                  //       child: Icon(Icons.person, color: Colors.white, size: 32),
                  //     ),
                  //     const SizedBox(width: 14),
                  //     Expanded(
                  //       child: Column(
                  //         crossAxisAlignment: CrossAxisAlignment.start,
                  //         children: [
                  //           Text(
                  //             data.profileName.toUpperCase(),
                  //             maxLines: 1,
                  //             overflow: TextOverflow.ellipsis,
                  //             style: AppTextStyles.cardTitle.copyWith(fontSize: 16),
                  //           ),
                  //           const SizedBox(height: 2),
                  //           if (data.age > 0) Text('Age : ${data.age}', style: AppTextStyles.hint),
                  //         //  Text('Age : ${data.age}', style: AppTextStyles.hint),
                  //         ],
                  //       ),
                  //     ),
                  //     IconButton(
                  //       tooltip: 'Log out',
                  //       onPressed: _confirmAndLogout,
                  //       icon: Image.asset('assets/icons/logout.png', width: 26, height: 26),
                  //     ),
                  //   ],
                  // ),
                  Row(
                    children: [
                      // Avatar + name/age are tappable and open the Profile tab.
                      // The logout button stays outside the InkWell so it keeps its own tap.
                      Expanded(
                        child: InkWell(
                          onTap: () => context.go(AppRoutes.profile),
                          borderRadius: BorderRadius.circular(12),
                          child: Row(
                            children: [
                              const CircleAvatar(
                                radius: 28,
                                backgroundColor: Color(0xFFE0E0E0),
                                child: Icon(Icons.person, color: Colors.white, size: 32),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      data.profileName.toUpperCase(),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTextStyles.cardTitle.copyWith(fontSize: 16),
                                    ),
                                    const SizedBox(height: 2),
                                    if (data.age > 0) Text('Age : ${data.age}', style: AppTextStyles.hint),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Log out',
                        onPressed: _confirmAndLogout,
                        icon: Image.asset('assets/icons/logout.png', width: 26, height: 26),
                      ),
                    ],
                  ),
                  if (!data.hasAssessmentData) ...[
                    const SizedBox(height: 16),
                    _NoAssessmentBanner(
                      onTap: () => context.go(AppRoutes.parameters),
                    ),
                  ],
                  const SizedBox(height: 20),
                  HealthScoreCard(
                    data: data,
                    isSyncing: wearableState.isSyncing,
                    isConnected: wearableState.status == WearableConnectionStatus.connected,
                    onConnectWearable: () => ref.read(wearableControllerProvider.notifier).connectOrRefresh(),
                    onViewHistory: () => showScoreHistorySheet(context, data),
                    onTakeEcg: ecgSupported ? () => _startEcg(data) : null,   // new
                    isEcgLaunching: isEcgLaunching,
                  ),
                 // const SizedBox(height: 24),
                  if (lastEcgReport != null) ...[
                    const SizedBox(height: 16),
                    LatestEcgCard(
                      report: lastEcgReport,
                      onTap: () => showEcgReportSheet(context, lastEcgReport),
                    ),
                  ],
                 // const SizedBox(height: 24),
                  DashboardInsightsSection(
                    positiveProgress: data.positiveProgress,
                    attentionRequired: data.attentionRequired,
                  ),
                  const SizedBox(height: 24),
                  Text('YOUR CONDITION', style: AppTextStyles.dashboardcardheading.copyWith(fontSize: 18)),
                  const SizedBox(height: 14),
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 14,
                    crossAxisSpacing: 14,
                    childAspectRatio: 1.3,
                    children: [
                      ConditionCard(
                        value: data.restingHeartRateBpm == null ? null : '${data.restingHeartRateBpm} bpm',
                        label: 'Resting Heart Rate',
                        imagePath: 'assets/icons/heartrate.png',
                        tintColor: AppColors.conditionTintRed,
                        iconColor: AppColors.errorColor,
                      ),
                      ConditionCard(
                        value: data.sleepDurationLabel,
                        label: 'Sleep Duration',
                        imagePath: 'assets/icons/sleep.png',
                        tintColor: AppColors.conditionTintBlue,
                        iconColor: AppColors.accentColor,
                      ),
                      ConditionCard(
                        value: data.bloodPressureLabel,
                        label: 'Blood Pressure',
                        imagePath: 'assets/icons/bpr.png',
                        tintColor: AppColors.conditionTintBlue,
                        iconColor: AppColors.accentColor,
                      ),
                      ConditionCard(
                        value: data.stepCount?.toString(),
                        label: 'Step Count',
                        imagePath: 'assets/icons/steps.png',
                        tintColor: AppColors.conditionTintPurple,
                        iconColor: const Color(0xFF8B7BD8),
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),
                  Text('WEEKLY ACHIEVEMENTS', style: AppTextStyles.dashboardcardheading.copyWith(fontSize: 18)),
                  const SizedBox(height: 14),
                  WeeklyAchievementsSection(achievements: data.weeklyAchievements),
                  // Rewards milestone: hidden when there are no segments
                  if (data.rewardsProgress.segmentsTotal > 0) ...[
                    const SizedBox(height: 28),
                    RewardsMilestoneCard(progress: data.rewardsProgress),
                  ],
                 // Unlocked rewards: heading + cards hidden when nothing is unlocked
                  if (data.rewardsProgress.unlockedBadges.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    Text('UNLOCKED REWARDS',
                        style: AppTextStyles.dashboardcardheading.copyWith(fontSize: 18)),
                    const SizedBox(height: 14),
                    UnlockedRewardsSection(unlocked: data.rewardsProgress.unlockedBadges),
                  ],
                   const SizedBox(height: 28),
                  Text('DOMAIN SUMMARY', style: AppTextStyles.dashboardcardheading.copyWith(fontSize: 18)),
                  const SizedBox(height: 18),
                  DomainSummarySection(items: data.domainSummary),
                  const SizedBox(height: 28),
                  Text('BURDEN BREAKDOWN', style: AppTextStyles.dashboardcardheading.copyWith(fontSize: 18)),
                  const SizedBox(height: 18),
                  BurdenBreakdownChart(items: data.burdenBreakdown),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Shown on Home instead of a blank/erroring score card + empty Burden
/// Breakdown/Domain Summary when the account hasn't submitted an
/// assessment yet ([DashboardData.hasAssessmentData] is false). Everything
/// else on the screen still renders as normal underneath it.
class _NoAssessmentBanner extends StatelessWidget {
  const _NoAssessmentBanner({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.accentColor.withOpacity(0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.accentColor.withOpacity(0.25)),
        ),
        child: Row(
          children: [
            Icon(Icons.favorite_border_rounded, color: AppColors.accentColor, size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Complete your assessment to see your Heart Health Score',
                    style: AppTextStyles.chipLabel.copyWith(fontSize: 13.5, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: AppColors.accentColor),
          ],
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 40, color: AppColors.errorColor),
            const SizedBox(height: 12),
            Text(
              'Couldn\'t load your health score. Please try again.',
              textAlign: TextAlign.center,
              style: AppTextStyles.hint,
            ),
            const SizedBox(height: 16),
            TextButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}