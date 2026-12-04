import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heart_health_score/features/auth/application/auth_providers.dart';
import 'package:heart_health_score/features/wearable/data/api_wearable_sync_repository.dart';
import 'package:heart_health_score/features/wearable/data/health_wearable_repository.dart';
import 'package:heart_health_score/features/wearable/domain/wearable_models.dart';
import 'package:heart_health_score/features/wearable/domain/wearable_repository.dart';
import 'package:heart_health_score/features/wearable/domain/wearable_sync_repository.dart';

/// Single swap point — same pattern as authRepositoryProvider /
/// onboardingRepositoryProvider (skill section 7).
///
/// Now pointed at the real Health Connect / HealthKit implementation. If you
/// ever need to go back to seeded data for UI-only work (e.g. no test device
/// handy), swap back to:
///   import 'package:heart_health_score/features/wearable/data/mock_wearable_repository.dart';
///   (ref) => MockWearableRepository(),
///
/// No screen or controller code changes needed either direction.
final wearableRepositoryProvider = Provider<WearableRepository>(
      (ref) => HealthWearableRepository(),
);

/// Sends readings to `POST /me/wearable/readings`.
///
/// ASSUMPTION: `dioProvider` is the app's shared Dio provider (the one the
/// other Api…Repository providers read). Rename to match your project.
final wearableSyncRepositoryProvider = Provider<WearableSyncRepository>(
      (ref) => ApiWearableSyncRepository(ref.watch(dioProvider)),
);

final wearableControllerProvider =
StateNotifierProvider<WearableController, WearableConnectionState>(
      (ref) {
    // Rebuilds (→ fresh, empty state) whenever the user signs in/out, so
    // one account's wearable snapshot can never show under another.
    ref.watch(currentUserProvider.select((u) => u == null));
    return WearableController(
      ref.watch(wearableRepositoryProvider),
      ref.watch(wearableSyncRepositoryProvider),
    );
  },
);

class WearableController extends StateNotifier<WearableConnectionState> {
  WearableController(this._repository, this._syncRepository)
      : super(const WearableConnectionState());

  final WearableRepository _repository;
  final WearableSyncRepository _syncRepository;

  /// First sync after connecting reads a week back; later syncs read today
  /// and yesterday (resending is safe, so the overlap costs nothing and
  /// catches late-arriving data and the midnight rollover).
  static const _firstSyncDays = 7;
  static const _regularSyncDays = 2;

  /// Minimum gap between automatic syncs on app resume.
  static const _resumeSyncGap = Duration(minutes: 15);

  bool _syncing = false;
  DateTime? _lastSyncAt;

  /// Single entry point for a one-tap button: connects if never connected
  /// (or if a previous attempt failed/was denied), re-syncs if already
  /// connected. Home only ever needs to call this one method.
  Future<void> connectOrRefresh() {
    if (state.status == WearableConnectionStatus.connected) {
      return refresh();
    }
    return connect();
  }

  Future<void> connect() async {
    state = state.copyWith(
      status: WearableConnectionStatus.connecting,
      errorMessage: null,
    );

    try {
      final available = await _repository.isPlatformStoreAvailable();
      if (!available) {
        state = state.copyWith(status: WearableConnectionStatus.storeUnavailable);
        return;
      }

      final granted = await _repository.requestPermissions();
      if (!granted) {
        state = state.copyWith(status: WearableConnectionStatus.permissionDenied);
        return;
      }

      final snapshot = await _repository.fetchLatestSnapshot();
      state = state.copyWith(
        status: WearableConnectionStatus.connected,
        snapshot: snapshot,
      );
      unawaited(_syncToBackend(days: _firstSyncDays));
    } catch (_) {
      state = state.copyWith(
        status: WearableConnectionStatus.error,
        errorMessage:
        "We couldn't connect right now. Please try again in a moment.",
      );
    }
  }

  /// Re-sync once already connected. Keeps the last good snapshot on screen
  /// if the refresh itself fails, rather than blanking the grid out — the
  /// failure is surfaced via [errorMessage] for a transient SnackBar, not by
  /// dropping back to a "disconnected" status.
  Future<void> refresh() async {
    if (state.status != WearableConnectionStatus.connected || state.isRefreshing) return;
    state = state.copyWith(isRefreshing: true, errorMessage: null);
    try {
      final snapshot = await _repository.fetchLatestSnapshot();
      state = state.copyWith(snapshot: snapshot, isRefreshing: false);
      unawaited(_syncToBackend(days: _regularSyncDays));
    } catch (_) {
      state = state.copyWith(
        isRefreshing: false,
        errorMessage: "Couldn't refresh your wearable data. Please try again.",
      );
    }
  }

  /// Call from the app's resume hook. Refreshes and syncs, at most once per
  /// [_resumeSyncGap]. No-op until the wearable is connected.
  Future<void> onAppResumed() async {
    if (state.status != WearableConnectionStatus.connected) return;
    final last = _lastSyncAt;
    if (last != null && DateTime.now().difference(last) < _resumeSyncGap) return;
    await refresh();
  }

  /// Fire-and-forget upload. A failure never touches the UI state: the
  /// snapshot on screen is already correct, and the next sync resends the
  /// same window (the backend stores each reading once).
  Future<void> _syncToBackend({required int days}) async {
    if (_syncing) return;
    _syncing = true;
    try {
      final readings = await _repository.collectReadings(days: days);
      if (readings.isEmpty) return;
      await _syncRepository.sync(readings);
      _lastSyncAt = DateTime.now();
    } catch (e) {
      if (kDebugMode) debugPrint('Wearable sync failed: $e');
    } finally {
      _syncing = false;
    }
  }

  Future<bool> openStoreInstallPage() => _repository.openPlatformStoreInstallPage();
}