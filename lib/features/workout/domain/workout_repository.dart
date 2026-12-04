import 'workout_data.dart';

/// Thrown by repositories so presentation never sees transport (Dio) types.
class WorkoutLoadException implements Exception {
  const WorkoutLoadException(this.message);

  /// Already user-friendly.
  final String message;

  @override
  String toString() => message;
}

/// Abstract boundary — screens/providers depend only on this, never on a
/// concrete implementation. Swap `workoutRepositoryProvider` in
/// `workout_providers.dart` to change the implementation.
abstract class WorkoutRepository {
  Future<DailyActivitySummary> fetchDailyActivity(DateTime date);

  Future<void> logNewWorkout({
    required DateTime date,
    required String type,
    required int durationMinutes,
    required int caloriesBurned,
  });
}