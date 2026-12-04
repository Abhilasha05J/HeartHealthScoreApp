import 'package:heart_health_score/features/water_intake_data/domain/water_intake_data.dart';
import 'package:heart_health_score/features/water_intake_data/domain/water_intake_repository.dart';

/// UI-only mock, in memory. No longer the default: see
/// `waterIntakeRepositoryProvider`, which now returns
/// `ApiWaterIntakeRepository`. Kept for UI work without a backend.
class MockWaterIntakeRepository implements WaterIntakeRepository {
  WaterIntakeData _state = WaterIntakeData(
    goalLiters: 4.0,
    currentLiters: 2.5,
    todaysLogs: [
      WaterLogEntry(
        clientId: 'mock-3',
        amountMl: 500,
        sourceLabel: 'Quick Add',
        loggedAt: DateTime(2026, 1, 1, 14, 30),
      ),
      WaterLogEntry(
        clientId: 'mock-2',
        amountMl: 1000,
        sourceLabel: 'Manual',
        loggedAt: DateTime(2026, 1, 1, 10, 15),
      ),
      WaterLogEntry(
        clientId: 'mock-1',
        amountMl: 1000,
        sourceLabel: 'Quick Add',
        loggedAt: DateTime(2026, 1, 1, 7, 0),
      ),
    ],
    reminderSettings: ReminderSettings(
      enabled: true,
      time: DateTime(2026, 1, 1, 21, 0), // 9:00 PM
      remindEveryEnabled: true,
      remindEveryHours: 2,
      daySelectionMode: DaySelectionMode.specificDaysOfWeek,
      selectedDaysOfWeek: const {
        Weekday.mon,
        Weekday.tue,
        Weekday.wed,
        Weekday.thu,
        Weekday.fri,
      },
    ),
  );

  @override
  Future<WaterIntakeData> fetchWaterIntake() async {
    await Future.delayed(const Duration(milliseconds: 500));
    return _state;
  }

  @override
  Future<WaterIntakeData> logWater({
    required String clientId,
    required int amountMl,
    required String sourceLabel,
    required DateTime loggedAt,
  }) async {
    await Future.delayed(const Duration(milliseconds: 300));
    // Same client_id twice = saved once, like the real API.
    if (_state.todaysLogs.any((e) => e.clientId == clientId)) return _state;
    final entry = WaterLogEntry(
      clientId: clientId,
      amountMl: amountMl,
      sourceLabel: sourceLabel,
      loggedAt: loggedAt,
    );
    _state = _state.copyWith(
      currentLiters: _state.currentLiters + (amountMl / 1000),
      todaysLogs: [entry, ..._state.todaysLogs],
    );
    return _state;
  }

  @override
  Future<WaterIntakeData> deleteLog(String clientId) async {
    await Future.delayed(const Duration(milliseconds: 300));
    final removed = _state.todaysLogs.where((e) => e.clientId == clientId);
    if (removed.isEmpty) return _state;
    _state = _state.copyWith(
      currentLiters: _state.currentLiters - removed.first.amountMl / 1000,
      todaysLogs: [
        for (final e in _state.todaysLogs)
          if (e.clientId != clientId) e,
      ],
    );
    return _state;
  }

  @override
  Future<ReminderSettings> updateReminderSettings(ReminderSettings settings) async {
    await Future.delayed(const Duration(milliseconds: 300));
    _state = _state.copyWith(reminderSettings: settings);
    return settings;
  }
}