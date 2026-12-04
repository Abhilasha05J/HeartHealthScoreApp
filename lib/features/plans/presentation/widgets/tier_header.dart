// import 'package:flutter/material.dart';
//
// import 'package:heart_health_score/core/theme/app_colors.dart';
// import 'package:heart_health_score/features/plans/domain/plan_data.dart';
//
// /// Icon + "Moderate: Health Plus" + description, at the top of each tier's
// /// notched wrapper card.
// class TierHeader extends StatelessWidget {
//   const TierHeader({super.key, required this.tier});
//
//   final PlanTierData tier;
//
//   @override
//   Widget build(BuildContext context) {
//     return Column(
//       crossAxisAlignment: CrossAxisAlignment.start,
//       children: [
//         Row(
//           children: [
//             Image.asset(tier.iconAssetPath, width: 26, height: 26),
//             const SizedBox(width: 10),
//             Expanded(
//               child: Text(
//                 tier.titleLine,
//                 style: const TextStyle(color: AppColors.black, fontSize: 18, fontWeight: FontWeight.w800),
//               ),
//             ),
//           ],
//         ),
//         const SizedBox(height: 10),
//         Text(
//           tier.description,
//           style: const TextStyle(color: AppColors.black, fontSize: 15, fontWeight: FontWeight.w500, height: 1.4),
//         ),
//         const SizedBox(height: 24),
//       ],
//     );
//   }
// }
import 'package:flutter/material.dart';

import 'package:heart_health_score/core/theme/app_colors.dart';
import 'package:heart_health_score/features/plans/domain/plan_data.dart';

/// Tinted icon tile + tier title + description.
class TierHeader extends StatelessWidget {
  const TierHeader({super.key, required this.tier});

  final PlanTierData tier;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 52,
          height: 52,
          alignment: Alignment.center,
          child: Image.asset(tier.iconAssetPath, width: 52, height: 52),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tier.titleLine,
                style: const TextStyle(color: AppColors.textPrimary, fontSize: 22, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(
                tier.description,
                style: const TextStyle(
                  color: AppColors.planSubtleText,
                  fontSize: 14,
                  fontWeight: FontWeight.w400,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}