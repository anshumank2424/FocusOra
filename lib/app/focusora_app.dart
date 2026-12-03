import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/theme/focusora_theme.dart';
import '../features/dashboard/presentation/dashboard_page.dart';
import '../features/focus/application/focus_session_controller.dart';
import '../features/focus/presentation/focus_session_page.dart';

FocusMode? _modeFromQuery(String? value) {
  for (final mode in FocusMode.values) {
    if (mode.name == value) return mode;
  }
  return null;
}

final GoRouter _appRouter = GoRouter(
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
  ],
);

class FocusOraApp extends StatelessWidget {
  const FocusOraApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'FocusOra',
      debugShowCheckedModeBanner: false,
      theme: FocusOraTheme.darkTheme,
      themeMode: ThemeMode.dark,
      routerConfig: _appRouter,
    );
  }
}
