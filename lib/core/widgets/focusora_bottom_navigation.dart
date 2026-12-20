import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../theme/focusora_colors.dart';
import 'focusora_reference_ui.dart' show FocusOraReferencePanel;

class FocusOraBottomNavigation extends StatelessWidget {
  const FocusOraBottomNavigation({
    super.key,
    required this.currentIndex,
  });

  final int currentIndex;

  static const _destinations = <String>[
    '/home',
    '/analytics',
    '/tasks',
    '/history',
    '/settings',
  ];

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
        child: FocusOraReferencePanel(
          blurSigma: 18,
          radius: 28,
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
          fill: const Color(0xED100B24),
          borderColor: const Color(0x35C5A2FF),
          child: MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.noScaling,
            ),
            child: NavigationBar(
              key: const ValueKey<String>('focusora-bottom-navigation'),
              selectedIndex: currentIndex,
              height: 68,
              elevation: 0,
              shadowColor: Colors.transparent,
              backgroundColor: Colors.transparent,
              indicatorColor: FocusOraColors.primary.withAlpha(72),
              indicatorShape: const StadiumBorder(),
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
                  icon: Icon(Icons.bar_chart_outlined),
                  selectedIcon: Icon(Icons.bar_chart_rounded),
                  label: 'Analytics',
                ),
                NavigationDestination(
                  icon: Icon(Icons.checklist_outlined),
                  selectedIcon: Icon(Icons.checklist_rounded),
                  label: 'Tasks',
                ),
                NavigationDestination(
                  icon: Icon(Icons.history_outlined),
                  selectedIcon: Icon(Icons.history_rounded),
                  label: 'History',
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
