import 'package:flutter/material.dart';
import 'package:heart_health_score/core/theme/app_colors.dart';
import 'widgets/workout_dashboard_body.dart';

/// The "Home" branch content inside [HomeShell] — matches the mockup with
/// no AppBar (the day picker sits directly under the status bar). The
/// standalone "Workout" screen (with AppBar + back button) reuses the same
/// [WorkoutDashboardBody] — see `workout_detail_screen.dart`.
class WorkoutDashboardScreen extends StatelessWidget {
  const WorkoutDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: AppColors.scaffoldBackground,
      child: WorkoutDashboardBody(),
    );
  }
}