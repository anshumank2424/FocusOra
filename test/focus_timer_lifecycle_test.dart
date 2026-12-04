import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:focusora/core/theme/app_theme.dart';
import 'package:focusora/features/focus/data/local/focus_stats_store.dart';
import 'package:focusora/features/focus/presentation/focus_dashboard_screen.dart';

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
      await tester.pump(const Duration(seconds: 4));
      await tester.pump();

      final elapsedBeforePause = displayedClockSeconds(tester);
      expect(elapsedBeforePause, lessThan(60));
      expect(elapsedBeforePause, greaterThan(0));

      await tester.tap(find.text('Pause session'));
      await tester.pump();
      final pausedValue = displayedClockSeconds(tester);

      await tester.pump(const Duration(seconds: 5));
      expect(displayedClockSeconds(tester), pausedValue);

      await tester.tap(find.text('Start focusing'));
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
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
      await tester.pump(const Duration(seconds: 4));
      await tester.pump();

      await tester.tap(find.text('Pause session'));
      await tester.pump();
      final pausedValue = displayedClockSeconds(tester);
      expect(pausedValue, greaterThan(0));

      await tester.pump(const Duration(seconds: 5));
      expect(displayedClockSeconds(tester), pausedValue);

      await tester.tap(find.text('Start stopwatch'));
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
      expect(displayedClockSeconds(tester), greaterThan(pausedValue));

      await tester.tap(find.text('Reset'));
      await tester.pump();
      expect(displayedClockSeconds(tester), 0);
    },
  );

  testWidgets(
    'Saving a stopwatch session records its actual elapsed time and mode',
    (WidgetTester tester) async {
      await mountDashboard(tester, initialStopwatch: true);

      await tester.tap(find.text('Start stopwatch'));
      await tester.pump(const Duration(seconds: 65));
      await tester.pump();

      expect(find.text('Save this focus session'), findsOneWidget);
      await tester.tap(find.text('Save this focus session'));
      await tester.pump();
      await tester.pumpAndSettle();

      expect(find.text('Session complete.'), findsOneWidget);
      final sessions = await FocusStatsStore.loadSessions(limit: 10);
      expect(sessions, hasLength(1));
      expect(sessions.single.mode, 'stopwatch');
      expect(sessions.single.elapsedSeconds, greaterThanOrEqualTo(60));
      expect(sessions.single.durationMinutes, greaterThanOrEqualTo(1));
    },
  );

  testWidgets(
    'Focus timer completion saves one timer session automatically',
    (WidgetTester tester) async {
      await mountDashboard(tester);

      await tester.tap(find.text('Start focusing'));
      await tester.pump(const Duration(seconds: 61));
      await tester.pumpAndSettle();

      expect(find.text('Session complete.'), findsOneWidget);
      final sessions = await FocusStatsStore.loadSessions(limit: 10);
      expect(sessions, hasLength(1));
      expect(sessions.single.mode, 'timer');
      expect(sessions.single.durationMinutes, 1);
      expect(sessions.single.elapsedSeconds, 60);
    },
  );
}
