import 'package:flutter/material.dart';
import 'package:heart_health_score/core/theme/app_colors.dart';
import 'package:heart_health_score/core/theme/app_text_styles.dart';
import 'package:heart_health_score/features/water_intake_data/domain/water_intake_data.dart';

/// "Today's Logs" list — each entry a light-blue rounded tile with a
/// droplet icon, the amount + source, and the time on the right.
///
/// Pass [onDelete] to show a delete icon on every entry that has a
/// `clientId` (the backend can only delete by client_id).
class WaterLogList extends StatelessWidget {
  const WaterLogList({super.key, required this.entries, this.onDelete});

  final List<WaterLogEntry> entries;
  final ValueChanged<WaterLogEntry>? onDelete;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Text('No entries yet today.', style: AppTextStyles.hint),
      );
    }

    return Column(
      children: [
        for (final entry in entries) ...[
          _LogTile(
            entry: entry,
            onDelete: (onDelete != null && entry.clientId != null)
                ? () => onDelete!(entry)
                : null,
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _LogTile extends StatelessWidget {
  const _LogTile({required this.entry, this.onDelete});

  final WaterLogEntry entry;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.conditionTintBlue,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: const BoxDecoration(
              color: AppColors.white,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.water_drop_outlined, color: AppColors.accentColor, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.amountLabel,
                  style: AppTextStyles.cardTitle.copyWith(fontSize: 15),
                ),
                Text(entry.sourceLabel, style: AppTextStyles.hint),
              ],
            ),
          ),
          Text(entry.timeLabel, style: AppTextStyles.chipLabel),
          if (onDelete != null)
            IconButton(
              onPressed: onDelete,
              tooltip: 'Remove entry',
              visualDensity: VisualDensity.compact,
              icon: Icon(
                Icons.delete_outline_rounded,
                size: 20,
                color: AppColors.errorColor.withOpacity(0.85),
              ),
            ),
        ],
      ),
    );
  }
}