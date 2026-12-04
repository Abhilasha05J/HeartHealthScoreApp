// import 'package:flutter/material.dart';
//
// import 'package:heart_health_score/core/theme/app_colors.dart';
// import 'package:heart_health_score/features/plans/domain/plan_data.dart';
// import 'plan_pill_button.dart';
// import 'recommended_badge.dart';
//
// /// One package card. Content is either a green-checkmark bullet list or a
// /// single paragraph — driven by `package.cardBullets` /
// /// `package.cardParagraph`, matching whichever the source screenshots used
// /// for that specific package (this is real content variation, not a rule
// /// tied to tier or recommended-status).
// class PackageCard extends StatelessWidget {
//   const PackageCard({
//     super.key,
//     required this.package,
//     required this.cardBackground,
//     required this.onButtonTap,
//   });
//
//   final PackageOption package;
//   final Color cardBackground;
//   final VoidCallback onButtonTap;
//
//   @override
//   Widget build(BuildContext context) {
//     final card = Container(
//       width: double.infinity,
//       padding: EdgeInsets.fromLTRB(20, package.isRecommended ? 30 : 20, 20, 20),
//       decoration: BoxDecoration(
//         color: cardBackground,
//         borderRadius: BorderRadius.circular(20),
//       ),
//       child: Column(
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: [
//           Row(
//             crossAxisAlignment: CrossAxisAlignment.start,
//             mainAxisAlignment: MainAxisAlignment.spaceBetween,
//             children: [
//               Expanded(
//                 child: Text(
//                   package.cardTitle,
//                   style: const TextStyle(color: AppColors.black, fontSize: 20, fontWeight: FontWeight.w800),
//                 ),
//               ),
//               Text(
//                 '₹${package.priceRupees}',
//                 style: const TextStyle(color: AppColors.accentColor, fontSize: 20, fontWeight: FontWeight.w800),
//               ),
//             ],
//           ),
//           const SizedBox(height: 4),
//           Text(
//             package.provider,
//             style: const TextStyle(color: AppColors.black, fontSize: 15, fontWeight: FontWeight.w700),
//           ),
//           const SizedBox(height: 16),
//           if (package.cardBullets != null)
//             for (final bullet in package.cardBullets!)
//               Padding(
//                 padding: const EdgeInsets.only(bottom: 10),
//                 child: Row(
//                   crossAxisAlignment: CrossAxisAlignment.start,
//                   children: [
//                     Image.asset('assets/icons/correct.png', width: 20, height: 20),
//                     const SizedBox(width: 10),
//                     Expanded(
//                       child: Text(
//                         bullet,
//                         style: const TextStyle(color: AppColors.black, fontSize: 15, fontWeight: FontWeight.w500),
//                       ),
//                     ),
//                   ],
//                 ),
//               )
//           else
//             Text(
//               package.cardParagraph!,
//               style: const TextStyle(color: AppColors.black, fontSize: 15, fontWeight: FontWeight.w500, height: 1.4),
//             ),
//           const SizedBox(height: 20),
//           PlanPillButton(
//             label: 'View Details',
//             onTap: onButtonTap,
//           ),
//         ],
//       ),
//     );
//
//     if (!package.isRecommended) return card;
//
//     // Stack (not Column) so paint order puts the badge ON TOP of the card
//     // where they overlap — a Column would paint the card second, covering
//     // the badge's bottom edge, which was the bug in the previous version.
//     return Padding(
//       padding: const EdgeInsets.only(top: 20),
//       child: Stack(
//         clipBehavior: Clip.none,
//         children: [
//           card,
//           const Positioned(
//             left: 20,
//             top: -20,
//             child: RecommendedBadge(),
//           ),
//         ],
//       ),
//     );
//   }
// }
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:heart_health_score/core/theme/app_colors.dart';
import '../../domain/plan_data.dart';
import 'plan_pill_button.dart';

/// One package card: grey fill with a tier-tinted border, optional corner
/// badge straddling the top edge, price on the right, then either checkmark
/// bullets or a paragraph, and the "View Details" pill.
class PackageCard extends StatelessWidget {
  const PackageCard({
    super.key,
    required this.package,
    required this.accent,
    required this.onViewDetails,
  });

  final PackageOption package;
  final Color accent;
  final VoidCallback onViewDetails;

  static final _rupees = NumberFormat.decimalPattern('en_IN');

  @override
  Widget build(BuildContext context) {
    final badge = package.badgeLabel;

    final card = Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(24, badge != null ? 34 : 24, 24, 24),
      decoration: BoxDecoration(
        color: AppColors.planCardFill,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: accent.withOpacity(0.18), width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  package.cardTitle,
                  style: const TextStyle(color: AppColors.textPrimary, fontSize: 22, fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '₹${_rupees.format(package.priceRupees)}',
                style: const TextStyle(color: AppColors.textPrimary, fontSize: 26, fontWeight: FontWeight.w800),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            package.provider,
            style: const TextStyle(color: AppColors.planCardText, fontSize: 16, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 18),
          if (package.cardBullets != null)
            for (final bullet in package.cardBullets!)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Image.asset('assets/icons/correct.png', width: 20, height: 20),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        bullet,
                        style: const TextStyle(
                          color: AppColors.planCardText,
                          fontSize: 15,
                          fontWeight: FontWeight.w400,
                          height: 1.3,
                        ),
                      ),
                    ),
                  ],
                ),
              )
          else
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                package.cardParagraph!,
                style: const TextStyle(
                  color: AppColors.planCardText,
                  fontSize: 15.5,
                  fontWeight: FontWeight.w400,
                  height: 1.45,
                ),
              ),
            ),
          const SizedBox(height: 8),
          PlanPillButton(label: 'View Details', onTap: onViewDetails),
        ],
      ),
    );

    if (badge == null) return card;

    // Extra top padding leaves room for the badge, which overlaps the card's
    // top edge. Stack paints the badge after the card, so it sits on top.
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          card,
          Positioned(top: -14, right: 20, child: _CornerBadge(label: badge, color: accent)),
        ],
      ),
    );
  }
}

class _CornerBadge extends StatelessWidget {
  const _CornerBadge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(20)),
      child: Text(
        label,
        style: const TextStyle(
          color: AppColors.white,
          fontSize: 12,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}