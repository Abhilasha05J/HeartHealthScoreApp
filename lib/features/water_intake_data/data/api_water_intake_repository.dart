import 'package:dio/dio.dart';

import 'package:heart_health_score/core/utils/api_time.dart';
import 'package:heart_health_score/features/water_intake_data/domain/water_intake_data.dart';
import 'package:heart_health_score/features/water_intake_data/domain/water_intake_repository.dart';

/// Live implementation of [WaterIntakeRepository] (API doc dated 3 Dec 2026):
///
/// - `GET    /me/water?date=YYYY-MM-DD`: entries (newest first), total, goal
/// - `POST   /me/water`: log one entry (201 new, 200 if client_id already saved)
/// - `DELETE /me/water/{client_id}`: today or yesterday only, otherwise 409
///
/// ASSUMPTION: `_dio`'s base URL already includes `/api/v1`.
/// ASSUMPTION: the POST response body is not relied on. After a successful
/// POST the day is re-fetched with GET, so totals and goal always come from
/// the server.
/// ASSUMPTION: `goal_ml` can be null (goal not set), shown as "not set".
class ApiWaterIntakeRepository implements WaterIntakeRepository {
  ApiWaterIntakeRepository(this._dio);

  final Dio _dio;

  static const _path = '/me/water';
  static const _maxAttempts = 3;

  /// No backend endpoint for reminders yet: in memory only.
  ReminderSettings _reminders = ReminderSettings(
    enabled: false,
    time: DateTime(2000, 1, 1, 21, 0), // only hour/minute are used
    remindEveryEnabled: false,
    remindEveryHours: 2,
    daySelectionMode: DaySelectionMode.everyday,
    selectedDaysOfWeek: const {},
  );

  @override
  Future<WaterIntakeData> fetchWaterIntake() => _fetchDay(DateTime.now());

  @override
  Future<WaterIntakeData> logWater({
    required String clientId,
    required int amountMl,
    required String sourceLabel,
    required DateTime loggedAt,
  }) async {
    final body = {
      'client_id': clientId,
      'amount_ml': amountMl,
      'logged_at': isoWithOffset(loggedAt),
      'method': sourceLabel == 'Manual' ? 'manual' : 'quick_add',
    };

    // Same body (same client_id) on every attempt, so a retry after a lost
    // response can never double count.
    for (var attempt = 1;; attempt++) {
      try {
        await _dio.post(_path, data: body);
        break;
      } on DioException catch (e) {
        if (!_isTransient(e) || attempt >= _maxAttempts) rethrow;
        await Future<void>.delayed(Duration(seconds: attempt));
      }
    }
    return _fetchDay(DateTime.now());
  }

  @override
  Future<WaterIntakeData> deleteLog(String clientId) async {
    try {
      await _dio.delete('$_path/$clientId');
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      if (status == 409) throw const WaterDeleteNotAllowedException();
      // 404: already gone, which is what the caller wanted.
      if (status != 404) rethrow;
    }
    return _fetchDay(DateTime.now());
  }

  @override
  Future<ReminderSettings> updateReminderSettings(ReminderSettings settings) async {
    _reminders = settings;
    return settings;
  }

  // ---- helpers -------------------------------------------------------------

  Future<WaterIntakeData> _fetchDay(DateTime day) async {
    final res = await _dio.get(_path, queryParameters: {'date': dateOnly(day)});
    final json = res.data as Map<String, dynamic>;

    final goalMl = json['goal_ml'] as num?;
    final totalMl = (json['total_ml'] as num?)?.toInt() ?? 0;
    final entries = (json['entries'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();

    return WaterIntakeData(
      goalLiters: goalMl == null ? null : goalMl / 1000,
      currentLiters: totalMl / 1000,
      todaysLogs: [for (final e in entries) _entry(e)],
      reminderSettings: _reminders,
    );
  }

  WaterLogEntry _entry(Map<String, dynamic> json) {
    return WaterLogEntry(
      clientId: json['client_id'] as String?,
      amountMl: (json['amount_ml'] as num).toInt(),
      sourceLabel: json['method'] == 'manual' ? 'Manual' : 'Quick Add',
      // The API sends the phone's offset; show it in local time.
      loggedAt: DateTime.parse(json['logged_at'] as String).toLocal(),
    );
  }

  /// Timeouts, no connection and 5xx say nothing about the request itself,
  /// so resending is safe (same client_id). 4xx is never retried.
  bool _isTransient(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.connectionError:
        return true;
      default:
        final status = e.response?.statusCode;
        return status != null && status >= 500;
    }
  }
}
