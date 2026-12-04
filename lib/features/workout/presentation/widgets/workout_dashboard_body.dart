import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heart_health_score/features/workout/application/workout_providers.dart';
import 'package:heart_health_score/features/workout/domain/workout_data.dart';
import 'package:heart_health_score/features/workout/domain/workout_repository.dart';
import 'action_pill_buttons.dart';
import 'activity_rings.dart';
import 'date_nav_header.dart';
import 'stat_mini_card.dart';
import 'summary_rule_card.dart';
import 'weekly_steps_chart.dart';
import 'workouts_week_banner.dart';

class WorkoutDashboardBody extends ConsumerWidget {
  const WorkoutDashboardBody({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activityAsync = ref.watch(dailyActivityProvider);
    final selectedDate = ref.watch(selectedActivityDateProvider);
    final now = DateTime.now();
    final isToday = !selectedDate.isBefore(DateTime(now.year, now.month, now.day));

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(dailyActivityProvider);
        await ref.read(dailyActivityProvider.future).catchError((_) => null);
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
        children: [
          DateNavHeader(
            date: selectedDate,
            onPrevious: () => ref.read(selectedActivityDateProvider.notifier).state =
                DateTime(selectedDate.year, selectedDate.month, selectedDate.day - 1),
            // No future data and the picker stops at today -> disabled on today.
            onNext: isToday
                ? null
                : () => ref.read(selectedActivityDateProvider.notifier).state =
                DateTime(selectedDate.year, selectedDate.month, selectedDate.day + 1),
            onDateSelected: (picked) =>
            ref.read(selectedActivityDateProvider.notifier).state = picked,
          ),
          const SizedBox(height: 12),
          activityAsync.when(
            data: (summary) => _Content(summary: summary),
            loading: () => const Padding(
              padding: EdgeInsets.only(top: 80),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (error, _) => _ErrorState(
              message: error is WorkoutLoadException
                  ? error.message
                  : "Couldn't load your activity. Please try again.",
              onRetry: () => ref.invalidate(dailyActivityProvider),
            ),
          ),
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
    return Padding(
      padding: const EdgeInsets.only(top: 80),
      child: Column(
        children: [
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          TextButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }
}

class _Content extends StatelessWidget {
  const _Content({required this.summary});

  final DailyActivitySummary summary;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const SizedBox(height: 40),
        Center(child: ActivityRings(summary: summary)),
        const SizedBox(height: 53),
        ActionPillButtons(
          onNewWorkout: () {},
          onAddExercise: () {},
        ),
        const SizedBox(height: 20),
        StatMiniCardRow(summary: summary),
        const SizedBox(height: 20),
        SummaryRuleCard(
          totalBurntCalories: summary.totalBurntCalories,
          distanceActiveKm: summary.distanceActiveKm,
        ),
        const SizedBox(height: 20),
        WeeklyStepsChart(points: summary.weeklySteps, target: summary.stepsTarget),
        const SizedBox(height: 20),
        WorkoutsWeekBanner(sessions: summary.workoutSessionsThisWeek),
      ],
    );
  }
}