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
        overrides: <Override>[
          focusSessionNotificationServiceProvider.overrideWithValue(
            notificationService,
          ),
        ],
        child: const FocusOraApp(initialLocation: '/settings'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Current target · 6h / day'), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey<String>('settings-edit-daily-goal')),
    );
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

    await tester.tap(
      find.byKey(
        const ValueKey<String>('settings-notification-style-simple'),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      notificationService.notificationStyle,
      FocusSessionNotificationStyle.simple,
    );

    final vibrationOnlyChip = find.byKey(
      const ValueKey<String>('settings-end-alert-vibration_only'),
    );
    await tester.ensureVisible(vibrationOnlyChip);
    await tester.pumpAndSettle();
    await tester.tap(vibrationOnlyChip);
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

    expect(find.text('Daily focus goal'), findsOneWidget);
    expect(find.text('Session completion alert'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Session history'),
      160,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Session history'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
