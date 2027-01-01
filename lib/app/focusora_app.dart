import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/theme/focusora_theme.dart';
import '../features/analytics/presentation/focus_analytics_page.dart';
import '../features/dashboard/presentation/dashboard_page.dart';
import '../features/tasks/presentation/focus_tasks_page.dart';
import '../features/settings/presentation/focusora_settings_page.dart';
import '../features/onboarding/presentation/onboarding_page.dart';
import '../features/focus/application/focus_session_controller.dart';
import '../features/focus/application/focus_journey_controller.dart';
import '../features/focus/application/focus_session_notification_service.dart';
import '../features/focus/presentation/focus_history_page.dart';
import '../features/focus/presentation/focus_session_page.dart';

FocusMode? _modeFromQuery(String? value) {
  for (final mode in FocusMode.values) {
    if (mode.name == value) return mode;
  }
  return null;
}

class FocusOraApp extends ConsumerStatefulWidget {
  const FocusOraApp({super.key, this.initialLocation = '/home'});

  final String initialLocation;

  @override
  ConsumerState<FocusOraApp> createState() => _FocusOraAppState();
}

class _FocusOraAppState extends ConsumerState<FocusOraApp> {
  late final GoRouter _router;
  late final FocusSessionNotificationService _notificationService;

  @override
  void initState() {
    super.initState();
    _notificationService = ref.read(focusSessionNotificationServiceProvider);
    _router = GoRouter(
      initialLocation: widget.initialLocation,
      routes: <RouteBase>[
        GoRoute(
          path: '/onboarding',
          name: 'onboarding',
          builder: (context, state) => const OnboardingPage(),
        ),
        GoRoute(
          path: '/home',
          name: 'home',
          builder: (context, state) => const DashboardPage(),
        ),
        GoRoute(
          path: '/tasks',
          name: 'tasks',
          builder: (context, state) => const FocusTasksPage(),
        ),
        GoRoute(
          path: '/pomodoro',
          name: 'pomodoro',
          builder: (context, state) => FocusSessionPage(
            initialMode: _modeFromQuery(state.uri.queryParameters['mode']) ??
                FocusMode.pomodoro,
          ),
        ),
        GoRoute(
          path: '/focus-setup',
          name: 'focus-setup',
          builder: (context, state) => const FocusSessionPage(),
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
        GoRoute(
          path: '/settings',
          name: 'settings',
          builder: (context, state) => const FocusOraSettingsPage(),
        ),
      ],
    );
    _notificationService.setNotificationTapHandler(_handleNotificationResponse);
  }

  void _handleNotificationResponse(String? actionId) {
    if (!mounted) return;
    _router.go('/focus');

    if (actionId == null) return;
    unawaited(() async {
      final controller = ref.read(focusSessionProvider.notifier);
      try {
        if (actionId == focusSessionNewSessionActionId ||
            actionId == focusSessionStartBreakActionId ||
            actionId == focusSessionStartFocusActionId) {
          final journey = ref.read(focusJourneyProvider);
          if (journey.sessionStartedAtUtc != null) {
            await ref.read(focusJourneyProvider.notifier).startNotificationPhase(
              breakRequested: actionId == focusSessionNewSessionActionId
                  ? null : actionId == focusSessionStartBreakActionId,
            );
            return;
          }
        }
        switch (actionId) {
          case focusSessionPauseActionId:
            await controller.pause();
            break;
          case focusSessionResumeActionId:
            await controller.start();
            break;
          case focusSessionStopActionId:
            await controller.endSession();
            break;
          case focusSessionStartBreakActionId:
            await controller.selectMode(FocusMode.shortBreak);
            await controller.start();
            break;
          case focusSessionNewSessionActionId:
            // start() restarts a completed countdown with its existing duration.
            await controller.start();
            break;
          case focusSessionStartFocusActionId:
            await controller.selectMode(FocusMode.pomodoro);
            await controller.start();
            break;
        }
      } catch (error, stackTrace) {
        debugPrint('FocusOra notification action failed: $error');
        debugPrintStack(stackTrace: stackTrace);
      }
    }());
  }

  @override
  void dispose() {
    _notificationService.setNotificationTapHandler(null);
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
