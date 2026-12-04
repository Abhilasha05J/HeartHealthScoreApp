import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:heart_health_score/features/auth/application/auth_providers.dart'; // dioProvider, currentUserProvider
import 'package:heart_health_score/features/workout/data/api_workout_repository.dart';
import 'package:heart_health_score/features/workout/domain/workout_data.dart';
import 'package:heart_health_score/features/workout/domain/workout_repository.dart';

/// Single swap point (mock <-> API) — never import a concrete repository
/// from a screen/controller.
final workoutRepositoryProvider = Provider<WorkoutRepository>((ref) {
  return ApiWorkoutRepository(ref.watch(dioProvider));
});

/// The date currently shown by the day-picker header ("< Today, 12 Aug >").
final selectedActivityDateProvider = StateProvider<DateTime>((ref) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
});

/// Fetches the daily activity summary for the selected date. Re-fetches when
/// the date changes or the user signs in/out, so one account's data can never
/// show under another.
final dailyActivityProvider = FutureProvider<DailyActivitySummary>((ref) async {
  ref.watch(currentUserProvider.select((u) => u == null));
  final repo = ref.watch(workoutRepositoryProvider);
  final date = ref.watch(selectedActivityDateProvider);
  return repo.fetchDailyActivity(date);
});