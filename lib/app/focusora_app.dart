import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/config/app_features.dart';
import '../core/theme/focusora_theme.dart';
import '../features/analytics/presentation/focus_analytics_page.dart';
import '../features/blockers/presentation/app_blocker_access_page.dart';
import '../features/blockers/presentation/app_blocklist_page.dart';
import '../features/dashboard/presentation/dashboard_page.dart';
import '../features/focus/application/focus_session_controller.dart';
import '../features/focus/presentation/focus_history_page.dart';
import '../features/focus/presentation/focus_session_page.dart';

FocusMode? _modeFromQuery(String? value) {
  for (final mode in FocusMode.values) {
    if (mode.name == value) return mode;
  }
  return null;
}

class FocusOraApp extends StatefulWidget {
  const FocusOraApp({super.key});

  @override
  State<FocusOraApp> createState() => _FocusOraAppState();
}

class _FocusOraAppState extends State<FocusOraApp> {
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    _router = GoRouter(
      initialLocation: '/home',
      routes: <RouteBase>[
        GoRoute(
          path: '/home',
          name: 'home',
          builder: (context, state) => const DashboardPage(),
        ),
        GoRoute(
          path: '/focus',
          name: 'focus',
          builder: (context, state) => FocusSessionPage(
            initialMode: _modeFromQuery(state.uri.queryParameters['mode']),
          ),
        ),
        GoRoute(
          path: '/history',
          name: 'history',
          builder: (context, state) => const FocusHistoryPage(),
        ),
        GoRoute(
          path: '/analytics',
          name: 'analytics',
          builder: (context, state) => const FocusAnalyticsPage(),
        ),
        if (appBlockingEnabled) ...<RouteBase>[
          GoRoute(
            path: '/blockers',
            name: 'blockers',
            builder: (context, state) => const AppBlocklistPage(),
          ),
          GoRoute(
            path: '/blockers/access',
            name: 'blocker-access',
            builder: (context, state) => const AppBlockerAccessPage(),
          ),
        ],
      ],
    );
  }

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'FocusOra',
      debugShowCheckedModeBanner: false,
      theme: FocusOraTheme.darkTheme,
      themeMode: ThemeMode.dark,
      routerConfig: _router,
    );
  }
}
