import 'dart:io' show Platform;

import 'package:health/health.dart';

import 'package:heart_health_score/features/wearable/domain/wearable_reading.dart';

/// Reads the last N local days from Health Connect / HealthKit and maps
/// them to [WearableReading]s. Used only by HealthWearableRepository; the
/// `health` package types never leave this file.
///
/// Every group is read independently and fails to an empty list, so one
/// unsupported or denied type never stops the others from syncing.
class HealthReadingCollector {
  HealthReadingCollector(this._health);

  final Health _health;

  static const _bpMaxGap = Duration(minutes: 5);
  static const _sleepSessionGap = Duration(hours: 3);

  /// [days] = how many local days to read, counting today (7 for the first
  /// sync after connecting, 2 afterwards so yesterday's late data is caught).
  Future<List<WearableReading>> collect({required int days}) async {
    final now = DateTime.now();
    final from = DateTime(now.year, now.month, now.day - (days - 1));

    final results = await Future.wait<List<WearableReading>>([
      _safe(() => _dailyTotals(from, now)),
      _safe(() => _heartRate(from, now)),
      _safe(() => _restingHeartRate(from, now)),
      _safe(() => _bloodPressure(from, now)),
      _safe(() => _sleep(from, now)),
    ]);
    return [for (final r in results) ...r];
  }

  Future<List<WearableReading>> _safe(
    Future<List<WearableReading>> Function() job,
  ) async {
    try {
      return await job();
    } catch (_) {
      return const [];
    }
  }

  // ---- daily totals --------------------------------------------------------

  Future<List<WearableReading>> _dailyTotals(DateTime from, DateTime now) async {
    final jobs = <Future<List<WearableReading>>>[];
    for (var d = from;
        !d.isAfter(now);
        d = DateTime(d.year, d.month, d.day + 1)) {
      final day = d;
      jobs.add(_safe(() => _oneDay(day, now)));
    }
    final perDay = await Future.wait(jobs);
    return [for (final r in perDay) ...r];
  }

  static const _sumSources = {
    DailyTotalType.activeCalories: HealthDataType.ACTIVE_ENERGY_BURNED,
    DailyTotalType.totalCalories: HealthDataType.TOTAL_CALORIES_BURNED,
    DailyTotalType.distance: HealthDataType.DISTANCE_DELTA,
  };

  Future<List<WearableReading>> _oneDay(DateTime day, DateTime now) async {
    final next = DateTime(day.year, day.month, day.day + 1);
    final end = next.isAfter(now) ? now : next;
    final out = <WearableReading>[];

    // Steps: a real platform aggregate (de-duplicates phone + watch).
    try {
      final steps = await _health.getTotalStepsInInterval(day, end);
      if (steps != null && steps > 0) {
        out.add(DailyTotalReading(
          type: DailyTotalType.steps,
          date: day,
          value: steps,
          asOf: now,
        ));
      }
    } catch (_) {}

    for (final entry in _sumSources.entries) {
      // TOTAL_CALORIES_BURNED does not exist on HealthKit.
      if (entry.key == DailyTotalType.totalCalories && !Platform.isAndroid) {
        continue;
      }
      try {
        final sum = await _dailySum(entry.value, day, end);
        if (sum != null && sum.total > 0) {
          out.add(DailyTotalReading(
            type: entry.key,
            date: day,
            value: sum.total,
            asOf: now,
            sourceApp: sum.source,
          ));
        }
      } catch (_) {}
    }
    return out;
  }

  /// ASSUMPTION: the `health` version in this project has no true aggregate
  /// call for calories/distance, so this sums the raw records of the single
  /// source app with the largest total. That avoids the phone + watch double
  /// count but is not identical to Health Connect's own aggregate (which uses
  /// its data-origin priority). If `getHealthAggregateDataFromTypes` is
  /// available in the installed version, switch to it here.
  Future<({num total, String source})?> _dailySum(
    HealthDataType type,
    DateTime start,
    DateTime end,
  ) async {
    final points = await _health.getHealthDataFromTypes(
      types: [type],
      startTime: start,
      endTime: end,
    );
    final bySource = <String, num>{};
    for (final p in points) {
      final v = p.value;
      if (v is NumericHealthValue) {
        bySource[p.sourceName] = (bySource[p.sourceName] ?? 0) + v.numericValue;
      }
    }
    if (bySource.isEmpty) return null;
    final best = bySource.entries.reduce((a, b) => a.value >= b.value ? a : b);
    return (total: best.value, source: best.key);
  }

  // ---- heart rate ----------------------------------------------------------

  /// Raw HR can be a sample a minute, so it is sent as one period per hour
  /// (average + min + max) to stay well under the 2000-per-request limit.
  Future<List<WearableReading>> _heartRate(DateTime from, DateTime now) async {
    final points = await _health.getHealthDataFromTypes(
      types: [HealthDataType.HEART_RATE],
      startTime: from,
      endTime: now,
    );

    final buckets = <DateTime, List<HealthDataPoint>>{};
    for (final p in points) {
      final v = p.value;
      if (v is! NumericHealthValue) continue;
      final bpm = v.numericValue;
      if (bpm < 20 || bpm > 250) continue;
      final t = p.dateFrom.toLocal();
      final key = DateTime(t.year, t.month, t.day, t.hour);
      buckets.putIfAbsent(key, () => []).add(p);
    }

    final keys = buckets.keys.toList()..sort();
    final out = <WearableReading>[];
    for (final key in keys) {
      final values = [
        for (final p in buckets[key]!) (p.value as NumericHealthValue).numericValue,
      ];
      final sum = values.fold<num>(0, (a, b) => a + b);
      final hourEnd = key.add(const Duration(hours: 1));
      out.add(HeartRatePeriodReading(
        start: key,
        end: hourEnd.isAfter(now) ? now : hourEnd,
        avgBpm: (sum / values.length).round(),
        minBpm: values.reduce((a, b) => a < b ? a : b).round(),
        maxBpm: values.reduce((a, b) => a > b ? a : b).round(),
        sourceApp: buckets[key]!.last.sourceName,
      ));
    }
    return out;
  }

  /// Only real RESTING_HEART_RATE records. The "lowest raw HR" estimate used
  /// for the on-screen card is deliberately NOT sent as resting HR.
  Future<List<WearableReading>> _restingHeartRate(
    DateTime from,
    DateTime now,
  ) async {
    final points = await _health.getHealthDataFromTypes(
      types: [HealthDataType.RESTING_HEART_RATE],
      startTime: from,
      endTime: now,
    );
    return [
      for (final p in points)
        if (p.value is NumericHealthValue)
          RestingHeartRateReading(
            time: p.dateTo,
            bpm: (p.value as NumericHealthValue).numericValue.round(),
            sourceApp: p.sourceName,
          ),
    ];
  }

  // ---- blood pressure ------------------------------------------------------

  Future<List<WearableReading>> _bloodPressure(DateTime from, DateTime now) async {
    final systolic = await _health.getHealthDataFromTypes(
      types: [HealthDataType.BLOOD_PRESSURE_SYSTOLIC],
      startTime: from,
      endTime: now,
    );
    final diastolic = await _health.getHealthDataFromTypes(
      types: [HealthDataType.BLOOD_PRESSURE_DIASTOLIC],
      startTime: from,
      endTime: now,
    );
    if (systolic.isEmpty || diastolic.isEmpty) return const [];

    final seen = <DateTime>{};
    final out = <WearableReading>[];
    for (final s in systolic) {
      if (s.value is! NumericHealthValue) continue;
      // Pair with the diastolic point closest in time; a pair more than
      // 5 minutes apart is not one reading.
      HealthDataPoint? match;
      Duration? best;
      for (final d in diastolic) {
        if (d.value is! NumericHealthValue) continue;
        final gap = d.dateFrom.difference(s.dateFrom).abs();
        if (best == null || gap < best) {
          best = gap;
          match = d;
        }
      }
      if (match == null || best! > _bpMaxGap) continue;
      if (!seen.add(s.dateTo)) continue;
      out.add(BloodPressureReading(
        time: s.dateTo,
        systolic: (s.value as NumericHealthValue).numericValue.round(),
        diastolic: (match.value as NumericHealthValue).numericValue.round(),
        sourceApp: s.sourceName,
      ));
    }
    return out;
  }

  // ---- sleep ---------------------------------------------------------------

  Future<List<WearableReading>> _sleep(DateTime from, DateTime now) async {
    // Reach back 12h so a night that began the evening before `from` counts.
    final lookback = from.subtract(const Duration(hours: 12));

    final sessions = <({DateTime start, DateTime end, String? source})>[];

    // Android: SLEEP_SESSION records. Missing/unsupported on iOS.
    try {
      final pts = await _health.getHealthDataFromTypes(
        types: [HealthDataType.SLEEP_SESSION],
        startTime: lookback,
        endTime: now,
      );
      for (final p in pts) {
        sessions.add((start: p.dateFrom, end: p.dateTo, source: p.sourceName));
      }
    } catch (_) {}

    // Fallback: group SLEEP_ASLEEP records into nights.
    if (sessions.isEmpty) {
      try {
        final pts = await _health.getHealthDataFromTypes(
          types: [HealthDataType.SLEEP_ASLEEP],
          startTime: lookback,
          endTime: now,
        );
        pts.sort((a, b) => a.dateFrom.compareTo(b.dateFrom));
        DateTime? gStart;
        DateTime? gEnd;
        String? gSource;
        for (final p in pts) {
          if (gStart != null &&
              p.dateFrom.difference(gEnd!) <= _sleepSessionGap) {
            if (p.dateTo.isAfter(gEnd)) gEnd = p.dateTo;
          } else {
            if (gStart != null) {
              sessions.add((start: gStart, end: gEnd!, source: gSource));
            }
            gStart = p.dateFrom;
            gEnd = p.dateTo;
            gSource = p.sourceName;
          }
        }
        if (gStart != null) {
          sessions.add((start: gStart, end: gEnd!, source: gSource));
        }
      } catch (_) {}
    }
    if (sessions.isEmpty) return const [];

    List<HealthDataPoint> stagePoints = const [];
    try {
      stagePoints = await _health.getHealthDataFromTypes(
        types: [
          HealthDataType.SLEEP_AWAKE,
          HealthDataType.SLEEP_LIGHT,
          HealthDataType.SLEEP_DEEP,
          HealthDataType.SLEEP_REM,
        ],
        startTime: lookback,
        endTime: now,
      );
    } catch (_) {}

    final out = <WearableReading>[];
    for (final s in sessions) {
      // Only sessions that ended inside the window (sleep counts for the day
      // it ended).
      if (s.end.isBefore(from)) continue;

      var awake = 0, light = 0, deep = 0, rem = 0;
      for (final p in stagePoints) {
        final m = _overlapMinutes(p.dateFrom, p.dateTo, s.start, s.end);
        if (m == 0) continue;
        switch (p.type) {
          case HealthDataType.SLEEP_AWAKE:
            awake += m;
          case HealthDataType.SLEEP_LIGHT:
            light += m;
          case HealthDataType.SLEEP_DEEP:
            deep += m;
          case HealthDataType.SLEEP_REM:
            rem += m;
          default:
            break;
        }
      }
      out.add(SleepReading(
        start: s.start,
        end: s.end,
        awakeMinutes: awake > 0 ? awake : null,
        lightMinutes: light > 0 ? light : null,
        deepMinutes: deep > 0 ? deep : null,
        remMinutes: rem > 0 ? rem : null,
        sourceApp: s.source,
      ));
    }
    return out;
  }

  int _overlapMinutes(DateTime aS, DateTime aE, DateTime bS, DateTime bE) {
    final s = aS.isAfter(bS) ? aS : bS;
    final e = aE.isBefore(bE) ? aE : bE;
    return e.isAfter(s) ? e.difference(s).inMinutes : 0;
  }
}
