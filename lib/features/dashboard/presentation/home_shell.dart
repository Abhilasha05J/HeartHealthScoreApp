import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import 'package:heart_health_score/core/theme/app_colors.dart';
import 'package:heart_health_score/core/theme/app_text_styles.dart';
import 'widgets/expandable_log_fab.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  /// Tabs visited before the current one (most recent last).
  final List<int> _history = [];
  late int _lastIndex = widget.navigationShell.currentIndex;
  bool _goingBack = false;

  /// Called from build, so it sees every tab change no matter how it
  /// happened (bottom nav, context.go(AppRoutes.profile), etc.).
  void _trackIndex(int index) {
    if (index == _lastIndex) return;
    if (_goingBack) {
      _goingBack = false; // caused by a back press, don't record it
    } else {
      // Keep one entry per tab: the most recent visit.
      _history.remove(index);
      _history.remove(_lastIndex);
      _history.add(_lastIndex);
    }
    _lastIndex = index;
  }

  Future<bool> _onBack() async {
    debugPrint('back pressed, history=$_history, index=${widget.navigationShell.currentIndex}');

    // Let a pushed screen inside a tab (e.g. Water Intake) pop first.
    if (GoRouter.of(context).canPop()) return false;

    final current = widget.navigationShell.currentIndex;
    _history.removeWhere((i) => i == current); // never "go back" to where we are

    if (_history.isNotEmpty) {
      _goingBack = true;
      widget.navigationShell.goBranch(_history.removeLast());
      return true;
    }
    if (current != 0) {
      _goingBack = true;
      widget.navigationShell.goBranch(0);
      return true;
    }
    SystemNavigator.pop(); // on Home with nothing left: close the app
    return true;
  }
  @override
  Widget build(BuildContext context) {
    final navigationShell = widget.navigationShell;
    _trackIndex(navigationShell.currentIndex);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      SystemNavigator.setFrameworkHandlesBack(true);
    });

    return BackButtonListener(
      onBackButtonPressed: _onBack,
      child: Scaffold(
        body: navigationShell,
        floatingActionButton: const ExpandableLogFab(),
        bottomNavigationBar: _BottomNavBar(
          currentIndex: navigationShell.currentIndex,
          onTap: (index) => navigationShell.goBranch(
            index,
            initialLocation: index == navigationShell.currentIndex,
          ),
        ),
      ),
    );
  }
}


class _BottomNavBar extends StatelessWidget {
  const _BottomNavBar({required this.currentIndex, required this.onTap});

  final int currentIndex;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _NavItem(
              label: 'Home',
              path: 'assets/icons/home.png',
              selected: currentIndex == 0,
              onTap: () => onTap(0),
            ),
            _NavItem(
              label: 'Reminder',
              path: 'assets/icons/reminder.png',
              selected: currentIndex == 1,
              onTap: () => onTap(1),
            ),
            _NavItem(
              label: 'Profile',
              path: 'assets/icons/profile.png',
              selected: currentIndex == 2,
              onTap: () => onTap(2),
            ),
            _NavItem(
              label: 'Plans',
              path: 'assets/icons/plans.png',
              selected: currentIndex == 3,
              onTap: () => onTap(3),
            ),
            _NavItem(
              label: 'Parameters',
              path: 'assets/icons/parameters.png',
              selected: currentIndex == 4,
              onTap: () => onTap(4),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.label,
    required this.path,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String path;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected
        ? AppColors.accentColor
        : AppColors.inputText.withOpacity(0.45);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: 8,
          vertical: 4,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ColorFiltered(
              colorFilter: ColorFilter.mode(
                color,
                BlendMode.srcIn,
              ),
              child: Image.asset(
                path,
                width: 24,
                height: 24,
                fit: BoxFit.contain,
              ),
            ),

            const SizedBox(height: 4),

            Text(
              label,
              style: AppTextStyles.chipLabel.copyWith(
                fontSize: 11,
                color: color,
                fontWeight:
                selected ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}