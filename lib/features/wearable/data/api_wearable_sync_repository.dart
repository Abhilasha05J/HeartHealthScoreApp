import 'dart:io' show Platform;

import 'package:dio/dio.dart';

import 'package:heart_health_score/core/utils/api_time.dart';
import 'package:heart_health_score/features/wearable/domain/wearable_reading.dart';
import 'package:heart_health_score/features/wearable/domain/wearable_sync_repository.dart';

/// `POST /me/wearable/readings` (API doc dated 3 Dec 2026).
///
/// - JSON is snake_case, times carry the phone's offset, missing data is left
///   out (never 0).
/// - Values outside the documented ranges are dropped before sending, so one
///   bad reading cannot fail the whole request.
/// - On a 422 the bad readings named in `detail[].loc` are dropped and the
///   rest are resent (retrying the same body would fail again).
///
/// ASSUMPTION: `_dio`'s base URL already includes `/api/v1`, as for the other
/// Api…Repository classes.
class ApiWearableSyncRepository implements WearableSyncRepository {
  ApiWearableSyncRepository(this._dio);

  final Dio _dio;

  static const _path = '/me/wearable/readings';
  static const _maxPerRequest = 2000;
  static const _maxAttempts = 3;

  @override
  Future<WearableSyncResult> sync(List<WearableReading> readings) async {
    final bodies = <Map<String, dynamic>>[];
    var dropped = 0;
    for (final r in readings) {
      final json = _toJson(r);
      if (json == null) {
        dropped++;
      } else {
        bodies.add(json);
      }
    }

    var total = WearableSyncResult(dropped: dropped);
    for (var i = 0; i < bodies.length; i += _maxPerRequest) {
      final end = (i + _maxPerRequest > bodies.length)
          ? bodies.length
          : i + _maxPerRequest;
      total = total + await _postChunk(bodies.sublist(i, end));
    }
    return total;
  }

  Future<WearableSyncResult> _postChunk(List<Map<String, dynamic>> chunk) async {
    var body = List<Map<String, dynamic>>.of(chunk);
    var dropped = 0;

    for (var attempt = 0; attempt < _maxAttempts && body.isNotEmpty; attempt++) {
      try {
        final res = await _dio.post(_path, data: {
          'platform': Platform.isAndroid ? 'android' : 'ios',
          'store': Platform.isAndroid ? 'health_connect' : 'healthkit',
          'readings': body,
        });
        final data = res.data is Map ? res.data as Map : const {};
        return WearableSyncResult(
          received: (data['received'] as num?)?.toInt() ?? body.length,
          created: (data['created'] as num?)?.toInt() ?? 0,
          updated: (data['updated'] as num?)?.toInt() ?? 0,
          unchanged: (data['unchanged'] as num?)?.toInt() ?? 0,
          dropped: dropped,
        );
      } on DioException catch (e) {
        if (e.response?.statusCode != 422) rethrow;
        final bad = _badIndexes(e.response?.data, body.length);
        if (bad.isEmpty) rethrow; // nothing identifiable to drop
        dropped += bad.length;
        body = [
          for (var i = 0; i < body.length; i++)
            if (!bad.contains(i)) body[i],
        ];
      }
    }
    return WearableSyncResult(dropped: dropped);
  }

  /// `detail` has been seen as both a string and a list. Only a list can
  /// name a reading: loc = ["body", "readings", 3, ...].
  Set<int> _badIndexes(dynamic data, int length) {
    final out = <int>{};
    if (data is! Map) return out;
    final detail = data['detail'];
    if (detail is! List) return out;
    for (final item in detail) {
      if (item is! Map) continue;
      final loc = item['loc'];
      if (loc is! List) continue;
      final at = loc.indexOf('readings');
      if (at == -1 || at + 1 >= loc.length) continue;
      final idx = loc[at + 1];
      if (idx is int && idx >= 0 && idx < length) out.add(idx);
    }
    return out;
  }

  // ---- domain -> JSON (null = out of range, drop) ---------------------------

  Map<String, dynamic>? _toJson(WearableReading r) {
    final Map<String, dynamic>? json = switch (r) {
      DailyTotalReading() => _daily(r),
      HeartRatePeriodReading() => _heartRate(r),
      RestingHeartRateReading() => _resting(r),
      BloodPressureReading() => _bp(r),
      SleepReading() => _sleep(r),
    };
    if (json != null && r.sourceApp != null && r.sourceApp!.isNotEmpty) {
      json['source_app'] = r.sourceApp;
    }
    return json;
  }

  Map<String, dynamic>? _daily(DailyTotalReading r) {
    final (String type, String key, num max) = switch (r.type) {
      DailyTotalType.steps => ('steps', 'count', 200000),
      DailyTotalType.activeCalories => ('active_calories', 'kcal', 10000),
      DailyTotalType.totalCalories => ('total_calories', 'kcal', 20000),
      DailyTotalType.distance => ('distance', 'meters', 300000),
    };
    // 0 means "no data", and the API wants missing data left out.
    if (r.value <= 0 || r.value > max) return null;

    final num value = switch (r.type) {
      DailyTotalType.steps || DailyTotalType.distance => r.value.round(),
      _ => (r.value * 10).round() / 10,
    };
    return {
      'type': type,
      'date': dateOnly(r.date),
      key: value,
      'as_of': isoWithOffset(r.asOf),
    };
  }

  Map<String, dynamic>? _heartRate(HeartRatePeriodReading r) {
    bool ok(int? v) => v == null || (v >= 20 && v <= 250);
    if (!ok(r.avgBpm) || !ok(r.minBpm) || !ok(r.maxBpm)) return null;
    if (!r.end.isAfter(r.start)) return null;
    return {
      'type': 'heart_rate',
      'start': isoWithOffset(r.start),
      'end': isoWithOffset(r.end),
      'bpm': r.avgBpm,
      if (r.minBpm != null) 'min_bpm': r.minBpm,
      if (r.maxBpm != null) 'max_bpm': r.maxBpm,
    };
  }

  Map<String, dynamic>? _resting(RestingHeartRateReading r) {
    if (r.bpm < 20 || r.bpm > 220) return null;
    return {
      'type': 'resting_heart_rate',
      'time': isoWithOffset(r.time),
      'bpm': r.bpm,
    };
  }

  Map<String, dynamic>? _bp(BloodPressureReading r) {
    if (r.systolic < 50 || r.systolic > 260) return null;
    if (r.diastolic < 30 || r.diastolic > 160) return null;
    return {
      'type': 'blood_pressure',
      'time': isoWithOffset(r.time),
      'systolic': r.systolic,
      'diastolic': r.diastolic,
    };
  }

  Map<String, dynamic>? _sleep(SleepReading r) {
    final length = r.end.difference(r.start);
    if (length <= Duration.zero || length > const Duration(hours: 24)) {
      return null;
    }
    final stages = <String, int>{
      if (r.awakeMinutes != null) 'awake': r.awakeMinutes!,
      if (r.lightMinutes != null) 'light': r.lightMinutes!,
      if (r.deepMinutes != null) 'deep': r.deepMinutes!,
      if (r.remMinutes != null) 'rem': r.remMinutes!,
    };
    return {
      'type': 'sleep',
      'start': isoWithOffset(r.start),
      'end': isoWithOffset(r.end),
      if (stages.isNotEmpty) 'stages': stages,
    };
  }
}
