import 'package:flutter/material.dart';

import 'package:heart_health_score/core/theme/app_colors.dart';
import 'package:heart_health_score/core/theme/app_text_styles.dart';
import 'package:heart_health_score/features/workout/domain/workout_data.dart';

class WeeklyStepsChart extends StatelessWidget {
  const WeeklyStepsChart({
    super.key,
    required this.points,
    required this.target,
    this.onSeeAll,
  });

  final List<WeeklyStepsPoint> points;
  final int? target;
  final VoidCallback? onSeeAll;

  /// Shared width of a bar slot and its day label, so their centres line up.
  static const double _slot = 28;

  String _targetLabel(int t) =>
      t % 1000 == 0 ? 'Target ${t ~/ 1000}k' : 'Target ${(t / 1000).toStringAsFixed(1)}k';

  @override
  Widget build(BuildContext context) {
    final t = target;
    var maxSteps = t ?? 0;
    for (final p in points) {
      if ((p.steps ?? 0) > maxSteps) maxSteps = p.steps!;
    }
    if (maxSteps == 0) maxSteps = 1;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.workoutCardBg,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Steps over last 7 days', style: AppTextStyles.cardTitle.copyWith(fontSize: 16)),
              if (onSeeAll != null)
                InkWell(
                  onTap: onSeeAll,
                  child: const Icon(Icons.chevron_right, color: AppColors.hintText),
                ),
            ],
          ),
          const SizedBox(height: 28),
          SizedBox(
            height: 180,
            child: LayoutBuilder(
              builder: (context, constraints) {
                const topInset = 24.0;
                final plotHeight = constraints.maxHeight - topInset;
                return Stack(
                  children: [
                    if (t != null)
                      Positioned(
                        left: 0,
                        right: 0,
                        // Line centre uses the same scale as the bars.
                        top: topInset + plotHeight * (1 - t / maxSteps) - 10,
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: AppColors.workoutTargetChipBg,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                _targetLabel(t),
                                style: const TextStyle(
                                  color: AppColors.ringGreen,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: CustomPaint(
                                size: const Size(double.infinity, 1),
                                painter: _DashedLinePainter(
                                  color: AppColors.ringGreen.withValues(alpha: 0.5),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    Positioned.fill(
                      top: topInset,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: points.map((p) {
                          final h = p.steps == null ? 6.0 : plotHeight * (p.steps! / maxSteps);
                          final atTarget = t != null && p.steps != null && p.steps! >= t;
                          return _Bar(
                            height: h < 6 ? 6.0 : h,
                            color: atTarget ? AppColors.ringGreen : AppColors.chipUnselectedGrey,
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: points.map((p) {
              final atTarget = t != null && p.steps != null && p.steps! >= t;
              return SizedBox(
                width: _slot,
                child: Text(
                  p.dayLabel,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: atTarget ? AppColors.ringGreen : AppColors.hintText,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.height, required this.color});

  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: WeeklyStepsChart._slot,
      height: height,
      child: Center(
        child: Container(
          width: 14,
          height: height,
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(7)),
        ),
      ),
    );
  }
}

class _DashedLinePainter extends CustomPainter {
  _DashedLinePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    const dashWidth = 4.0;
    const dashSpace = 4.0;
    double startX = 0;
    while (startX < size.width) {
      canvas.drawLine(Offset(startX, 0), Offset(startX + dashWidth, 0), paint);
      startX += dashWidth + dashSpace;
    }
  }

  @override
  bool shouldRepaint(covariant _DashedLinePainter oldDelegate) => oldDelegate.color != color;
}