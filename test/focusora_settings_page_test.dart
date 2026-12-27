import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:focusora/app/focusora_app.dart';
import 'package:focusora/features/focus/application/focus_session_notification_service.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets('Settings saves the daily goal and notification preferences',
      (WidgetTester tester) async {
    final notificationService = NoopFocusSessionNotificationService();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          focusSessionNotificationServiceProvider.overrideWithValue(
            notificationService,
          ),
        ],
        child: const FocusOraApp(initialLocation: '/settings'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Daily focus goal'),
      140,
      scrollable: find.byType(Scrollable).first,
    );

    expect(find.text('Current target · 6h / day'), findsOneWidget);
    final editGoal = find.byKey(
      const ValueKey<String>('settings-edit-daily-goal'),
    );
    await tester.ensureVisible(editGoal);
    await tester.pumpAndSettle();

    await tester.tap(editGoal);
    await tester.pumpAndSettle();

    final slider = tester.widget<Slider>(
      find.byKey(const ValueKey<String>('settings-daily-goal-slider')),
    );
    slider.onChanged!(240);
    await tester.pump();

    expect(find.text('4h / day'), findsOneWidget);
    await tester.tap(
      find.byKey(const ValueKey<String>('settings-daily-goal-save')),
    );
    await tester.pumpAndSettle();

    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getInt('focusora_daily_goal_minutes_v1'), 240);
    expect(find.text('Current target · 4h / day'), findsOneWidget);

    await tester.drag(
      find.byType(Scrollable).first,
      const Offset(0, 1400),
    );
    await tester.pumpAndSettle();
    final bigTimerToggle = find.byKey(
      const ValueKey<String>('settings-toggle-big-timer'),
    );
    await tester.scrollUntilVisible(
      bigTimerToggle,
      140,
      scrollable: find.byType(Scrollable).first,
    );
    tester.widget<Switch>(bigTimerToggle).onChanged!(false);
    await tester.pumpAndSettle();
    expect(
      notificationService.notificationStyle,
      FocusSessionNotificationStyle.simple,
    );

    final soundToggle = find.byKey(
      const ValueKey<String>('settings-toggle-sound'),
    );
    await tester.scrollUntilVisible(
      soundToggle,
      140,
      scrollable: find.byType(Scrollable).first,
    );
    tester.widget<Switch>(soundToggle).onChanged!(false);
    await tester.pumpAndSettle();
    expect(
      notificationService.endAlertStyle,
      FocusSessionEndAlertStyle.vibrationOnly,
    );

    expect(tester.takeException(), isNull);
  });

  testWidgets('Settings has no horizontal overflow on a narrow phone',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const ProviderScope(
        child: FocusOraApp(initialLocation: '/settings'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Go Premium'), findsOneWidget);
    expect(find.text('SESSION LENGTH'), findsOneWidget);
    expect(find.text('NOTIFICATION SOUND'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('NOTIFICATION TOGGLES'),
      140,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('NOTIFICATION TOGGLES'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('THEMES'),
      160,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('THEMES'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Daily focus goal'),
      160,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Daily focus goal'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Settings does not expose the retired screen preview route',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: FocusOraApp(initialLocation: '/settings'),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey<String>('settings-preview-new-focus-screen')),
      findsNothing,
    );
    expect(find.text('Preview new screen'), findsNothing);
    expect(find.text('SCREEN PREVIEW'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
