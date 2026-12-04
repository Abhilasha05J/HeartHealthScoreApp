/// Domain types for readings that are SENT to the backend
/// (`POST /me/wearable/readings`).
///
/// Separate from [WearableSnapshot] on purpose: the snapshot is what the UI
/// shows (latest value of 4 metrics); these are the richer records the API
/// stores (daily totals, hourly heart rate, sleep stages, ...). Like the
/// snapshot, nothing from the `health` package appears here.

enum DailyTotalType { steps, activeCalories, totalCalories, distance }

sealed class WearableReading {
  const WearableReading({this.sourceApp});

  /// The record's data origin (e.g. the watch app's name). Nullable: left
  /// out of the request when the platform does not report one.
  final String? sourceApp;
}

/// One total per local day: steps, calories or distance.
class DailyTotalReading extends WearableReading {
  const DailyTotalReading({
    required this.type,
    required this.date,
    required this.value,
    required this.asOf,
    super.sourceApp,
  });

  final DailyTotalType type;

  /// Local calendar day (time part ignored).
  final DateTime date;

  /// steps = count, calories = kcal, distance = meters.
  final num value;

  /// When this total was read; the backend keeps the latest as_of.
  final DateTime asOf;
}

/// Heart rate over a period (one hour): average plus min/max.
class HeartRatePeriodReading extends WearableReading {
  const HeartRatePeriodReading({
    required this.start,
    required this.end,
    required this.avgBpm,
    this.minBpm,
    this.maxBpm,
    super.sourceApp,
  });

  final DateTime start;
  final DateTime end;
  final int avgBpm;
  final int? minBpm;
  final int? maxBpm;
}

/// A real resting-heart-rate record. An approximation derived from raw heart
/// rate is NOT sent as one of these.
class RestingHeartRateReading extends WearableReading {
  const RestingHeartRateReading({
    required this.time,
    required this.bpm,
    super.sourceApp,
  });

  final DateTime time;
  final int bpm;
}

class BloodPressureReading extends WearableReading {
  const BloodPressureReading({
    required this.time,
    required this.systolic,
    required this.diastolic,
    super.sourceApp,
  });

  final DateTime time;
  final int systolic;
  final int diastolic;
}

/// One sleep session. Stage minutes are null when the device does not
/// track that stage.
class SleepReading extends WearableReading {
  const SleepReading({
    required this.start,
    required this.end,
    this.awakeMinutes,
    this.lightMinutes,
    this.deepMinutes,
    this.remMinutes,
    super.sourceApp,
  });

  final DateTime start;
  final DateTime end;
  final int? awakeMinutes;
  final int? lightMinutes;
  final int? deepMinutes;
  final int? remMinutes;
}
