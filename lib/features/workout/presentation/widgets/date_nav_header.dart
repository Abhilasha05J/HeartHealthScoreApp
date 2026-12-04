import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:heart_health_score/core/theme/app_colors.dart';
import 'workout_style.dart';

/// "< Today, 12 Aug >" pill with prev/next chevrons for paging the selected
/// activity date by one day. The label is tappable and opens a calendar
/// (`showDatePicker`) to jump straight to any date.
class DateNavHeader extends StatelessWidget {
  const DateNavHeader({
    super.key,
    required this.date,
    required this.onPrevious,
    required this.onNext,
    required this.onDateSelected,
  });

  final DateTime date;
  final VoidCallback onPrevious;

  /// null disables the chevron (used on today: no future data).
  final VoidCallback? onNext;

  /// Called with the date chosen from the calendar picker.
  final ValueChanged<DateTime> onDateSelected;

  bool get _isToday {
    final now = DateTime.now();
    return date.year == now.year && date.month == now.month && date.day == now.day;
  }

  Future<void> _openCalendar(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: date,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      // Restyles the default Material date picker to the app's accent colour.
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(context).colorScheme.copyWith(
              primary: AppColors.accentColor,
              onPrimary: AppColors.white,
              onSurface: AppColors.inputText,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) onDateSelected(picked);
  }

  @override
  Widget build(BuildContext context) {
    final label = _isToday
        ? 'Today, ${DateFormat('d MMM').format(date)}'
        : DateFormat('EEE, d MMM').format(date);

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _NavChevron(icon: Icons.chevron_left, onTap: onPrevious),
        const SizedBox(width: 6),
        InkWell(
          onTap: () => _openCalendar(context),
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 7),
            decoration: BoxDecoration(
              color: AppColors.workoutChipBg,
              borderRadius: BorderRadius.circular(20),
              boxShadow: workoutCardShadow,
            ),
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: AppColors.workoutText,
              ),
            ),
          ),
        ),
        const SizedBox(width: 6),
        _NavChevron(icon: Icons.chevron_right, onTap: onNext),
      ],
    );
  }
}

class _NavChevron extends StatelessWidget {
  const _NavChevron({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: SizedBox(
        // 44dp tap target around the 20x26 visual from the mockup.
        width: 44,
        height: 44,
        child: Center(
          child: Container(
            width: 20,
            height: 26,
            decoration: BoxDecoration(
              color: const Color(0xFFF5F5F5),
              borderRadius: BorderRadius.circular(9),
              boxShadow: workoutCardShadow,
            ),
            child: Icon(
              icon,
              size: 16,
              color: onTap == null ? AppColors.hintText : AppColors.workoutTextSecondary,
            ),
          ),
        ),
      ),
    );
  }
}