import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

import 'package:heart_health_score/features/workout/domain/workout_data.dart';
import 'package:heart_health_score/features/workout/domain/workout_repository.dart';

/// Reads the Workout screen's data from the wearable/goals API:
///   GET /me/wearable/days?from=&to=   (one summary per day)
///   GET /me/targets                   (user goals; null = not set)
///
/// ASSUMPTION: the Dio baseUrl already ends with /api/v1 (same as /me/profile).
/// ASSUMPTION: response field names below — confirm against real payloads
/// (the API doc has no response example for these two routes).
class ApiWorkoutRepository implements WorkoutRepository {
  ApiWorkoutRepository(this._dio);

  final Dio _dio;

  static final _day = DateFormat('yyyy-MM-dd');
  static const _initials = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  // ASSUMPTION: shown when /me/targets returns null ("not set") or fails.
  // These are the goals on the screens per the API doc.
  static const _defaultStepsTarget = 6000;
  static const _defaultActiveMinutesTarget = 90;
  static const _defaultCaloriesTarget = 500;

  @override
  Future<DailyActivitySummary> fetchDailyActivity(DateTime date) async {
    final from = DateTime(date.year, date.month, date.day - 6);

    // One call covers both the selected day and the 7-day chart.
    final daysFuture = _get('/me/wearable/days', {
      'from': _day.format(from),
      'to': _day.format(date),
    });
    // Goals are non-critical: degrade to defaults if this fails.
    final targetsFuture = _getOrNull('/me/targets');

    final rows = _rows(await daysFuture);
    final targets = await targetsFuture;

    final byDate = <String, Map<String, dynamic>>{
      for (final r in rows)
        if (r['date'] is String) r['date'] as String: r,
    };
    final today = byDate[_day.format(date)];

    // ASSUMPTION: /me/targets keys.
    final t = targets is Map<String, dynamic> ? targets : const <String, dynamic>{};

    // ASSUMPTION: day-summary keys mirror the reading type names; distance in meters.
    final meters = _num(today?['distance']);

    return DailyActivitySummary(
      date: date,
      steps: _int(today?['steps']),
      calories: _int(today?['active_calories']),
      totalBurntCalories: _int(today?['total_calories']),
      distanceActiveKm: meters == null ? null : meters / 1000,
      // ASSUMPTION: optional — the doc lists no active-minutes reading type.
      activeMinutes: _int(today?['active_minutes']),
      stepsTarget: _int(t['steps']) ?? _defaultStepsTarget,
      activeMinutesTarget: _int(t['active_minutes']) ?? _defaultActiveMinutesTarget,
      caloriesTarget: _int(t['active_calories']) ?? _defaultCaloriesTarget,
      weeklySteps: [for (var i = 6; i >= 0; i--) _point(date, i, byDate)],
      workoutSessionsThisWeek: null, // no workout endpoint yet
    );
  }

  WeeklyStepsPoint _point(
      DateTime date,
      int daysAgo,
      Map<String, Map<String, dynamic>> byDate,
      ) {
    final d = DateTime(date.year, date.month, date.day - daysAgo);
    return WeeklyStepsPoint(
      dayLabel: _initials[d.weekday - 1],
      steps: _int(byDate[_day.format(d)]?['steps']),
      isToday: daysAgo == 0,
    );
  }

  @override
  Future<void> logNewWorkout({
    required DateTime date,
    required String type,
    required int durationMinutes,
    required int caloriesBurned,
  }) async {
    throw UnsupportedError('No workout-log endpoint in the wearable API yet');
  }

  Future<dynamic> _get(String path, [Map<String, dynamic>? query]) async {
    try {
      final res = await _dio.get<dynamic>(path, queryParameters: query);
      return res.data;
    } on DioException catch (e) {
      // Exact failing endpoint for debugging; the user only sees friendly copy.
      debugPrint('GET ${e.requestOptions.uri} -> ${e.response?.statusCode}');
      final offline = e.type == DioExceptionType.connectionError ||
          e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout ||
          e.type == DioExceptionType.sendTimeout;
      throw WorkoutLoadException(
        offline
            ? 'No connection. Check your internet and try again.'
            : "Couldn't load your activity. Please try again.",
      );
    }
  }

  Future<dynamic> _getOrNull(String path) async {
    try {
      return await _get(path);
    } on WorkoutLoadException {
      return null;
    }
  }

  // ASSUMPTION: body is either a bare list or {"days": [...]}.
  List<Map<String, dynamic>> _rows(dynamic data) {
    final list = data is List ? data : (data is Map ? data['days'] : null);
    return list is List ? list.whereType<Map<String, dynamic>>().toList() : const [];
  }

  num? _num(Object? v) => v is num ? v : null;
  int? _int(Object? v) => v is num ? v.round() : null;
}