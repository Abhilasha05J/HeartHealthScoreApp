import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heart_health_score/core/utils/uuid_v4.dart';
import 'package:heart_health_score/features/auth/application/auth_providers.dart';
import 'package:heart_health_score/features/water_intake_data/data/api_water_intake_repository.dart';
import 'package:heart_health_score/features/water_intake_data/domain/water_intake_data.dart';
import 'package:heart_health_score/features/water_intake_data/domain/water_intake_repository.dart';

/// ASSUMPTION: `dioProvider` is the app's shared Dio provider (the one the
/// other Api…Repository providers read). Rename to match your project.
///
/// To go back to seeded data for UI-only work, return
/// `MockWaterIntakeRepository()` here instead.
final waterIntakeRepositoryProvider = Provider<WaterIntakeRepository>((ref) {
  return ApiWaterIntakeRepository(ref.watch(dioProvider));
});

/// Loads on creation. Logging is optimistic: the entry shows at once, then
/// the server's numbers replace it. A failed log removes the entry again and
/// the method returns false (the screen shows a SnackBar). A failed log
/// never replaces the screen with an error state.
class WaterIntakeController extends StateNotifier<AsyncValue<WaterIntakeData>> {
  WaterIntakeController(this._repository) : super(const AsyncValue.loading()) {
    _load();
  }

  final WaterIntakeRepository _repository;

  /// Entries shown but not yet confirmed by the server, by client_id, in tap
  /// order. Re-applied on top of every server response so a slow earlier
  /// request cannot make a later tap disappear.
  final Map<String, WaterLogEntry> _pending = {};

  /// Requests run one after another so responses cannot arrive out of order.
  Future<void> _queue = Future.value();

  Future<void> _load() async {
    state = const AsyncValue.loading();
    try {
      final data = await _repository.fetchWaterIntake();
      state = AsyncValue.data(_withPending(data));
    } catch (error, stackTrace) {
      state = AsyncValue.error(error, stackTrace);
    }
  }

  Future<void> refresh() => _load();

  /// Returns true once the server has the entry.
  Future<bool> logWater({required int amountMl, required String sourceLabel}) {
    final clientId = uuidV4(); // one id per tap, reused on every retry
    final loggedAt = DateTime.now();

    final entry = WaterLogEntry(
      clientId: clientId,
      amountMl: amountMl,
      sourceLabel: sourceLabel,
      loggedAt: loggedAt,
    );
    _pending[clientId] = entry;

    final current = state.value;
    if (current != null) {
      state = AsyncValue.data(current.copyWith(
        currentLiters: current.currentLiters + amountMl / 1000,
        todaysLogs: [entry, ...current.todaysLogs],
      ));
    }

    final result = _queue.then((_) async {
      try {
        final updated = await _repository.logWater(
          clientId: clientId,
          amountMl: amountMl,
          sourceLabel: sourceLabel,
          loggedAt: loggedAt,
        );
        _pending.remove(clientId);
        state = AsyncValue.data(_withPending(updated));
        return true;
      } catch (_) {
        _pending.remove(clientId);
        final now = state.value;
        if (now != null) {
          final liters = now.currentLiters - amountMl / 1000;
          state = AsyncValue.data(now.copyWith(
            currentLiters: liters < 0 ? 0 : liters,
            todaysLogs: [
              for (final e in now.todaysLogs)
                if (e.clientId != clientId) e,
            ],
          ));
        }
        return false;
      }
    });
    _queue = result.then((_) {});
    return result;
  }

  /// Returns false if the entry could not be removed (older than yesterday,
  /// or a network failure). State is left as it was in that case.
  /// Runs through the same queue as logging, so removing an entry that is
  /// still being saved cannot be undone when that save lands.
  Future<bool> deleteLog(String clientId) {
    final result = _queue.then((_) async {
      try {
        final updated = await _repository.deleteLog(clientId);
        state = AsyncValue.data(_withPending(updated));
        return true;
      } catch (_) {
        return false;
      }
    });
    _queue = result.then((_) {});
    return result;
  }

  Future<void> updateReminderSettings(ReminderSettings settings) async {
    final current = state.value;
    if (current == null) return;
    // Optimistic update so toggles/chips feel instant.
    state = AsyncValue.data(current.copyWith(reminderSettings: settings));
    try {
      await _repository.updateReminderSettings(settings);
    } catch (error, stackTrace) {
      state = AsyncValue.error(error, stackTrace);
    }
  }

  WaterIntakeData _withPending(WaterIntakeData data) {
    final serverIds = {for (final e in data.todaysLogs) e.clientId};
    final extra = [
      for (final e in _pending.values)
        if (!serverIds.contains(e.clientId)) e,
    ];
    if (extra.isEmpty) return data;
    final extraMl = extra.fold<int>(0, (sum, e) => sum + e.amountMl);
    return data.copyWith(
      currentLiters: data.currentLiters + extraMl / 1000,
      todaysLogs: [...extra.reversed, ...data.todaysLogs], // newest first
    );
  }
}

final waterIntakeControllerProvider =
StateNotifierProvider<WaterIntakeController, AsyncValue<WaterIntakeData>>((ref) {
  // Rebuilds (fresh load) when the user signs in/out, so one account's water
  // log can never show under another.
  ref.watch(currentUserProvider.select((u) => u == null));
  return WaterIntakeController(ref.watch(waterIntakeRepositoryProvider));
});