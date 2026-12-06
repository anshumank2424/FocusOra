import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../theme/focusora_colors.dart';

class FocusOraBottomNavigation extends StatelessWidget {
  const FocusOraBottomNavigation({
    super.key,
    required this.currentIndex,
  });

  final int currentIndex;

  static const _destinations = <String>['/home', '/history', '/analytics'];

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: FocusOraColors.background,
        border: Border(
          top: BorderSide(color: Colors.white.withAlpha(18), width: 1),
        ),
      ),
      child: SafeArea(
        top: false,
        child: NavigationBar(
          key: const ValueKey<String>('focusora-bottom-navigation'),
          selectedIndex: currentIndex,
          height: 74,
          elevation: 0,
          shadowColor: Colors.transparent,
          backgroundColor: FocusOraColors.background,
          indicatorColor: FocusOraColors.primary.withAlpha(58),
          indicatorShape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          animationDuration: const Duration(milliseconds: 220),
          onDestinationSelected: (index) {
            if (index != currentIndex) context.go(_destinations[index]);
          },
          destinations: const <NavigationDestination>[
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home_rounded),
              label: 'Home',
            ),
            NavigationDestination(
              icon: Icon(Icons.play_circle_outline_rounded),
              selectedIcon: Icon(Icons.play_circle_fill_rounded),
              label: 'Sessions',
            ),
            NavigationDestination(
              icon: Icon(Icons.bar_chart_outlined),
              selectedIcon: Icon(Icons.bar_chart_rounded),
              label: 'Analytics',
            ),
          ],
        ),
      ),
    );
  }
}
