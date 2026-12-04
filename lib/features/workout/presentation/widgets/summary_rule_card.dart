import 'package:flutter/material.dart';

import 'package:heart_health_score/core/theme/app_colors.dart';
import 'workout_style.dart';

class SummaryRuleCard extends StatelessWidget {
  const SummaryRuleCard({
    super.key,
    required this.totalBurntCalories,
    required this.distanceActiveKm,
  });

  final int? totalBurntCalories;
  final double? distanceActiveKm;

  @override
  Widget build(BuildContext context) {
    return Container(
      // Shadow lives on the OUTER container; the ClipRRect below would clip it.
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: workoutCardShadow,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: IntrinsicHeight(
          child: Row(
            children: [
              Container(
                width: 7,
                decoration: const BoxDecoration(gradient: AppColors.summaryAccentGradient),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 22),
                  child: Column(
                    children: [
                      _Row(
                        label: 'Total burnt calories',
                        value: totalBurntCalories == null
                            ? '—'
                            : '${formatCount(totalBurntCalories!)} kcal',
                      ),
                      const SizedBox(height: 16),
                      _Row(
                        label: 'Distance while active',
                        value: distanceActiveKm == null
                            ? '—'
                            : '${distanceActiveKm!.toStringAsFixed(1)} km',
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppColors.workoutTextSecondary,
            fontSize: 15,
            fontWeight: FontWeight.w500,
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            color: AppColors.workoutText,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}