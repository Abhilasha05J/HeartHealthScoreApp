import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:heart_health_score/features/auth/application/auth_providers.dart';
import 'package:heart_health_score/features/dashboard/domain/dashboard_data.dart';
import 'package:heart_health_score/features/dashboard/domain/dashboard_repository.dart';

import 'dashboard_domain_mapping.dart';

/// Live implementation of [DashboardRepository]. Calls three endpoints:
///
/// - `GET /me/dashboard`: current snapshot: `assessment.hhs` (score),
///   `data_confidence`/`confidence_label`, and `domain_rows` +
///   `domain_severities` (Burden Breakdown + Domain Summary).
/// - `GET /me/monitoring`: `monitoring.history.hhs_trend` (score history,
///   previous-visit score) and `monitoring.insights`.
/// - `GET /me/profile`: only for `age` (derived from date of birth), so the
///   header is right even before the first assessment exists.
///
/// No sample data: everything without a confirmed backend contract (condition
/// grid, Weekly Achievements, Rewards & Milestones) stays null/empty here and
/// the UI shows "No data". `mergedDashboardDataProvider` still overlays
/// wearable values on the condition grid.
///
/// ASSUMPTION: `_dio`'s base URL already includes the `/api/v1` prefix
/// (matching how `ApiAuthRepository` calls e.g. `/auth/login`).
class ApiDashboardRepository implements DashboardRepository {
  ApiDashboardRepository(this._dio, this._ref);

  final Dio _dio;
  final Ref _ref;

  static const _dashboardPath = '/me/dashboard';
  static const _monitoringPath = '/me/monitoring';
  static const _profilePath = '/me/profile';

  @override
  Future<DashboardData> fetchDashboard() async {
    final fallback = _emptyDashboard();

    // Started first so it runs alongside the two calls below. It swallows its
    // own errors, so it can never fail the dashboard.
    final profileAgeFuture = _fetchProfileAge();

    try {
      final responses = await Future.wait([
        _dio.get(_dashboardPath),
        _dio.get(_monitoringPath),
      ]);

      final dashboardJson = responses[0].data as Map<String, dynamic>;
      final monitoringJson = responses[1].data as Map<String, dynamic>;

      return _mapToDashboardData(
        dashboardJson: dashboardJson,
        monitoringJson: monitoringJson,
        fallback: fallback,
        profileAge: await profileAgeFuture,
      );
    } on DioException catch (e) {
      // /me/dashboard returns 404 {"detail": "No assessment on file for your
      // record yet"} for an account with no encounter. Checking the detail
      // (not just the status) means an unrelated 404 still surfaces as a
      // real error instead of silently showing the "complete your
      // assessment" banner.
      if (e.response?.statusCode == 404 && _isNoAssessmentYet(e.response?.data)) {
        return _noAssessmentDashboardData(fallback, await profileAgeFuture);
      }
      rethrow;
    }
  }

  /// Non-fatal: null just means the age line is not shown.
  /// ASSUMPTION: `age` is either at the top level of the response or inside
  /// a `profile` object. Confirm against a real `GET /me/profile` response.
  Future<int?> _fetchProfileAge() async {
    try {
      final res = await _dio.get(_profilePath);
      final body = res.data;
      if (body is! Map) return null;
      final profile = body['profile'] is Map ? body['profile'] as Map : body;
      return (profile['age'] as num?)?.toInt();
    } on DioException {
      return null;
    }
  }

  bool _isNoAssessmentYet(dynamic responseData) {
    if (responseData is! Map) return false;
    final detail = responseData['detail'];
    return detail is String && detail.toLowerCase().contains('no assessment');
  }

  /// Placeholder-free base: nulls and empty lists render as "No data".
  DashboardData _emptyDashboard() => const DashboardData(
    profileName: '',
    age: 0,
    healthyHeartScore: 0,
    previousScore: 0,
    confidencePercent: 0,
    confidenceLabel: '—',
    burdenBreakdown: [],
    domainSummary: [],
    weeklyAchievements: WeeklyAchievements(),
    rewardsProgress: RewardsProgress(
      nextTierName: '',
      progressPercent: 0,
      segmentsCompleted: 0,
      segmentsTotal: 0,
      description: '',
      unlockedBadges: [],
    ),
  );

  /// Built when the account has no submitted assessment yet: score card and
  /// domain data are zeroed, and [DashboardData.hasAssessmentData] is false
  /// so the screen shows the banner instead of the full error state.
  DashboardData _noAssessmentDashboardData(DashboardData fallback, int? profileAge) {
    final currentUser = _ref.read(currentUserProvider);

    return fallback.copyWith(
      profileName: currentUser?.name ?? fallback.profileName,
      age: profileAge ?? 0,
      healthyHeartScore: 0,
      previousScore: 0,
      confidencePercent: 0,
      confidenceLabel: '—',
      burdenBreakdown: const [],
      domainSummary: const [],
      hasAssessmentData: false,
    );
  }

  List<ScoreHistoryEntry> _scoreHistory(Map<String, dynamic> monitoringJson) {
    final monitoring = monitoringJson['monitoring'] as Map<String, dynamic>?;
    final history = monitoring?['history'] as Map<String, dynamic>?;
    final trend = (history?['hhs_trend'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();

    return [
      for (final entry in trend)
        ScoreHistoryEntry(
          date: DateTime.parse(entry['date'] as String),
          visitId: entry['visit_id'] as String? ?? '',
          hhs: (entry['hhs'] as num?)?.toDouble() ?? 0,
          confidence: (entry['confidence'] as num?)?.toDouble() ?? 0,
          isSelfLogged: (entry['visit_id'] as String? ?? '').startsWith('SELF'),
        ),
    ];
  }

  _MonitoringInsights _insights(Map<String, dynamic> monitoringJson) {
    final monitoring = monitoringJson['monitoring'] as Map<String, dynamic>?;
    final insights = monitoring?['insights'] as Map<String, dynamic>?;
    return _MonitoringInsights(
      positive: (insights?['positive_progress'] as List<dynamic>? ?? [])
          .cast<String>(),
      attention: (insights?['attention_required'] as List<dynamic>? ?? [])
          .cast<String>(),
    );
  }

  DashboardData _mapToDashboardData({
    required Map<String, dynamic> dashboardJson,
    required Map<String, dynamic> monitoringJson,
    required DashboardData fallback,
    required int? profileAge,
  }) {
    final patient = dashboardJson['patient'] as Map<String, dynamic>? ?? {};
    final patientData = dashboardJson['patient_data'] as Map<String, dynamic>? ?? {};
    final assessment = dashboardJson['assessment'] as Map<String, dynamic>? ?? {};

    final domainRows = (assessment['domain_rows'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();
    final domainSeverities =
        assessment['domain_severities'] as Map<String, dynamic>? ?? {};
    final redFlags = (assessment['red_flags'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();

    final highlightedDomains = _highlightedDomains(domainRows, redFlags);
    final fieldsByDomain = groupPatientFieldsByDomain(patientData);

    final burdenBreakdown = <BurdenItem>[
      for (final row in domainRows)
        BurdenItem(
          label: row['Domain'] as String,
          value: ((domainSeverities[row['Domain']] as num?)?.toDouble() ??
              (row['Severity'] as num?)?.toDouble() ??
              0)
              .clamp(0.0, 1.0),
          status: mapDomainStatus(row['Status'] as String?),
          highlighted: highlightedDomains.contains(row['Domain']),
        ),
    ];

    final domainSummary = <DomainSummaryItem>[
      for (final row in domainRows)
        _domainSummaryItem(row, domainSeverities, fieldsByDomain, patientData),
    ];

    final previousScore = _previousScore(monitoringJson) ??
        (assessment['hhs'] as num?)?.toDouble() ??
        fallback.previousScore;

    final scoreHistory = _scoreHistory(monitoringJson);
    final insights = _insights(monitoringJson);

    final currentUser = _ref.read(currentUserProvider);

    return fallback.copyWith(
      profileName: currentUser?.name ?? fallback.profileName,
      // Profile age is derived from date of birth, so it is always current;
      // the dashboard's `patient.age` is the age at the visit.
      age: profileAge ?? (patient['age'] as num?)?.toInt() ?? fallback.age,
      healthyHeartScore:
      (assessment['hhs'] as num?)?.toDouble() ?? fallback.healthyHeartScore,
      previousScore: previousScore,
      confidencePercent:
      (assessment['data_confidence'] as num?)?.round() ?? fallback.confidencePercent,
      confidenceLabel:
      assessment['confidence_label'] as String? ?? fallback.confidenceLabel,
      burdenBreakdown:
      burdenBreakdown.isNotEmpty ? burdenBreakdown : fallback.burdenBreakdown,
      domainSummary: domainSummary.isNotEmpty ? domainSummary : fallback.domainSummary,
      scoreHistory: scoreHistory.isNotEmpty ? scoreHistory : fallback.scoreHistory,
      positiveProgress:
      insights.positive.isNotEmpty ? insights.positive : fallback.positiveProgress,
      attentionRequired:
      insights.attention.isNotEmpty ? insights.attention : fallback.attentionRequired,
    );
  }

  DomainSummaryItem _domainSummaryItem(
      Map<String, dynamic> row,
      Map<String, dynamic> domainSeverities,
      Map<String, List<double>> fieldsByDomain,
      Map<String, dynamic> patientData,
      ) {
    final domain = row['Domain'] as String;
    final severities = fieldsByDomain[domain] ?? const <double>[];
    final counts = countSeverityBuckets(severities);

    return DomainSummaryItem(
      title: domainDisplayTitles[domain] ?? domain,
      status: mapDomainStatus(row['Status'] as String?),
      parameterCount: countDomainParameters(patientData, domain),
      hhsSeverity: (domainSeverities[domain] as num?)?.toDouble() ?? 0,
      weight: (row['Weight'] as num?)?.toInt() ?? 0,
      normalCount: counts.normal,
      borderlineCount: counts.borderline,
      atRiskCount: counts.atRisk,
      parameters: buildParameterDetails(patientData, domain),
    );
  }

  /// The second-to-last entry in `hhs_trend`: the last entry duplicates the
  /// current `/me/dashboard` score, so "previous" means one before that.
  /// Returns null (caller falls back) if there is no prior visit.
  double? _previousScore(Map<String, dynamic> monitoringJson) {
    final monitoring = monitoringJson['monitoring'] as Map<String, dynamic>?;
    final history = monitoring?['history'] as Map<String, dynamic>?;
    final trend = (history?['hhs_trend'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();

    if (trend.length < 2) return null;
    return (trend[trend.length - 2]['hhs'] as num?)?.toDouble();
  }

  /// ASSUMPTION: a domain is "highlighted" (red bar instead of yellow in
  /// Burden Breakdown) when its Status is "High" OR it owns an active red
  /// flag. Revisit if design wants a stricter "red flags only" rule.
  Set<String> _highlightedDomains(
      List<Map<String, dynamic>> domainRows,
      List<Map<String, dynamic>> redFlags,
      ) {
    final highlighted = domainRows
        .where((r) => r['Status'] == 'High')
        .map((r) => r['Domain'] as String)
        .toSet();

    for (final flag in redFlags) {
      final domain = _redFlagDomain(flag['flag'] as String?);
      if (domain != null) highlighted.add(domain);
    }
    return highlighted;
  }

  /// ASSUMPTION: `red_flags` entries carry no `domain`, so the two flag codes
  /// seen so far are hardcoded to their domain. Extend this map (or ask
  /// backend to add a `domain` key) as new flag codes appear; anything
  /// unmapped is simply not highlighted.
  String? _redFlagDomain(String? flag) {
    switch (flag) {
      case 'hypertensive_crisis_range':
        return 'Blood Pressure';
      case 'severe_ldl_range':
        return 'Lipids';
      default:
        return null;
    }
  }
}

class _MonitoringInsights {
  const _MonitoringInsights({required this.positive, required this.attention});
  final List<String> positive;
  final List<String> attention;
}
