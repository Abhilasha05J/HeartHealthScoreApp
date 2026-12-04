/// One day's activity ring + stat data, shown on both the Home dashboard
/// (embedded, no AppBar) and the standalone Workout detail screen
/// (same content, pushed with an AppBar + back button).
///
/// Every value that comes from the wearable pipeline is nullable: null means
/// "No data" (the API leaves missing data out, never sends 0) and the UI
/// shows "—" instead of a made-up number.
class DailyActivitySummary {
  const DailyActivitySummary({
    required this.date,
    this.steps,
    this.stepsTarget,
    this.activeMinutes,
    this.activeMinutesTarget,
    this.calories,
    this.caloriesTarget,
    this.totalBurntCalories,
    this.distanceActiveKm,
    required this.weeklySteps,
    this.workoutSessionsThisWeek,
  });

  final DateTime date;

  final int? steps;
  final int? stepsTarget;

  final int? activeMinutes;
  final int? activeMinutesTarget;

  /// Active calories (kcal).
  final int? calories;
  final int? caloriesTarget;

  /// Total calories (kcal).
  final int? totalBurntCalories;
  final double? distanceActiveKm;

  /// Last 7 days ending on [date], oldest first.
  final List<WeeklyStepsPoint> weeklySteps;

  /// null = no backend source yet.
  final int? workoutSessionsThisWeek;

  double get stepsProgress => _progress(steps, stepsTarget);
  double get activeMinutesProgress => _progress(activeMinutes, activeMinutesTarget);
  double get caloriesProgress => _progress(calories, caloriesTarget);
}

double _progress(int? value, int? target) =>
    (value == null || target == null || target <= 0)
        ? 0.0
        : (value / target).clamp(0.0, 1.0).toDouble();

/// A single bar in the "Steps over last 7 days" chart.
class WeeklyStepsPoint {
  const WeeklyStepsPoint({required this.dayLabel, this.steps, this.isToday = false});

  final String dayLabel;

  /// null = no data for that day.
  final int? steps;

  /// True for the selected day (the last bar).
  final bool isToday;
}