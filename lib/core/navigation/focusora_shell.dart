import 'package:flutter/material.dart';

import '../../features/analytics/presentation/analytics_screen.dart';
import '../../features/blocking/presentation/app_blocker_screen.dart';
import '../../features/focus/presentation/focus_dashboard_screen.dart';
import '../../features/focus/presentation/pomodoro_screen.dart';
import '../../features/focus/presentation/session_history_screen.dart';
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
  int _focusLaunchVersion = 0;
  int _focusLaunchDuration = 25;
  bool _focusLaunchStopwatch = false;
  bool _focusLaunchImmediately = false;
  bool _focusLaunchCustom = false;

  void _selectTab(int index) {
    if (mounted) setState(() => _selectedIndex = index);
  }

  void _launchFocus({
    int durationMinutes = 25,
    bool stopwatch = false,
    bool startImmediately = false,
    bool openCustomTimer = false,
  }) {
    setState(() {
      _selectedIndex = 1;
      _focusLaunchVersion++;
      _focusLaunchDuration = durationMinutes;
      _focusLaunchStopwatch = stopwatch;
      _focusLaunchImmediately = startImmediately;
      _focusLaunchCustom = openCustomTimer;
    });
  }

  void _openHistory() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const SessionHistoryScreen(),
      ),
    );
  }

  void _openPomodoro() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PomodoroScreen(
          onOpenAnalytics: () => _selectTab(2),
          onUseFocusTimer: () {
            Navigator.of(context).pop();
            _launchFocus(durationMinutes: 25);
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
        onOpenPomodoro: _openPomodoro,
        onOpenDeepFocus: () => _launchFocus(
          durationMinutes: 50,
          startImmediately: true,
        ),
        onOpenStopwatch: () => _launchFocus(
          stopwatch: true,
          startImmediately: true,
        ),
        onOpenCustomTimer: () => _launchFocus(openCustomTimer: true),
        onOpenAnalytics: () => _selectTab(2),
        onOpenBlockers: () => _selectTab(3),
      ),
      FocusDashboardScreen(
        key: ValueKey<int>(_focusLaunchVersion),
        initialDurationMinutes: _focusLaunchDuration,
        initialStopwatch: _focusLaunchStopwatch,
        startImmediately: _focusLaunchImmediately,
        openCustomTimerOnStart: _focusLaunchCustom,
        onOpenAnalytics: () => _selectTab(2),
        onBackHome: () => _selectTab(0),
      ),
      AnalyticsScreen(onOpenHistory: _openHistory),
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
