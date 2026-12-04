// import 'package:flutter/material.dart';
//
// import 'package:heart_health_score/core/theme/app_colors.dart';
// import 'package:heart_health_score/features/plans/domain/plan_data.dart';
//
//
// class PlanTierTabBar extends StatelessWidget {
//   const PlanTierTabBar({super.key, required this.selected, required this.onSelect});
//
//   final PlanTierKey selected;
//   final ValueChanged<PlanTierKey> onSelect;
//
//   static const _tabs = [
//     (key: PlanTierKey.basic, label: 'Basic'),
//     (key: PlanTierKey.moderate, label: 'Moderate'),
//     (key: PlanTierKey.advance, label: 'Advance'),
//   ];
//
//   @override
//   Widget build(BuildContext context) {
//     return Row(
//       mainAxisAlignment: MainAxisAlignment.spaceBetween,
//       children: [
//         for (final tab in _tabs) _TabItem(label: tab.label, active: tab.key == selected, onTap: () => onSelect(tab.key)),
//       ],
//     );
//   }
// }
//
// class _TabItem extends StatelessWidget {
//   const _TabItem({required this.label, required this.active, required this.onTap});
//
//   final String label;
//   final bool active;
//   final VoidCallback onTap;
//
//   @override
//   Widget build(BuildContext context) {
//     return InkWell(
//       onTap: onTap,
//       child: Column(
//         mainAxisSize: MainAxisSize.min,
//         children: [
//           Text(
//             label,
//             style: TextStyle(
//               fontSize: active ? 22 : 19,
//               fontWeight: active ? FontWeight.w800 : FontWeight.w400,
//               color: active ? AppColors.accentColor : AppColors.black,
//             ),
//           ),
//           const SizedBox(height: 4),
//           Container(
//             height: 2,
//             width: active ? 56 : 0,
//             color: AppColors.accentColor,
//           ),
//         ],
//       ),
//     );
//   }
// }
import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../domain/plan_data.dart';

/// Basic / Moderate / Advance tabs on a hairline divider. The active tab is
/// accent-colored with a rounded underline, plus its chip (POPULAR /
/// EXECUTIVE) when the tier has one.
class PlanTierTabBar extends StatelessWidget {
  const PlanTierTabBar({
    super.key,
    required this.tiers,
    required this.selected,
    required this.onSelect,
  });

  final List<PlanTierData> tiers;
  final PlanTierKey selected;
  final ValueChanged<PlanTierKey> onSelect;

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.bottomCenter,
      children: [
        Container(height: 1, color: AppColors.planTabDivider),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (final tier in tiers)
              _TabItem(
                tier: tier,
                active: tier.key == selected,
                onTap: () => onSelect(tier.key),
              ),
          ],
        ),
      ],
    );
  }
}

class _TabItem extends StatelessWidget {
  const _TabItem({required this.tier, required this.active, required this.onTap});

  final PlanTierData tier;
  final bool active;
  final VoidCallback onTap;

  (Color bg, Color fg)? get _chipColors {
    switch (tier.key) {
      case PlanTierKey.moderate:
        return (AppColors.planPopularChipBg, AppColors.planPopularChipText);
      case PlanTierKey.advance:
        return (AppColors.planExecutiveChipBg, AppColors.planExecutiveChipText);
      case PlanTierKey.basic:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final chipColors = _chipColors;
    final showChip = active && tier.tabChip != null && chipColors != null;

    return InkWell(
      onTap: onTap,
      child: IntrinsicWidth(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  tier.tabLabel,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w400,
                    color: active ? AppColors.accentColor : AppColors.planTabInactive,
                  ),
                ),
                if (showChip) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: chipColors.$1,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      tier.tabChip!,
                      style: TextStyle(
                        color: chipColors.$2,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 10),
            Container(
              height: 3,
              decoration: BoxDecoration(
                color: active ? AppColors.accentColor : Colors.transparent,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ],
        ),
      ),
    );
  }
}