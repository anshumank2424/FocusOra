import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../theme/focusora_colors.dart';

class FocusOraBottomNavigation extends StatelessWidget {
  const FocusOraBottomNavigation({
    super.key,
    required this.currentIndex,
  });

  final int currentIndex;

  static const _destinations = <String>[
    '/home',
    '/tasks',
    '/focus',
    '/analytics',
    '/settings',
  ];

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: FocusOraColors.background,
        border: Border(
          top: BorderSide(color: Colors.white.withAlpha(14), width: 1),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 5, 4, 3),
          child: MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.noScaling,
            ),
            child: NavigationBar(
              key: const ValueKey<String>('focusora-bottom-navigation'),
              selectedIndex: currentIndex,
              height: 72,
              elevation: 0,
              shadowColor: Colors.transparent,
              backgroundColor: FocusOraColors.background,
              indicatorColor: FocusOraColors.primary.withAlpha(54),
              indicatorShape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(13),
              ),
              labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
              animationDuration: const Duration(milliseconds: 220),
              onDestinationSelected: (index) => context.go(_destinations[index]),
              destinations: const <NavigationDestination>[
                NavigationDestination(
                  icon: Icon(Icons.home_outlined),
                  selectedIcon: Icon(Icons.home_rounded),
                  label: 'Home',
                ),
                NavigationDestination(
                  icon: Icon(Icons.checklist_outlined),
                  selectedIcon: Icon(Icons.checklist_rounded),
                  label: 'Tasks',
                ),
                NavigationDestination(
                  icon: Icon(Icons.track_changes_outlined),
                  selectedIcon: Icon(Icons.track_changes_rounded),
                  label: 'Focus',
                ),
                NavigationDestination(
                  icon: Icon(Icons.bar_chart_outlined),
                  selectedIcon: Icon(Icons.bar_chart_rounded),
                  label: 'Analytics',
                ),
                NavigationDestination(
                  icon: Icon(Icons.settings_outlined),
                  selectedIcon: Icon(Icons.settings_rounded),
                  label: 'Settings',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
