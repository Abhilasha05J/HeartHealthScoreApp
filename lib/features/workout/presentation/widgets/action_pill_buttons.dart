import 'package:flutter/material.dart';

import 'package:heart_health_score/core/theme/app_colors.dart';

/// The "+ New Workout" / "+ Add Exercise" pill pair (green + teal tints).
class ActionPillButtons extends StatelessWidget {
  const ActionPillButtons({super.key, required this.onNewWorkout, required this.onAddExercise});

  final VoidCallback onNewWorkout;
  final VoidCallback onAddExercise;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _Pill(
            icon: Icons.add_circle_outline,
            label: 'New Workout',
            onTap: onNewWorkout,
            bg: AppColors.pillGreenBg,
            border: AppColors.pillGreenBorder,
            fg: AppColors.pillGreenText,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _Pill(
            icon: Icons.add,
            label: 'Add Exercise',
            onTap: onAddExercise,
            bg: AppColors.pillTealBg,
            border: AppColors.pillTealBorder,
            fg: AppColors.pillTealText,
          ),
        ),
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.icon,
    required this.label,
    required this.onTap,
    required this.bg,
    required this.border,
    required this.fg,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color bg;
  final Color border;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: border, width: 1.5),
      ),
      child: InkWell(
        onTap: onTap,
        customBorder: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: fg, size: 22),
              const SizedBox(height: 3),
              Text(
                label,
                style: TextStyle(color: fg, fontWeight: FontWeight.w700, fontSize: 14),
              ),
            ],
          ),
        ),
      ),
    );
  }
}