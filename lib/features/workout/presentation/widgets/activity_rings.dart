import 'dart:math' as math;
import 'package:flutter/material.dart';

import 'package:heart_health_score/core/theme/app_colors.dart';
import 'package:heart_health_score/features/workout/domain/workout_data.dart';

/// Three concentric gradient progress rings (outer -> inner: steps green,
/// active-time blue, calories purple) with a flame centered, matching the
/// workout mockup. Sized as a fraction of screen width (mockup: ~52%), with
/// stroke and gap proportional to the ring, so it scales on every device.
class ActivityRings extends StatelessWidget {
  const ActivityRings({super.key, required this.summary});

  final DailyActivitySummary summary;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context).width * 0.52;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _RingsPainter(
          stepsProgress: summary.stepsProgress,
          activeMinutesProgress: summary.activeMinutesProgress,
          caloriesProgress: summary.caloriesProgress,
        ),
        child: Center(
          child: Icon(Icons.local_fire_department, color: AppColors.ringGreenDark, size: size * 0.12),
        ),
      ),
    );
  }
}

class _RingsPainter extends CustomPainter {
  _RingsPainter({
    required this.stepsProgress,
    required this.activeMinutesProgress,
    required this.caloriesProgress,
  });

  final double stepsProgress;
  final double activeMinutesProgress;
  final double caloriesProgress;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.shortestSide * 0.087;
    final gap = size.shortestSide * 0.044;
    final center = size.center(Offset.zero);
    final outer = (size.shortestSide - stroke) / 2;

    _drawRing(canvas, center, outer, stroke, AppColors.ringGreenLight, AppColors.ringGreenDark, stepsProgress);
    _drawRing(canvas, center, outer - stroke - gap, stroke, AppColors.ringBlueLight, AppColors.ringBlueDark,
        activeMinutesProgress);
    _drawRing(canvas, center, outer - (stroke + gap) * 2, stroke, AppColors.ringPurpleLight,
        AppColors.ringPurpleDark, caloriesProgress);
  }

  void _drawRing(
      Canvas canvas,
      Offset center,
      double radius,
      double stroke,
      Color light,
      Color dark,
      double progress,
      ) {
    final rect = Rect.fromCircle(center: center, radius: radius);

    // Light bottom-left -> dark top-right, as in the mockup.
    final shader = LinearGradient(
      begin: Alignment.bottomLeft,
      end: Alignment.topRight,
      colors: [light, dark],
    ).createShader(rect);

    canvas.drawArc(
      rect,
      0,
      2 * math.pi,
      false,
      Paint()
        ..color = dark.withValues(alpha: 0.12)
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round,
    );

    canvas.drawArc(
      rect,
      -math.pi / 2,
      2 * math.pi * progress.clamp(0.0, 1.0),
      false,
      Paint()
        ..shader = shader
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _RingsPainter oldDelegate) {
    return oldDelegate.stepsProgress != stepsProgress ||
        oldDelegate.activeMinutesProgress != activeMinutesProgress ||
        oldDelegate.caloriesProgress != caloriesProgress;
  }
}