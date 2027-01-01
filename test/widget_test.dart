import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focusora/app/focusora_app.dart';
import 'package:focusora/features/focus/application/focus_session_controller.dart';
import 'package:focusora/features/focus/application/focus_journey_controller.dart';
import 'package:focusora/features/focus/domain/focus_session_models.dart';
import 'package:focusora/features/focus/domain/focus_session_repository.dart';
import 'package:focusora/features/focus/application/focus_session_notification_service.dart';
import 'package:focusora/features/tasks/domain/focus_task.dart';
import 'package:focusora/features/tasks/domain/focus_task_repository.dart';
import 'package:focusora/features/focus/presentation/focus_clock_components.dart' show CosmicFocusBackdrop, FocusSessionWallpaper;
import 'package:shared_preferences/shared_preferences.dart';

class _PermissionDeniedNotificationService
    extends NoopFocusSessionNotificationService {
  @override
  Future<bool> areNotificationsEnabled() async => false;
}

String _monthAbbreviation(int month) => const <String>[
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
][month - 1];


Future<void> _pumpLiveSession(WidgetTester tester) async {
  // The live route dot pulses continuously, so pump fixed frames rather than
  // using pumpAndSettle while the session page is mounted.
  for (var frame = 0; frame < 6; frame++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _chooseSetupDropdown(
  WidgetTester tester,
  String key,
  String itemText,
) async {
  await tester.tap(find.byKey(ValueKey<String>(key)));
  await tester.pumpAndSettle();
  await tester.tap(find.text(itemText).last);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets('Cosmic Focus backdrop paints without a layout exception',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(411, 891);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: CosmicFocusBackdrop(),
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(CosmicFocusBackdrop), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Portrait Focus uses the approved background and live arc', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(411, 891);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const ProviderScope(
        child: FocusOraApp(initialLocation: '/focus'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(FocusSessionWallpaper), findsOneWidget);
    expect(find.byType(CosmicFocusBackdrop), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('active-focus-mode-selector')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey<String>('active-focus-duration-selector')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey<String>('active-focus-breathe')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('active-focus-pause-resume')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('active-focus-end-session')),
      findsOneWidget,
    );
    expect(find.text('READY TO FOCUS'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('active-focus-mode-pill')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('active-focus-duration-pill')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('active-focus-skip-break')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('active-focus-soundscape')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('active-focus-more-options')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('focusora-reference-digital-timer')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('active-focus-countdown')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Legacy Focus Setup route opens the shared Focus screen', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: FocusOraApp(initialLocation: '/focus-setup')),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('active-focus-countdown')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('active-focus-mode-pill')), findsOneWidget);
    expect(find.text('READY TO FOCUS'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Focus mode and duration pills open real pickers', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(411, 891);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const ProviderScope(
        child: FocusOraApp(initialLocation: '/focus'),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const ValueKey<String>('active-focus-mode-pill')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Choose focus mode'), findsOneWidget);
    await tester.tap(
      find.byKey(const ValueKey<String>('focus-mode-option-deepFocus')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Deep Focus rounds'), findsOneWidget);
    await _chooseSetupDropdown(tester, 'deep-focus-round-count', '2');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Deep Focus'), findsOneWidget);
    expect(find.text('50 min'), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey<String>('active-focus-duration-pill')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Choose duration'), findsNothing);
    expect(find.text('Deep Focus'), findsOneWidget);
    expect(find.text('50 min'), findsOneWidget);
    expect(
      tester.widget<Semantics>(
        find.byKey(const ValueKey<String>('active-focus-countdown')),
      ).properties.value,
      '50:00',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Break mode shows reference controls and break guidance',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: FocusOraApp(initialLocation: '/focus?mode=shortBreak'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();

    expect(find.text('Short Break'), findsOneWidget);
    expect(find.text('Rest your eyes · Hydrate · Stretch'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('active-break-start')), findsOneWidget);
    expect(find.text('Pomodoro · 25 min'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Focus screen exposes four session alert settings', (tester) async {
    final service = NoopFocusSessionNotificationService();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          focusSessionNotificationServiceProvider.overrideWithValue(service),
        ],
        child: const FocusOraApp(initialLocation: '/focus'),
      ),
    );
    await tester.pumpAndSettle();

    final moreOptions = find.byKey(
      const ValueKey<String>('active-focus-more-options'),
    );
    await tester.ensureVisible(moreOptions);
    await tester.pumpAndSettle();
    await tester.tap(moreOptions);
    await tester.pumpAndSettle();
    final sessionAlerts = find.byKey(
      const ValueKey<String>('active-focus-session-alert-settings'),
    );
    await tester.ensureVisible(sessionAlerts);
    await tester.tap(sessionAlerts);
    await tester.pumpAndSettle();

    expect(find.text('Session alerts'), findsOneWidget);
    expect(find.text('Sound + vibration'), findsOneWidget);
    expect(find.text('Sound only'), findsOneWidget);
    expect(find.text('Vibration only'), findsOneWidget);
    expect(find.text('Silent'), findsOneWidget);
    expect(find.text('More sound options'), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey<String>('session-alert-style-silent')),
    );
    await tester.pumpAndSettle();
    expect(service.endAlertStyle, FocusSessionEndAlertStyle.silent);
    expect(tester.takeException(), isNull);
  });

  testWidgets('permission denial shows the existing hint instead of selector',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          focusSessionNotificationServiceProvider.overrideWithValue(
            _PermissionDeniedNotificationService(),
          ),
        ],
        child: const FocusOraApp(initialLocation: '/focus'),
      ),
    );
    await tester.pumpAndSettle();

    final moreOptions = find.byKey(
      const ValueKey<String>('active-focus-more-options'),
    );
    await tester.ensureVisible(moreOptions);
    await tester.pumpAndSettle();
    await tester.tap(moreOptions);
    await tester.pumpAndSettle();
    final sessionAlerts = find.byKey(
      const ValueKey<String>('active-focus-session-alert-settings'),
    );
    await tester.ensureVisible(sessionAlerts);
    await tester.tap(sessionAlerts);
    await tester.pumpAndSettle();

    expect(find.text('Session alerts'), findsNothing);
    expect(
      find.text(
        'Notification permission is denied. Enable FocusOra notifications in Android Settings.',
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('early End Session saves partial history and returns to setup',
      (WidgetTester tester) async {
    var now = DateTime.utc(2026, 12, 3, 12);
    final repository = InMemoryFocusSessionRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          focusClockProvider.overrideWith((ref) => () => now),
          focusJourneyClockProvider.overrideWithValue(() => now),
          focusSessionRepositoryProvider.overrideWithValue(repository),
          focusSessionNotificationServiceProvider.overrideWithValue(
            NoopFocusSessionNotificationService(),
          ),
        ],
        child: const FocusOraApp(initialLocation: '/pomodoro'),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const ValueKey<String>('active-focus-pause-resume')),
    );
    await _pumpLiveSession(tester);
    expect(find.byKey(const ValueKey<String>('focus-session-phase-label')), findsOneWidget);
    expect(find.text('FOCUS'), findsWidgets);
    expect(find.byKey(const ValueKey<String>('focus-session-pause')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('focus-session-end')), findsOneWidget);

    now = now.add(const Duration(seconds: 8));
    await _pumpLiveSession(tester);
    await tester.tap(find.byKey(const ValueKey<String>('focus-session-note-button')));
    await _pumpLiveSession(tester);
    final noteInput = find.byKey(const ValueKey<String>('focus-session-note-input'));
    expect(noteInput, findsOneWidget);
    await tester.enterText(noteInput, 'Reviewed the key formula.');
    await tester.tap(find.text('Save note'));
    await _pumpLiveSession(tester);

    await tester.tap(find.byKey(const ValueKey<String>('focus-session-note-button')));
    await _pumpLiveSession(tester);
    expect(
      tester.widget<TextField>(noteInput).controller!.text,
      'Reviewed the key formula.',
    );
    await tester.tap(find.text('Cancel'));
    await _pumpLiveSession(tester);

    await tester.tap(find.byKey(const ValueKey<String>('focus-session-end')));
    await _pumpLiveSession(tester);
    expect(find.text('End this session?'), findsOneWidget);
    await tester.tap(find.text('Keep focusing'));
    await _pumpLiveSession(tester);
    expect(find.byKey(const ValueKey<String>('focus-session-pause')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('focus-session-end')));
    await _pumpLiveSession(tester);
    await tester.tap(find.text('End session'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey<String>('focus-session-screen')), findsNothing);
    expect(find.text('READY TO FOCUS'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('active-focus-countdown')), findsOneWidget);
    expect(find.text('25:00'), findsOneWidget);
    expect(find.text('SUMMIT'), findsNothing);
    expect(find.text('00:00'), findsNothing);

    final history = await repository.getRecentSessions(limit: 10);
    expect(history, hasLength(1));
    expect(history.single.durationSeconds, greaterThan(0));
    expect(history.single.durationSeconds, lessThan(history.single.targetDurationSeconds));
    expect(tester.takeException(), isNull);
  });

  testWidgets('welcome screen saves first-run completion and opens Home',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await tester.pumpWidget(
      const ProviderScope(
        child: FocusOraApp(initialLocation: '/onboarding'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Focus deeply.'), findsNothing);
    expect(find.text('Achieve consistently.'), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('onboarding-brand-lockup')),
      findsOneWidget,
    );
    expect(find.text('FocusOra'), findsOneWidget);
    expect(find.text('Focus. Achieve. Grow.'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('focusora-brand-divider')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey<String>('focusora-brand-mark')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('focusora-onboarding-art')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey<String>('onboarding-get-started')));
    await tester.pumpAndSettle();

    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getBool('focusora_onboarding_complete_v1'), isTrue);
    expect(find.text('Ready to focus?'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Home opens the shared Focus screen', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: FocusOraApp()));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey<String>('dashboard-home-timer')),
      findsOneWidget,
    );
    expect(find.text('25:00'), findsOneWidget);

    final homeBackgroundFinder = find.byWidgetPredicate(
      (widget) =>
          widget is Image &&
          widget.image is AssetImage &&
          (widget.image as AssetImage).assetName == 'assets/images/bg_home.webp',
    );
    expect(homeBackgroundFinder, findsOneWidget);
    final homeBackground = tester.widget<Image>(homeBackgroundFinder);
    expect(homeBackground.fit, BoxFit.cover);
    expect(homeBackground.alignment, Alignment.topCenter);
    expect(homeBackground.filterQuality, FilterQuality.high);
    expect(
      find.ancestor(
        of: homeBackgroundFinder,
        matching: find.byType(Positioned),
      ),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('daily-focus-goal-progress')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('home-progress-bar')),
      findsOneWidget,
    );

    await tester.tap(
      find.byKey(const ValueKey<String>('dashboard-primary-focus-action')),
    );
    await tester.pumpAndSettle();

    expect(find.text('READY TO FOCUS'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('active-focus-countdown')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('active-focus-pause-resume')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('active-focus-mode-pill')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('active-focus-pause-resume')));
    await _pumpLiveSession(tester);
    expect(find.byKey(const ValueKey<String>('focus-session-phase-label')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('focus-session-pause')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('focus-session-mountain-background')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Home Deep Focus Quick Start opens the shared Focus screen', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: FocusOraApp()));
    await tester.pumpAndSettle();
    final deepFocus = find.byKey(const ValueKey<String>('quick-start-deep-focus'));
    await tester.ensureVisible(deepFocus);
    await tester.tap(deepFocus);
    await tester.pumpAndSettle();
    expect(find.text('READY TO FOCUS'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('active-focus-countdown')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('active-focus-mode-pill')), findsOneWidget);
    expect(find.byType(FocusSessionWallpaper), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey<String>('active-focus-mode-pill')),
        matching: find.text('Deep Focus'),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Home remains free of layout overflows on a narrow phone',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const ProviderScope(child: FocusOraApp()));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey<String>('focusora-home-dashboard')), findsOneWidget);
    expect(find.text('Ready to focus?'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Your Productivity'),
      180,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Your Productivity'), findsOneWidget);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 320));
    await tester.pump();
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -320));
    await tester.pump();

    expect(tester.takeException(), isNull);
  });

  testWidgets('Pomodoro uses Focus Horizon without a false Home tab selection',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const ProviderScope(
        child: FocusOraApp(initialLocation: '/pomodoro'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(CosmicFocusBackdrop), findsOneWidget);
    expect(
      tester.widget<Semantics>(
        find.byKey(const ValueKey<String>('active-focus-countdown')),
      ).properties.value,
      '25:00',
    );
    expect(find.byKey(const ValueKey<String>('active-focus-mode-pill')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('focusora-bottom-navigation')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Analytics and history fit a narrow phone width',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey<String>('analytics-root'),
        child: const FocusOraApp(initialLocation: '/analytics'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Analytics').first, findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey<String>('history-root'),
        child: const FocusOraApp(initialLocation: '/history'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Focus History'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('history-month-calendar')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('History date picker filters sessions and can be cleared', (tester) async {
    final repository = InMemoryFocusSessionRepository();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day, 12);
    final yesterday = today.subtract(const Duration(days: 1));

    await repository.completeSession(
      FocusSessionRecord(
        mode: FocusMode.pomodoro,
        startedAtUtc: today.subtract(const Duration(minutes: 25)),
        completedAtUtc: today,
        durationSeconds: 25 * 60,
        targetDurationSeconds: 25 * 60,
        taskTitle: 'Today Mathematics',
      ),
    );
    await repository.completeSession(
      FocusSessionRecord(
        mode: FocusMode.deepFocus,
        startedAtUtc: yesterday.subtract(const Duration(minutes: 45)),
        completedAtUtc: yesterday,
        durationSeconds: 45 * 60,
        targetDurationSeconds: 50 * 60,
        taskTitle: 'Yesterday Physics',
      ),
    );

    expect(await repository.getRecentSessions(), hasLength(2));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          focusSessionRepositoryProvider.overrideWithValue(repository),
        ],
        child: const FocusOraApp(initialLocation: '/history'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();

    expect(find.text('Today Mathematics'), findsOneWidget);
    expect(find.text('Yesterday Physics'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('history-date-picker')));
    await tester.pumpAndSettle();
    if (yesterday.month != today.month || yesterday.year != today.year) {
      await tester.tap(find.byTooltip('Previous month'));
      await tester.pumpAndSettle();
    }
    await tester.tap(
      find.descendant(
        of: find.byType(CalendarDatePicker),
        matching: find.text('${yesterday.day}'),
      ).first,
    );
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    expect(find.text('Sessions on ${yesterday.day} ${_monthAbbreviation(yesterday.month)} ${yesterday.year}'), findsOneWidget);
    expect(find.text('Yesterday Physics'), findsOneWidget);
    expect(find.text('Today Mathematics'), findsNothing);
    expect(find.byKey(const ValueKey<String>('history-clear-date')), findsOneWidget);

    await tester.ensureVisible(
      find.byKey(const ValueKey<String>('history-clear-date')),
    );
    await tester.tap(find.byKey(const ValueKey<String>('history-clear-date')));
    await tester.pumpAndSettle();
    expect(find.text('Today Mathematics'), findsOneWidget);
    expect(find.text('Yesterday Physics'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Settings matches the reference sections and controls',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await tester.pumpWidget(
      const ProviderScope(
        child: FocusOraApp(initialLocation: '/settings'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Go Premium'), findsOneWidget);
    expect(find.text('SESSION LENGTH'), findsOneWidget);
    expect(find.text('Pomodoro'), findsOneWidget);
    expect(find.text('Short Break'), findsOneWidget);
    expect(find.text('Long Break'), findsOneWidget);
    expect(find.text('NOTIFICATION SOUND'), findsOneWidget);
    expect(find.text('Chime'), findsOneWidget);
    expect(find.text('Rain'), findsOneWidget);
    expect(find.text('Lo-Fi Beats'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('NOTIFICATION TOGGLES'),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('NOTIFICATION TOGGLES'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('settings-pomodoro-duration-slider')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('settings-short-break-duration-slider')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('settings-long-break-duration-slider')),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(
      find.text('THEMES'),
      140,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('THEMES'), findsOneWidget);
    expect(find.text('Dark'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Session length preferences are saved and used by Pomodoro',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await tester.pumpWidget(
      const ProviderScope(
        child: FocusOraApp(initialLocation: '/settings'),
      ),
    );
    await tester.pumpAndSettle();

    await tester.drag(
      find.byKey(const ValueKey<String>('settings-pomodoro-duration-slider')),
      const Offset(95, 0),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey<String>('dashboard-primary-focus-action')),
    );
    await tester.pumpAndSettle();

    expect(
      tester.widget<Text>(
        find.byKey(const ValueKey<String>('focusora-reference-digital-timer')),
      ).data,
      isNot('25:00'),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('initial release does not expose deferred app blocking',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: FocusOraApp()));
    await tester.pumpAndSettle();

    expect(find.text('Set up app blocklist'), findsNothing);
    expect(find.text('Blocks'), findsNothing);
    expect(find.text('YouTube'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Home matches its reference structure and opens the shared Focus screen',
      (WidgetTester tester) async {
    final taskRepository = InMemoryFocusTaskRepository();
    final taskId = await taskRepository.createTask(
      FocusTask(
        title: 'Revise Current Electricity',
        category: 'Study',
        estimatedMinutes: 45,
        dayKey: FocusTask.dayKeyFor(DateTime.now()),
        isCompleted: false,
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          focusTaskRepositoryProvider.overrideWithValue(taskRepository),
        ],
        child: const FocusOraApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('FocusOra'), findsOneWidget);
    expect(find.text('Focus. Achieve. Grow.'), findsOneWidget);
    expect(find.text('Ready to focus?'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('dashboard-home-timer')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('daily-focus-goal-progress')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('home-reference-progress')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('home-tasks-preview')), findsOneWidget);
    expect(find.text('Your Productivity'), findsOneWidget);
    expect(find.text('XP'), findsOneWidget);
    expect(find.text('Day Streak'), findsOneWidget);
    expect(find.text('Focus Time'), findsOneWidget);
    expect(find.text('Quick Start'), findsOneWidget);
    expect(find.text('Revise Current Electricity'), findsOneWidget);

    final homeTaskCheckbox = find.byKey(
      ValueKey<String>('home-task-checkbox-$taskId'),
    );
    await tester.ensureVisible(homeTaskCheckbox);
    await tester.tap(homeTaskCheckbox);
    await tester.pumpAndSettle();
    final savedHomeTask = (await taskRepository.getTasksForDay(DateTime.now()))
        .singleWhere((task) => task.id == taskId);
    expect(savedHomeTask.isCompleted, isTrue);

    final addTaskShortcut = find.byKey(
      const ValueKey<String>('home-add-task'),
    );
    await tester.ensureVisible(addTaskShortcut);
    await tester.tap(addTaskShortcut);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey<String>('focus-task-title-field')),
      'Biology diagrams',
    );
    await tester.enterText(
      find.byKey(const ValueKey<String>('focus-task-minutes-field')),
      '35',
    );
    await tester.tap(find.text('Save task'));
    await tester.pumpAndSettle();
    final homeTasks = await taskRepository.getTasksForDay(DateTime.now());
    expect(homeTasks.any((task) => task.title == 'Biology diagrams'), isTrue);
    expect(find.text('Biology diagrams'), findsOneWidget);

    final homeTab = find.descendant(
      of: find.byKey(const ValueKey<String>('focusora-bottom-navigation')),
      matching: find.text('Home'),
    );
    await tester.tap(homeTab);
    await tester.pumpAndSettle();
    expect(find.text('Ready to focus?'), findsOneWidget);

    final primaryFocusAction = find.byKey(
      const ValueKey<String>('dashboard-primary-focus-action'),
    );
    await tester.ensureVisible(primaryFocusAction);
    await tester.tap(primaryFocusAction);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('active-focus-mode-pill')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('active-focus-mode-pill')));
    await tester.pumpAndSettle();
    expect(find.text('Choose focus mode'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('focus-mode-option-pomodoro')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('focus-mode-option-deepFocus')), findsOneWidget);
    expect(find.text('Stopwatch'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('focus-mode-option-pomodoro')));
    await tester.pumpAndSettle();
    final options = find.byKey(const ValueKey<String>('active-focus-more-options'));
    await tester.ensureVisible(options);
    await tester.tap(options);
    await tester.pumpAndSettle();
    expect(find.text('Repeat All'), findsOneWidget);
    expect(find.text('Sound Chimes'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Task tiles show only fully completed linked Pomodoros',
    (tester) async {
      SharedPreferences.setMockInitialValues(
        <String, Object>{'focusora_pomodoro_minutes_v1': 50},
      );
      final repository = InMemoryFocusSessionRepository();
      final now = DateTime.now();
      final nowUtc = now.toUtc();
      final taskId = await repository.createTask(
        FocusTask(
          title: 'Revise Thermodynamics',
          category: 'Study',
          estimatedMinutes: 50,
          dayKey: FocusTask.dayKeyFor(now),
          isCompleted: false,
          createdAtUtc: nowUtc,
          updatedAtUtc: nowUtc,
        ),
      );

      await repository.completeSession(
        FocusSessionRecord(
          mode: FocusMode.pomodoro,
          startedAtUtc: nowUtc.subtract(const Duration(minutes: 25)),
          completedAtUtc: nowUtc,
          durationSeconds: 25 * 60,
          targetDurationSeconds: 25 * 60,
          taskId: taskId,
        ),
      );
      await repository.completeSession(
        FocusSessionRecord(
          mode: FocusMode.pomodoro,
          startedAtUtc: nowUtc.subtract(const Duration(minutes: 10)),
          completedAtUtc: nowUtc,
          durationSeconds: 10 * 60,
          targetDurationSeconds: 25 * 60,
          taskId: taskId,
        ),
      );
      await repository.completeSession(
        FocusSessionRecord(
          mode: FocusMode.shortBreak,
          startedAtUtc: nowUtc.subtract(const Duration(minutes: 5)),
          completedAtUtc: nowUtc,
          durationSeconds: 5 * 60,
          targetDurationSeconds: 5 * 60,
          taskId: taskId,
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            focusTaskRepositoryProvider.overrideWithValue(repository),
            focusSessionRepositoryProvider.overrideWithValue(repository),
          ],
          child: const FocusOraApp(initialLocation: '/tasks'),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(ValueKey<String>('focus-task-pomodoro-count-$taskId')),
        findsOneWidget,
      );
      expect(find.text('1/1 Pomodoro · 50m'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Tasks screen searches, completes and creates tasks', (tester) async {
    final repository = InMemoryFocusTaskRepository();
    final dayKey = FocusTask.dayKeyFor(DateTime.now());
    final physicsId = await repository.createTask(FocusTask(
      title: 'Physics revision',
      category: 'Study',
      estimatedMinutes: 30,
      dayKey: dayKey,
      isCompleted: false,
    ));
    await repository.createTask(FocusTask(
      title: 'Read chemistry notes',
      category: 'Reading',
      estimatedMinutes: 20,
      dayKey: dayKey,
      isCompleted: true,
    ));

    await tester.pumpWidget(ProviderScope(
      overrides: [focusTaskRepositoryProvider.overrideWithValue(repository)],
      child: const FocusOraApp(initialLocation: '/tasks'),
    ));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey<String>('focusora-tasks-page')), findsOneWidget);
    expect(find.text('Tasks'), findsWidgets);
    expect(find.text('Completed Tasks'), findsOneWidget);
    expect(find.text('All'), findsOneWidget);
    expect(find.text('Work'), findsOneWidget);
    expect(find.text('Study'), findsOneWidget);
    expect(find.text('Personal'), findsOneWidget);
    expect(find.text('Physics revision'), findsOneWidget);
    expect(find.text('Read chemistry notes'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey<String>('tasks-search-field')), 'physics');
    await tester.pumpAndSettle();
    expect(find.text('Physics revision'), findsOneWidget);
    expect(find.text('Read chemistry notes'), findsNothing);

    await tester.tap(find.byKey(ValueKey<String>('focus-task-checkbox-$physicsId')));
    await tester.pumpAndSettle();
    final updatedTasks = await repository.getTasksForDay(DateTime.now());
    expect(updatedTasks.singleWhere((task) => task.id == physicsId).isCompleted, isTrue);

    expect(find.text('Completed Tasks'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey<String>('tasks-completed-section')),
        matching: find.text('Physics revision'),
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey<String>('tasks-add-task')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey<String>('focus-task-title-field')), 'Biology diagrams');
    await tester.enterText(find.byKey(const ValueKey<String>('focus-task-minutes-field')), '35');
    await tester.tap(find.text('Save task'));
    await tester.pumpAndSettle();

    final afterCreate = await repository.getTasksForDay(DateTime.now());
    expect(afterCreate.any((task) => task.title == 'Biology diagrams'), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('bottom navigation opens analytics and session history',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: FocusOraApp()));
    await tester.pumpAndSettle();

    final analyticsTab = find.descendant(
      of: find.byKey(const ValueKey<String>('focusora-bottom-navigation')),
      matching: find.text('Analytics'),
    );
    await tester.tap(analyticsTab);
    await tester.pumpAndSettle();

    expect(find.text('FocusOra'), findsOneWidget);
    expect(find.text('Your progress, at a glance.'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('analytics-focus-time-card')),
      findsOneWidget,
    );
    final periodSelector = find.byKey(
      const ValueKey<String>('analytics-period-selector'),
    );
    for (final label in const <String>['Day', 'Week', 'Month', 'Year']) {
      expect(
        find.descendant(of: periodSelector, matching: find.text(label)),
        findsOneWidget,
      );
    }
    expect(
      find.byKey(const ValueKey<String>('analytics-period-1')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('analytics-period-7')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('analytics-stat-sessions')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('analytics-stat-xp')),
      findsOneWidget,
    );

    final analyticsScroll = find.descendant(
      of: find.byKey(const ValueKey<String>('focusora-analytics-scroll')),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(
      find.text('Focus by Category'),
      260,
      scrollable: analyticsScroll,
    );
    expect(find.text('Focus by Category'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Lifetime XP'),
      260,
      scrollable: analyticsScroll,
    );
    expect(find.text('Lifetime XP'), findsOneWidget);
    expect(find.text('Current Streak'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Achievements'),
      260,
      scrollable: analyticsScroll,
    );
    expect(find.text('Achievements'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Focus by Mode'),
      260,
      scrollable: analyticsScroll,
    );
    expect(find.text('Focus by Mode'), findsOneWidget);

    final thirtyDayFilter = find.byKey(
      const ValueKey<String>('analytics-period-30'),
    );
    await tester.drag(analyticsScroll, const Offset(0, 1600));
    await tester.pumpAndSettle();
    await tester.ensureVisible(thirtyDayFilter);
    await tester.tap(thirtyDayFilter);
    await tester.pumpAndSettle();
    expect(thirtyDayFilter, findsOneWidget);
    expect(find.text('Focus Trend'), findsOneWidget);

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Settings'), findsWidgets);
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey<String>('focusora-bottom-navigation')),
        matching: find.text('History'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Focus History'), findsOneWidget);

    final navigation = tester.widget<NavigationBar>(
      find.byKey(const ValueKey<String>('focusora-bottom-navigation')),
    );
    expect(navigation.selectedIndex, 3);
    final historyTab = find.descendant(
      of: find.byKey(const ValueKey<String>('focusora-bottom-navigation')),
      matching: find.text('History'),
    );
    expect(historyTab, findsOneWidget);

    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(find.text('Ready to focus?'), findsOneWidget);

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tasks'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('focusora-tasks-page')), findsOneWidget);
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('focusora-home-dashboard')), findsOneWidget);
  });

  testWidgets(
    'Shared Focus options preserve Sound Chimes behaviour',
    (tester) async {
      final service = NoopFocusSessionNotificationService();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            focusSessionNotificationServiceProvider.overrideWithValue(service),
          ],
          child: const FocusOraApp(initialLocation: '/focus-setup'),
        ),
      );
      await tester.pumpAndSettle();
      final moreOptions = find.byKey(const ValueKey<String>('active-focus-more-options'));
      await tester.ensureVisible(moreOptions);
      await tester.tap(moreOptions);
      await tester.pumpAndSettle();
      expect(service.endAlertStyle, FocusSessionEndAlertStyle.defaultStyle);
      final soundShortcut = find.byKey(
        const ValueKey<String>('active-focus-sound-chimes'),
      );
      await tester.tap(soundShortcut);
      await tester.pumpAndSettle();
      expect(service.endAlertStyle, FocusSessionEndAlertStyle.vibrationOnly);
      await tester.tap(soundShortcut);
      await tester.pumpAndSettle();
      expect(service.endAlertStyle, FocusSessionEndAlertStyle.defaultStyle);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Shared Focus options preserve Repeat All behaviour',
    (tester) async {
      await tester.pumpWidget(
        const ProviderScope(child: FocusOraApp(initialLocation: '/focus-setup')),
      );
      await tester.pumpAndSettle();
      final moreOptions = find.byKey(const ValueKey<String>('active-focus-more-options'));
      await tester.ensureVisible(moreOptions);
      await tester.tap(moreOptions);
      await tester.pumpAndSettle();
      final preferences = await SharedPreferences.getInstance();
      final repeatShortcut = find.byKey(
        const ValueKey<String>('active-focus-repeat-all'),
      );
      await tester.tap(repeatShortcut);
      await tester.pumpAndSettle();
      expect(preferences.getBool('focusora_repeat_all_enabled_v1'), isTrue);
      await preferences.setInt('focusora_repeat_all_pomodoro_count_v1', 3);
      await tester.tap(repeatShortcut);
      await tester.pumpAndSettle();
      expect(preferences.getBool('focusora_repeat_all_enabled_v1'), isFalse);
      expect(preferences.getInt('focusora_repeat_all_pomodoro_count_v1'), 0);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Custom setup configures focus, break and round durations', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: FocusOraApp(initialLocation: '/focus')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('active-focus-mode-pill')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('focus-mode-option-custom')));
    await tester.pumpAndSettle();

    expect(find.text('Custom Focus'), findsWidgets);
    expect(find.byKey(const ValueKey<String>('custom-focus-minutes')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('custom-break-minutes')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('custom-round-count')), findsOneWidget);
    await _chooseSetupDropdown(tester, 'custom-focus-minutes', '45 min');
    await _chooseSetupDropdown(tester, 'custom-break-minutes', '10 min');
    await _chooseSetupDropdown(tester, 'custom-round-count', '3');
    await tester.tap(find.text('Save setup'));
    await tester.pumpAndSettle();

    expect(
      tester.widget<Text>(find.byKey(const ValueKey<String>('focusora-reference-digital-timer'))).data,
      '45:00',
    );
    await tester.tap(find.byKey(const ValueKey<String>('active-focus-duration-pill')));
    await tester.pumpAndSettle();
    expect(find.text('Custom Focus'), findsWidgets);
    await _chooseSetupDropdown(tester, 'custom-focus-minutes', '60 min');
    await tester.tap(find.text('Save setup'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const ValueKey<String>('focusora-reference-digital-timer'))).data,
      '60:00',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('cancelling Custom setup leaves the saved focus duration unchanged', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: FocusOraApp(initialLocation: '/focus')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('active-focus-mode-pill')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('focus-mode-option-custom')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save setup'));
    await tester.pumpAndSettle();

    expect(
      tester.widget<Text>(find.byKey(const ValueKey<String>('focusora-reference-digital-timer'))).data,
      '45:00',
    );
    await tester.tap(find.byKey(const ValueKey<String>('active-focus-duration-pill')));
    await tester.pumpAndSettle();
    await _chooseSetupDropdown(tester, 'custom-focus-minutes', '60 min');
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const ValueKey<String>('focusora-reference-digital-timer'))).data,
      '45:00',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Focus screen stopwatch mode uses count-up start action', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: FocusOraApp(initialLocation: '/focus')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('active-focus-mode-pill')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('focus-mode-option-stopwatch')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const ValueKey<String>('focusora-reference-digital-timer'))).data,
      '00:00',
    );
    expect(find.text('Stopwatch'), findsAtLeastNWidgets(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Focus pickers remain scrollable on compact landscape at 2x text', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(568, 320);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    tester.view.viewPadding = const FakeViewPadding(top: 12, bottom: 12);
    addTearDown(() {
      tester.platformDispatcher.clearTextScaleFactorTestValue();
      tester.view.reset();
    });

    await tester.pumpWidget(
      const ProviderScope(child: FocusOraApp(initialLocation: '/focus')),
    );
    await tester.pumpAndSettle();

    final modePill = find.byKey(const ValueKey<String>('active-focus-mode-pill'));
    expect(modePill, findsOneWidget);
    await tester.tap(modePill);
    await tester.pumpAndSettle();

    expect(find.text('Choose focus mode'), findsOneWidget);
    final customMode = find.byKey(const ValueKey<String>('focus-mode-option-custom'));
    await tester.ensureVisible(customMode);
    await tester.tap(customMode);
    await tester.pumpAndSettle();

    expect(find.text('Custom Focus'), findsWidgets);
    expect(find.byKey(const ValueKey<String>('custom-focus-minutes')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('custom-break-minutes')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('custom-round-count')), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('Stopwatch starts on request and exposes explicit Pause/Resume',
      (WidgetTester tester) async {
    var now = DateTime.utc(2026, 12, 3);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          focusClockProvider.overrideWith((ref) => () => now),
          focusJourneyClockProvider.overrideWithValue(() => now),
        ],
        child: const FocusOraApp(initialLocation: '/focus?mode=stopwatch'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Take your time'), findsOneWidget);
    final startButton = find.byKey(
      const ValueKey<String>('active-focus-pause-resume'),
    );
    await tester.ensureVisible(startButton);
    await tester.tap(startButton);
    await _pumpLiveSession(tester);

    expect(find.byKey(const ValueKey<String>('focus-session-phase-label')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('focus-session-start-break')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('focus-session-pause')), findsOneWidget);
    now = now.add(const Duration(seconds: 2));
    await _pumpLiveSession(tester);

    await tester.tap(find.byKey(const ValueKey<String>('focus-session-pause')));
    await _pumpLiveSession(tester);
    expect(find.byKey(const ValueKey<String>('focus-session-resume')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('focus-session-pause')), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
