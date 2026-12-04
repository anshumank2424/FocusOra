import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:focusora/core/theme/app_theme.dart';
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
}
