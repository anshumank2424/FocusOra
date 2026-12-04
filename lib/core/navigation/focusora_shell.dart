import 'package:flutter/material.dart';

import '../../features/analytics/presentation/analytics_screen.dart';
import '../../features/blocking/presentation/app_blocker_screen.dart';
import '../../features/focus/presentation/focus_dashboard_screen.dart';
import '../../features/focus/presentation/pomodoro_screen.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/settings/presentation/profile_screen.dart';
import '../../features/settings/presentation/youtube_study_mode_screen.dart';
import '../theme/app_theme.dart';

class FocusOraShell extends StatefulWidget {
  const FocusOraShell({super.key});

  @override
  State<FocusOraShell> createState() => _FocusOraShellState();
}

class _FocusOraShellState extends State<FocusOraShell> {
  int _selectedIndex = 0;

  void _selectTab(int index) {
    if (mounted) setState(() => _selectedIndex = index);
  }

  void _openPomodoro() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PomodoroScreen(
          onUseFocusTimer: () {
            Navigator.of(context).pop();
            _selectTab(1);
          },
        ),
      ),
    );
  }

  void _openYouTubeStudyMode() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const YouTubeStudyModeScreen(),
      ),
    );
  }

  void _openFocusShieldPreview() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => FocusModeActiveScreen(
          onReturnToFocus: () {
            Navigator.of(context).pop();
            _selectTab(1);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      HomeScreen(
        onOpenFocus: () => _selectTab(1),
        onOpenPomodoro: _openPomodoro,
        onOpenAnalytics: () => _selectTab(2),
        onOpenBlockers: () => _selectTab(3),
      ),
      FocusDashboardScreen(
        onOpenAnalytics: () => _selectTab(2),
        onBackHome: () => _selectTab(0),
      ),
      const AnalyticsScreen(),
      AppBlockerScreen(onPreviewShield: _openFocusShieldPreview),
      ProfileScreen(
        onOpenBlockers: () => _selectTab(3),
        onOpenYouTubeStudyMode: _openYouTubeStudyMode,
      ),
    ];

    return Scaffold(
      body: IndexedStack(index: _selectedIndex, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: _selectTab,
        backgroundColor: AppTheme.surface,
        indicatorColor: AppTheme.brandPurple.withOpacity(0.20),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.bolt_outlined),
            selectedIcon: Icon(Icons.bolt_rounded),
            label: 'Focus',
          ),
          NavigationDestination(
            icon: Icon(Icons.insights_outlined),
            selectedIcon: Icon(Icons.insights_rounded),
            label: 'Analytics',
          ),
          NavigationDestination(
            icon: Icon(Icons.shield_outlined),
            selectedIcon: Icon(Icons.shield_rounded),
            label: 'Blockers',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}
