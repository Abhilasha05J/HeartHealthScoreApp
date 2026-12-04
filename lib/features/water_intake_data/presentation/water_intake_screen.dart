import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:heart_health_score/core/theme/app_colors.dart';
import 'package:heart_health_score/core/theme/app_text_styles.dart';
import 'package:heart_health_score/features/water_intake_data/application/water_intake_providers.dart';
import 'package:heart_health_score/features/water_intake_data/domain/water_intake_data.dart';
import 'widgets/reminder_settings_card.dart';
import 'widgets/water_log_list.dart';
import 'widgets/water_progress_ring.dart';

/// Nested under the Home branch of the app's persistent shell (see
/// app_router.dart's StatefulShellRoute) — this is what keeps the bottom
/// nav bar and the expandable "+" FAB visible on this screen too, both
/// supplied by `HomeShell`, not duplicated here.
class WaterIntakeScreen extends ConsumerStatefulWidget {
  const WaterIntakeScreen({super.key});

  @override
  ConsumerState<WaterIntakeScreen> createState() => _WaterIntakeScreenState();
}

class _WaterIntakeScreenState extends ConsumerState<WaterIntakeScreen> {
  /// Amount added by the + button on the card.
  static const _stepMl = 250;

  /// How many entries "Today's Logs" shows before "View all".
  static const _previewCount = 3;

  final _manualAmountController = TextEditingController(text: '0.5');

  /// True while a − (remove) request is running, so a double tap can't try
  /// to remove the same entry twice.
  bool _removing = false;

  @override
  void dispose() {
    _manualAmountController.dispose();
    super.dispose();
  }

  void _showMessage(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _log(int amountMl, String sourceLabel) async {
    final ok = await ref
        .read(waterIntakeControllerProvider.notifier)
        .logWater(amountMl: amountMl, sourceLabel: sourceLabel);
    if (!ok && mounted) {
      _showMessage("Couldn't save your water entry. Please try again.");
    }
  }

  void _logManualEntry() {
    final liters = double.tryParse(_manualAmountController.text.trim());
    if (liters == null || liters <= 0) return;
    _log((liters * 1000).round(), 'Manual');
  }

  /// − removes the most recent entry (newest is first in the list).
  Future<void> _removeLatest(WaterIntakeData data) async {
    if (_removing || data.todaysLogs.isEmpty) return;
    final clientId = data.todaysLogs.first.clientId;
    if (clientId == null) return;

    setState(() => _removing = true);
    final ok =
    await ref.read(waterIntakeControllerProvider.notifier).deleteLog(clientId);
    if (!mounted) return;
    setState(() => _removing = false);
    if (!ok) _showMessage("Couldn't remove the entry. Please try again.");
  }

  void _openAllLogs() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.scaffoldBackground,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => const _AllLogsSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final asyncData = ref.watch(waterIntakeControllerProvider);

    return Scaffold(
      backgroundColor: AppColors.scaffoldBackground,
      // No `appBar:` here on purpose — see _TopBar below. Using a real
      // Scaffold.appBar paints its color behind the status bar by
      // default, which is what caused the dark bar to bleed into/behind
      // the system status bar. _TopBar instead wraps SafeArea AROUND the
      // colored Container (not inside it), so the actual status-bar
      // strip stays on the Scaffold's default white background —
      // untouched, matching every other screen in the app — and the
      // dark bar only starts right below it.
      body: Column(
        children: [
          const _TopBar(title: 'Water Intake'),
          Expanded(
            child: asyncData.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, stackTrace) => Center(
                child: TextButton(
                  onPressed: () => ref.read(waterIntakeControllerProvider.notifier).refresh(),
                  child: const Text('Couldn\'t load — tap to retry'),
                ),
              ),
              data: (data) => RefreshIndicator(
                onRefresh: () => ref.read(waterIntakeControllerProvider.notifier).refresh(),
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Text(
                                  data.goalLiters == null
                                      ? 'Goal: not set'
                                      : 'Goal: ${data.goalLiters!.toStringAsFixed(1)}L',
                                  style: AppTextStyles.cardTitle.copyWith(fontSize: 16),
                                ),
                                const SizedBox(height: 38),
                                WaterProgressRing(
                                  currentLiters: data.currentLiters,
                                  fraction: data.progressFraction,
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Text('Quick Add',
                                    style: AppTextStyles.cardTitle.copyWith(fontSize: 16)),
                                const SizedBox(height: 54),
                                _AmountStepperCard(
                                  amountMl: _stepMl,
                                  canRemove: !_removing &&
                                      data.todaysLogs.isNotEmpty &&
                                      data.todaysLogs.first.clientId != null,
                                  onAdd: () => _log(_stepMl, 'Quick Add'),
                                  onRemove: () => _removeLatest(data),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 28),
                      Text('Manual Entry', style: AppTextStyles.cardTitle.copyWith(fontSize: 16)),
                      const SizedBox(height: 14),
                      Text('Amount (Liters)', style: AppTextStyles.hint),
                      const SizedBox(height: 8),
                      Container(
                        decoration: BoxDecoration(
                          color: AppColors.lightGreyFill,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: TextField(
                          controller: _manualAmountController,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          style: AppTextStyles.inputValue,
                          decoration: const InputDecoration(
                            border: InputBorder.none,
                            contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      SizedBox(
                        height: 52,
                        child: ElevatedButton.icon(
                          onPressed: _logManualEntry,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFEDF3FE),
                            foregroundColor: AppColors.waterColor,
                            elevation: 4,
                            shadowColor: AppColors.waterColor.withOpacity(0.25),
                            side: BorderSide(
                              color: AppColors.waterColor,
                              width: 0.5,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          icon: const Icon(Icons.add),
                          label: Text(
                            'Log Water',
                            style: AppTextStyles.buttonLabel.copyWith(
                              color: AppColors.waterColor,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 28),

                      // Today's Logs row: title left, "View all" right.
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text("Today's Logs",
                              style: AppTextStyles.cardTitle.copyWith(fontSize: 16)),
                          if (data.todaysLogs.isNotEmpty)
                            InkWell(
                              onTap: _openAllLogs,
                              borderRadius: BorderRadius.circular(8),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                                child: Text(
                                  'View all',
                                  style: AppTextStyles.chipLabel.copyWith(
                                    color: AppColors.accentColor,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      WaterLogList(entries: data.todaysLogs.take(_previewCount).toList()),
                      const SizedBox(height: 28),
                      ReminderSettingsCard(
                        settings: data.reminderSettings,
                        onChanged: (settings) => ref
                            .read(waterIntakeControllerProvider.notifier)
                            .updateReminderSettings(settings),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// "−  250  +" card: + adds [amountMl], − removes the most recent entry.
class _AmountStepperCard extends StatelessWidget {
  const _AmountStepperCard({
    required this.amountMl,
    required this.canRemove,
    required this.onAdd,
    required this.onRemove,
  });

  final int amountMl;
  final bool canRemove;
  final VoidCallback onAdd;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 18),
      decoration: BoxDecoration(
        color: AppColors.conditionTintBlue,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.waterColor.withOpacity(0.2)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _StepButton(
            icon: Icons.remove,
            tooltip: 'Remove last entry',
            onTap: canRemove ? onRemove : null,
          ),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.water_drop_rounded, color: AppColors.waterColor, size: 32),
                const SizedBox(height: 2),
                Semantics(
                  label: '$amountMl millilitres',
                  child: Text(
                    '$amountMl',
                    style: AppTextStyles.cardTitle.copyWith(
                      fontSize: 22,
                      color: AppColors.waterColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
          _StepButton(
            icon: Icons.add,
            tooltip: 'Add $amountMl ml',
            onTap: onAdd,
          ),
        ],
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({required this.icon, required this.tooltip, required this.onTap});

  final IconData icon;
  final String tooltip;

  /// Null = disabled (greyed out).
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        // 40x40 touch target around the 28x28 box.
        child: SizedBox(
          width: 40,
          height: 40,
          child: Center(
            child: Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: AppColors.waterColor.withOpacity(enabled ? 1 : 0.3),
                  width: 1.5,
                ),
              ),
              child: Icon(
                icon,
                size: 18,
                color: AppColors.headingColor.withOpacity(enabled ? 1 : 0.3),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "View all" bottom sheet: every entry for today, each with a delete icon.
/// Watches the controller, so it updates live after a delete.
class _AllLogsSheet extends ConsumerStatefulWidget {
  const _AllLogsSheet();

  @override
  ConsumerState<_AllLogsSheet> createState() => _AllLogsSheetState();
}

class _AllLogsSheetState extends ConsumerState<_AllLogsSheet> {
  String? _error;

  Future<void> _delete(WaterLogEntry entry) async {
    final clientId = entry.clientId;
    if (clientId == null) return;
    final ok =
    await ref.read(waterIntakeControllerProvider.notifier).deleteLog(clientId);
    if (!mounted) return;
    setState(() => _error = ok ? null : "Couldn't remove that entry. Please try again.");
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(waterIntakeControllerProvider).value;
    final entries = data?.todaysLogs ?? const <WaterLogEntry>[];

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      builder: (context, scrollController) {
        return Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.inputText.withOpacity(0.2),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text("Today's Logs",
                      style: AppTextStyles.cardTitle.copyWith(fontSize: 18)),
                  if (data != null)
                    Text(
                      '${data.currentLiters.toStringAsFixed(2)} L total',
                      style: AppTextStyles.chipLabel,
                    ),
                ],
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    _error!,
                    style: AppTextStyles.hint.copyWith(color: AppColors.errorColor),
                  ),
                ),
              ),
            Expanded(
              child: SingleChildScrollView(
                controller: scrollController,
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                child: WaterLogList(entries: entries, onDelete: _delete),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Dark title bar with a back button, deliberately built by hand instead
/// of using `Scaffold.appBar` — see the comment on `WaterIntakeScreen.body`
/// above for why.
class _TopBar extends StatelessWidget {
  const _TopBar({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Container(
        color: AppColors.darkSurface.withOpacity(0.11),
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            IconButton(
              icon: const Icon(Icons.arrow_back, color: AppColors.black),
              onPressed: () => context.pop(),
            ),
            Expanded(
              child: Text(
                title,
                textAlign: TextAlign.center,
                style: AppTextStyles.cardTitle.copyWith(color: AppColors.black, fontSize: 18),
              ),
            ),
            // Balances the back button's width so the title stays
            // visually centered instead of skewing right.
            const SizedBox(width: 48),
          ],
        ),
      ),
    );
  }
}