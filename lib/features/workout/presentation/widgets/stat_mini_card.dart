import 'package:flutter/material.dart';

import 'package:heart_health_score/core/theme/app_colors.dart';
import 'package:heart_health_score/features/workout/domain/workout_data.dart';
import 'animated_gradient_divider.dart';
import 'workout_style.dart';

class StatMiniCardRow extends StatelessWidget {
  const StatMiniCardRow({super.key, required this.summary});

  final DailyActivitySummary summary;

  String _v(int? v) => v == null ? '—' : formatCount(v);
  String _t(int? v) => v == null ? '' : '/${formatCount(v)}';

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _StatMiniCard(
            label: 'Steps',
            color: AppColors.statGreen,
            tint: AppColors.ringGreenDark,
            value: _v(summary.steps),
            target: _t(summary.stepsTarget),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: _StatMiniCard(
            label: 'Active time',
            color: AppColors.statBlue,
            tint: AppColors.ringBlueDark,
            value: _v(summary.activeMinutes),
            unit: summary.activeMinutes == null ? null : 'm',
            target: _t(summary.activeMinutesTarget),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: _StatMiniCard(
            label: 'Calories',
            color: AppColors.statPurple,
            tint: AppColors.ringPurpleDark,
            value: _v(summary.calories),
            target: _t(summary.caloriesTarget),
          ),
        ),
      ],
    );
  }
}

class _StatMiniCard extends StatelessWidget {
  const _StatMiniCard({
    required this.label,
    required this.color,
    required this.tint,
    required this.value,
    required this.target,
    this.unit,
  });

  final String label;
  final Color color;
  final Color tint;
  final String value;
  final String? unit;
  final String target;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 17, horizontal: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        boxShadow: workoutCardShadow,
        // Opaque colours on purpose: a translucent fill would let the
        // shadow show through the card.
        gradient: RadialGradient(
          center: Alignment.topRight,
          radius: 1.1,
          colors: [Color.alphaBlend(tint.withValues(alpha: 0.2), Colors.white), Colors.white],
        ),
      ),
      child: Column(
        children: [
          Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 15)),
          const SizedBox(height: 2),
          RichText(
            text: TextSpan(
              children: [
                TextSpan(
                  text: value,
                  style: const TextStyle(
                    color: AppColors.workoutText,
                    fontWeight: FontWeight.w800,
                    fontSize: 26,
                  ),
                ),
                if (unit != null)
                  TextSpan(
                    text: ' $unit',
                    style: const TextStyle(
                      color: AppColors.workoutText,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 11),
          GradientDivider(color: color),
          const SizedBox(height: 10),
          Text(
            target,
            style: const TextStyle(
              color: AppColors.workoutTextSecondary,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}