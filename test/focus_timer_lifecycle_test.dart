import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:focusora/core/theme/app_theme.dart';
import 'package:focusora/features/focus/data/local/focus_stats_store.dart';
import 'package:focusora/features/focus/presentation/focus_dashboard_screen.dart';
import 'package:focusora/features/focus/presentation/session_completed_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Future<void> mountDashboard(
    WidgetTester tester, {
    bool initialStopwatch = false,
  }) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: FocusDashboardScreen(
          initialDurationMinutes: 1,
          initialStopwatch: initialStopwatch,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> waitForRealStopwatchTime(
    WidgetTester tester,
    Duration duration,
  ) async {
    await tester.runAsync(() => Future<void>.delayed(duration));
    // The production Stopwatch uses real monotonic time. Pump the test clock
    // once after the delay so the periodic UI ticker can render that elapsed time.
    await tester.pump(const Duration(milliseconds: 250));
  }

  int displayedClockSeconds(WidgetTester tester) {
    final clockWidgets = tester.widgetList<Text>(
      find.byWidgetPredicate(
        (widget) =>
            widget is Text &&
            RegExp(r'^\d{2}:\d{2}$').hasMatch(widget.data ?? ''),
      ),
    );
    expect(clockWidgets, hasLength(1));

    final parts = clockWidgets.single.data!.split(':');
    return int.parse(parts[0]) * 60 + int.parse(parts[1]);
  }

  testWidgets(
    'Focus timer pause and resume preserve elapsed time; reset restores duration',
    (WidgetTester tester) async {
      await mountDashboard(tester);

      expect(displayedClockSeconds(tester), 60);
      await tester.tap(find.text('Start focusing'));
      await waitForRealStopwatchTime(tester, const Duration(seconds: 2));

      final elapsedBeforePause = displayedClockSeconds(tester);
      expect(elapsedBeforePause, lessThan(60));
      expect(elapsedBeforePause, greaterThan(0));

      await tester.tap(find.text('Pause session'));
      await tester.pump();
      final pausedValue = displayedClockSeconds(tester);

      await tester.runAsync(
        () => Future<void>.delayed(const Duration(seconds: 2)),
      );
      await tester.pump();
      expect(displayedClockSeconds(tester), pausedValue);

      await tester.tap(find.text('Start focusing'));
      await waitForRealStopwatchTime(tester, const Duration(seconds: 1));
      expect(displayedClockSeconds(tester), lessThan(pausedValue));

      await tester.tap(find.text('Reset'));
      await tester.pump();
      expect(displayedClockSeconds(tester), 60);
      expect(find.text('Start focusing'), findsOneWidget);
    },
  );

  testWidgets(
    'Stopwatch pause and resume preserve elapsed time; reset returns to zero',
    (WidgetTester tester) async {
      await mountDashboard(tester, initialStopwatch: true);

      expect(displayedClockSeconds(tester), 0);
      await tester.tap(find.text('Start stopwatch'));
      await waitForRealStopwatchTime(tester, const Duration(seconds: 2));

      await tester.tap(find.text('Pause session'));
      await tester.pump();
      final pausedValue = displayedClockSeconds(tester);
      expect(pausedValue, greaterThan(0));

      await tester.runAsync(
        () => Future<void>.delayed(const Duration(seconds: 2)),
      );
      await tester.pump();
      expect(displayedClockSeconds(tester), pausedValue);

      await tester.tap(find.text('Start stopwatch'));
      await waitForRealStopwatchTime(tester, const Duration(seconds: 1));
      expect(displayedClockSeconds(tester), greaterThan(pausedValue));

      await tester.tap(find.text('Reset'));
      await tester.pump();
      expect(displayedClockSeconds(tester), 0);
    },
  );

  testWidgets(
    'Changing modes while paused resets the previous mode clock',
    (WidgetTester tester) async {
      await mountDashboard(tester);

      await tester.tap(find.text('Start focusing'));
      await waitForRealStopwatchTime(tester, const Duration(seconds: 2));

      // The active mode cannot be changed while its clock is running.
      await tester.tap(find.text('Stopwatch').first);
      await tester.pump();
      expect(find.text('Pause session'), findsOneWidget);
      expect(displayedClockSeconds(tester), lessThan(60));

      await tester.tap(find.text('Pause session'));
      await tester.pump();
      await tester.tap(find.text('Stopwatch').first);
      await tester.pump();
      expect(find.text('Start stopwatch'), findsOneWidget);
      expect(displayedClockSeconds(tester), 0);

      await tester.tap(find.text('Timer'));
      await tester.pump();
      expect(find.text('Start focusing'), findsOneWidget);
      expect(displayedClockSeconds(tester), 60);
    },
  );

  testWidgets(
    'Cancelling the end-session prompt resumes the same timer interval',
    (WidgetTester tester) async {
      await mountDashboard(tester);
      await tester.tap(find.text('Start focusing'));
      await waitForRealStopwatchTime(tester, const Duration(seconds: 2));

      await tester.tap(find.text('End session'));
      await tester.pumpAndSettle();
      expect(find.text('End this session?'), findsOneWidget);

      await tester.tap(find.text('Keep focusing'));
      // The timer ticker is active again, so advance a bounded frame rather
      // than waiting for an idle state that a periodic timer cannot reach.
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('Pause session'), findsOneWidget);

      await waitForRealStopwatchTime(tester, const Duration(seconds: 1));
      final resumedValue = displayedClockSeconds(tester);
      expect(resumedValue, lessThan(60));

      await tester.tap(find.text('Pause session'));
      await tester.pump();
      final pausedValue = displayedClockSeconds(tester);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(seconds: 1)),
      );
      await tester.pump();
      expect(displayedClockSeconds(tester), pausedValue);
    },
  );

  testWidgets(
    'Timer auto-completion creates exactly one saved focus session',
    (WidgetTester tester) async {
      await mountDashboard(tester);
      await tester.tap(find.text('Start focusing'));

      // The timer is one minute; use real elapsed time because production
      // measures focus duration with Dart's monotonic Stopwatch.
      await waitForRealStopwatchTime(tester, const Duration(seconds: 61));
      await tester.pumpAndSettle();

      expect(find.byType(SessionCompletedScreen), findsOneWidget);
      final sessions = await FocusStatsStore.loadSessions(limit: 10);
      expect(sessions, hasLength(1));
      expect(sessions.single.mode, 'timer');
      expect(sessions.single.durationMinutes, 1);
      expect(sessions.single.elapsedSeconds, 60);

      final stats = await FocusStatsStore.load();
      expect(stats.completedSessions, 1);
      expect(stats.totalFocusMinutes, 1);
      expect(stats.xpPoints, 1);
    },
  );

  testWidgets(
    'Stopwatch manual save stores one completed session',
    (WidgetTester tester) async {
      await mountDashboard(tester, initialStopwatch: true);
      await tester.tap(find.text('Start stopwatch'));
      await waitForRealStopwatchTime(tester, const Duration(seconds: 61));

      final saveButton = find.text('Save this focus session');
      expect(saveButton, findsOneWidget);
      expect(displayedClockSeconds(tester), greaterThanOrEqualTo(60));
      final saveAction = find.ancestor(
        of: saveButton,
        matching: find.byType(TextButton),
      ).first;
      await tester.ensureVisible(saveAction);
      final button = tester.widget<TextButton>(saveAction);
      expect(button.onPressed, isNotNull);

      // Invoke the exact callback wired to the visible save control. This
      // isolates the save lifecycle from gesture hit-testing in the test host.
      button.onPressed!.call();
      await tester.pump();

      // The save method must stop the stopwatch before attempting persistence.
      // If this fails, it returned before entering the save path.
      expect(find.text('Start stopwatch'), findsOneWidget);
      expect(
        find.text('Session finished, but stats could not be saved.'),
        findsNothing,
      );

      // The callback persists asynchronously. Pump real event-loop time and
      // Flutter frames until the completion route is actually mounted.
      for (var attempt = 0;
          attempt < 50 &&
              find.byType(SessionCompletedScreen).evaluate().isEmpty;
          attempt++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump();
      }

      // A persistence failure is surfaced by this screen-level message.
      // Check it after the async operation has had time to complete.
      expect(
        find.text('Session finished, but stats could not be saved.'),
        findsNothing,
      );
      final sessions = await FocusStatsStore.loadSessions(limit: 10);
      expect(sessions, hasLength(1));
      await tester.pumpAndSettle();
      expect(find.byType(SessionCompletedScreen), findsOneWidget);
      expect(sessions.single.mode, 'stopwatch');
      expect(sessions.single.durationMinutes, 1);
      expect(sessions.single.elapsedSeconds, greaterThanOrEqualTo(60));

      final stats = await FocusStatsStore.load();
      expect(stats.completedSessions, 1);
      expect(stats.totalFocusMinutes, 1);
      expect(stats.xpPoints, 1);
    },
  );

  testWidgets(
    'Disposing a running stopwatch cancels its ticker safely',
    (WidgetTester tester) async {
      await mountDashboard(tester, initialStopwatch: true);
      await tester.tap(find.text('Start stopwatch'));
      await waitForRealStopwatchTime(tester, const Duration(seconds: 1));

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(seconds: 1)),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
    },
  );
}
