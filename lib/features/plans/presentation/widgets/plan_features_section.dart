import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

/// "EVERY PLAN INCLUDES" label with the two feature cards. Static content
/// (same for every tier), so it lives here rather than in the repository.
class PlanFeaturesSection extends StatelessWidget {
  const PlanFeaturesSection({super.key});

  static const _features = [
    (
      asset: 'assets/icons/certifiedlabs.png',
      title: '100% Certified Labs',
      body: 'Barcoded vacuum tubes & chilled transit kits.',
    ),
    (
      asset: 'assets/icons/smartreport.png',
      title: 'Digital Smart Report',
      body: 'Interactive graphs with metabolic risk scores.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'EVERY PLAN INCLUDES',
          style: TextStyle(
            color: AppColors.planSectionLabel,
            fontSize: 14,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 12),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _FeatureCard(feature: _features[0])),
              const SizedBox(width: 12),
              Expanded(child: _FeatureCard(feature: _features[1])),
            ],
          ),
        ),
      ],
    );
  }
}

class _FeatureCard extends StatelessWidget {
  const _FeatureCard({required this.feature});

  final ({String asset, String title, String body}) feature;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.planFeatureCardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Image.asset(feature.asset, width: 48, height: 48),
          const SizedBox(height: 12),
          Text(
            feature.title,
            style: const TextStyle(color: AppColors.textPrimary, fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            feature.body,
            style: const TextStyle(color: AppColors.planSubtleText, fontSize: 14, height: 1.35),
          ),
        ],
      ),
    );
  }
}
