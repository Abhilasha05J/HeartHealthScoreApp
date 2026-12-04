import 'water_intake_data.dart';

/// Thrown by [WaterIntakeRepository.deleteLog] when the backend refuses the
/// delete (409: only today's and yesterday's entries can be removed).
class WaterDeleteNotAllowedException implements Exception {
  const WaterDeleteNotAllowedException();
}

/// Contract the Water Intake screen depends on — same swap-one-file
/// pattern as every other feature in this app (Auth/Onboarding/
/// Dashboard). Presentation/state layers never talk to storage or the
/// notifications system directly.
abstract class WaterIntakeRepository {
  /// Today's entries (newest first), total and goal.
  Future<WaterIntakeData> fetchWaterIntake();

  /// Logs one entry and returns today's refreshed data.
  ///
  /// [clientId] is a UUID made once per tap by the caller. The repository
  /// resends the SAME id on a transient failure, so a glass is never counted
  /// twice.
  Future<WaterIntakeData> logWater({
    required String clientId,
    required int amountMl,
    required String sourceLabel, // 'Quick Add' or 'Manual'
    required DateTime loggedAt,
  });

  /// Removes an entry (today or yesterday only) and returns today's
  /// refreshed data. Throws [WaterDeleteNotAllowedException] on 409.
  Future<WaterIntakeData> deleteLog(String clientId);

  /// Persists reminder settings.
  ///
  /// There is no backend endpoint for reminders: they are kept in memory only
  /// (lost on app restart) until one exists.
  ///
  /// TODO(notifications-integration): once wired up, this should also
  /// call into the existing notifications module (the one with
  /// `NotificationRepository`/`NotificationRouting` from an earlier
  /// session) to actually schedule/cancel the local reminder — this
  /// repository only persists the settings values themselves.
  Future<ReminderSettings> updateReminderSettings(ReminderSettings settings);
}