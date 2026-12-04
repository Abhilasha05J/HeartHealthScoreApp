import 'package:equatable/equatable.dart';

/// Risk classification for a domain — drives both the Domain Summary badge
/// color and the Burden Breakdown filter tabs (All / Risk / Moderate /
/// Normal).
enum DomainStatus { risk, moderate, normal }

/// A single row in the "Burden Breakdown" horizontal bar chart.
/// [value] is normalized 0.0–1.0 (chart x-axis is fixed 0 to 1).
class BurdenItem extends Equatable {
  const BurdenItem({
    required this.label,
    required this.value,
    required this.status,
    this.highlighted = false,
  });

  final String label;
  final double value;
  final DomainStatus status;
  final bool highlighted;

  @override
  List<Object?> get props => [label, value, status, highlighted];
}
/// A single point in the Heart Health Score trend, sourced from
/// `GET /me/monitoring`'s `monitoring.history.hhs_trend`. Powers the
/// Score History bottom sheet (chart + list) opened from the history
/// icon on the score card.
class ScoreHistoryEntry extends Equatable {
  const ScoreHistoryEntry({
    required this.date,
    required this.visitId,
    required this.hhs,
    required this.confidence,
    required this.isSelfLogged,
  });

  final DateTime date;
  final String visitId;
  final double hhs;
  final double confidence;

  /// True when `visit_id` starts with "SELF" rather than "VISIT" — used to
  /// give self-logged points a lighter marker so formal visits stand out.
  final bool isSelfLogged;

  @override
  List<Object?> get props => [date, visitId, hhs, confidence, isSelfLogged];
}
enum ParameterSeverity { normal, borderline, atRisk, missing, notApplicable }
class DomainParameterDetail extends Equatable {
  const DomainParameterDetail({
    required this.label,
    required this.valueLabel,
    required this.severity,
  });

  /// Display name, e.g. "HbA1c" (from the backend's `excel_name`).
  final String label;

  /// Pre-formatted value + unit, e.g. "6.8 %", or "--" when missing.
  final String valueLabel;

  final ParameterSeverity severity;

  @override
  List<Object?> get props => [label, valueLabel, severity];
}
/// A single card in the "Domain Summary" list.
class DomainSummaryItem extends Equatable {
  const DomainSummaryItem({
    required this.title,
    required this.status,
    required this.parameterCount,
    required this.hhsSeverity,
    required this.weight,
    required this.normalCount,
    required this.borderlineCount,
    required this.atRiskCount,
    this.parameters = const [],
  });

  final String title;
  final DomainStatus status;
  final int parameterCount;
  final double hhsSeverity;
  final int weight;
  final int normalCount;
  final int borderlineCount;
  final int atRiskCount;
  final List<DomainParameterDetail> parameters;

  @override
  List<Object?> get props => [
    title,
    status,
    parameterCount,
    hhsSeverity,
    weight,
    normalCount,
    borderlineCount,
    atRiskCount,
    parameters,
  ];
}

/// The 4 "Weekly Achievements" mini-cards on Home. Every field is null
/// when there is no real data for it — the UI renders "No data" for that
/// card; never put sample/placeholder values here.
class WeeklyAchievements extends Equatable {
  const WeeklyAchievements({
    this.hydrationLast7DaysMl,
    this.dailyActivityConsistencyPercent,
    this.sleepQualityScore,
    this.vitalsStable,
  });

  /// Exactly 7 values, oldest → newest (today last), or null if no data.
  final List<double>? hydrationLast7DaysMl;

  /// 0–100, or null if no data.
  final int? dailyActivityConsistencyPercent;

  /// 0–100, or null if no data.
  final int? sleepQualityScore;

  /// null = no data.
  final bool? vitalsStable;

  String? get dailyActivityConsistencyLabel {
    final p = dailyActivityConsistencyPercent;
    if (p == null) return null;
    return p >= 80 ? 'High' : 'Low';
  }

  @override
  List<Object?> get props => [
    hydrationLast7DaysMl,
    dailyActivityConsistencyPercent,
    sleepQualityScore,
    vitalsStable,
  ];
}

/// Which reward badges the user has unlocked — maps 1:1 to the icon +
/// glow + border-color set in the design assets.
enum RewardBadgeType { hydrationHero, deepSleeper, activeStreak }

/// The "Rewards & Milestones" progress card + "Unlocked Rewards" strip.
class RewardsProgress extends Equatable {
  const RewardsProgress({
    required this.nextTierName,
    required this.progressPercent,
    required this.segmentsCompleted,
    required this.segmentsTotal,
    required this.description,
    required this.unlockedBadges,
  });

  final String nextTierName;

  /// 0–100. Drives the green ring.
  final int progressPercent;

  /// Segmented pip bar under the description, e.g. 3 of 4 filled.
  final int segmentsCompleted;
  final int segmentsTotal;

  final String description;
  final List<RewardBadgeType> unlockedBadges;

  @override
  List<Object?> get props => [
    nextTierName,
    progressPercent,
    segmentsCompleted,
    segmentsTotal,
    description,
    unlockedBadges,
  ];
}

/// Everything the Home dashboard needs to render.
class DashboardData extends Equatable {
  const DashboardData({
    required this.profileName,
    required this.age,
    required this.healthyHeartScore,
    required this.previousScore,
    required this.confidencePercent,
    required this.confidenceLabel,
    this.restingHeartRateBpm,
    this.sleepDurationLabel,
    this.bloodPressureLabel,
    this.stepCount,
    required this.burdenBreakdown,
    required this.domainSummary,
    required this.weeklyAchievements,
    required this.rewardsProgress,
    this.maxScore = 100,
    this.hasAssessmentData = true,
    this.scoreHistory = const [],
    this.positiveProgress = const [],
    this.attentionRequired = const [],
  });

  final String profileName;
  final int age;

  final double healthyHeartScore;
  final double previousScore;
  final double maxScore;
  final bool hasAssessmentData;
  final List<ScoreHistoryEntry> scoreHistory;
  final List<String> positiveProgress;
  final List<String> attentionRequired;

  final int confidencePercent;
  final String confidenceLabel;

  /// Condition-grid values — null means "no data from Health Connect"
  /// (not connected, not synced, or permission denied). The UI shows
  /// "No data"; never default these to sample values.
  final int? restingHeartRateBpm;
  final String? sleepDurationLabel;
  final String? bloodPressureLabel;
  final int? stepCount;

  final List<BurdenItem> burdenBreakdown;
  final List<DomainSummaryItem> domainSummary;

  final WeeklyAchievements weeklyAchievements;
  final RewardsProgress rewardsProgress;

  double get scoreFraction => (healthyHeartScore / maxScore).clamp(0.0, 1.0);
  double get scoreDelta => healthyHeartScore - previousScore;

  DashboardData copyWith({
    bool? hasAssessmentData,
    String? profileName,
    int? age,
    double? healthyHeartScore,
    double? previousScore,
    double? maxScore,
    int? confidencePercent,
    String? confidenceLabel,
    int? restingHeartRateBpm,
    String? sleepDurationLabel,
    String? bloodPressureLabel,
    int? stepCount,
    List<BurdenItem>? burdenBreakdown,
    List<DomainSummaryItem>? domainSummary,
    WeeklyAchievements? weeklyAchievements,
    RewardsProgress? rewardsProgress,
    List<ScoreHistoryEntry>? scoreHistory,
    List<String>? positiveProgress,
    List<String>? attentionRequired,
  }) {
    return DashboardData(
      hasAssessmentData: hasAssessmentData ?? this.hasAssessmentData,
      profileName: profileName ?? this.profileName,
      age: age ?? this.age,
      healthyHeartScore: healthyHeartScore ?? this.healthyHeartScore,
      previousScore: previousScore ?? this.previousScore,
      maxScore: maxScore ?? this.maxScore,
      confidencePercent: confidencePercent ?? this.confidencePercent,
      confidenceLabel: confidenceLabel ?? this.confidenceLabel,
      restingHeartRateBpm: restingHeartRateBpm ?? this.restingHeartRateBpm,
      sleepDurationLabel: sleepDurationLabel ?? this.sleepDurationLabel,
      bloodPressureLabel: bloodPressureLabel ?? this.bloodPressureLabel,
      stepCount: stepCount ?? this.stepCount,
      burdenBreakdown: burdenBreakdown ?? this.burdenBreakdown,
      domainSummary: domainSummary ?? this.domainSummary,
      weeklyAchievements: weeklyAchievements ?? this.weeklyAchievements,
      rewardsProgress: rewardsProgress ?? this.rewardsProgress,
      scoreHistory: scoreHistory ?? this.scoreHistory,
      positiveProgress: positiveProgress ?? this.positiveProgress,
      attentionRequired: attentionRequired ?? this.attentionRequired,
    );
  }

  @override
  List<Object?> get props => [
    hasAssessmentData,
    profileName,
    age,
    healthyHeartScore,
    previousScore,
    maxScore,
    confidencePercent,
    confidenceLabel,
    restingHeartRateBpm,
    sleepDurationLabel,
    bloodPressureLabel,
    stepCount,
    burdenBreakdown,
    domainSummary,
    weeklyAchievements,
    rewardsProgress,
    scoreHistory,
    positiveProgress,
    attentionRequired,
  ];
}