import 'dashboard_data.dart';

/// Contract the Home dashboard depends on. Same pattern as
/// AuthRepository/OnboardingRepository — presentation/state layers only
/// know about this interface, never about how the score is actually
/// computed or fetched.
abstract class DashboardRepository {
  /// Fetches the current user's Heart Health Score and supporting
  /// condition/burden data from the backend. Sections without a backend
  /// contract yet are left null/empty, never filled with sample data.
  Future<DashboardData> fetchDashboard();
}