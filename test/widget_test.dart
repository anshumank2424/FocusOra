import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focusora/app/focusora_app.dart';
import 'package:focusora/features/focus/application/focus_session_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {

  testWidgets('welcome screen matches the reference and saves first-run completion',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await tester.pumpWidget(
      const ProviderScope(
        child: FocusOraApp(initialLocation: '/onboarding'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Focus deeply.'), findsOneWidget);
    expect(find.text('Achieve consistently.'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('onboarding-brand-lockup')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('focusora-onboarding-art')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('onboarding-get-started')));
    await tester.pumpAndSettle();

    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getBool('focusora_onboarding_complete_v1'), isTrue);
    expect(find.text('Ready to focus?'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('initial release does not expose deferred app blocking',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: FocusOraApp()));
    await tester.pumpAndSettle();

    expect(find.text('Set up app blocklist'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('dashboard opens the focus session', (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: FocusOraApp()));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey<String>('focusora-brand-lockup')), findsOneWidget);
    expect(find.text('25:00'), findsOneWidget);
    expect(find.text('Choose your focus mode'), findsOneWidget);

    await tester.tap(find.text('Open focus session'));
    await tester.pumpAndSettle();

    expect(find.text('Focus session'), findsOneWidget);
    expect(find.text('Start session'), findsOneWidget);
    expect(find.text('CHOOSE YOUR MODE'), findsOneWidget);
  });

  testWidgets('dashboard opens progress analytics', (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: FocusOraApp()));
    await tester.pumpAndSettle();

    final analyticsButton = find.text('View progress & analytics');
    await tester.ensureVisible(analyticsButton);
    await tester.tap(analyticsButton);
    await tester.pumpAndSettle();

    expect(find.text('Progress & analytics'), findsOneWidget);
    expect(find.text('Your momentum'), findsOneWidget);
    expect(find.text('Lifetime XP'), findsOneWidget);

    await tester.drag(find.byType(ListView), const Offset(0, -650));
    await tester.pumpAndSettle();
    expect(find.text('Achievements'), findsOneWidget);

    await tester.drag(find.byType(ListView), const Offset(0, -1200));
    await tester.pumpAndSettle();
    expect(find.text('Focus by mode'), findsOneWidget);
  });

  testWidgets('custom duration can be entered without a disposal error',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: FocusOraApp()));
    await tester.pumpAndSettle();

    final customTimerCard = find.byKey(
      const ValueKey<String>('quick-start-custom'),
    );
    await tester.ensureVisible(customTimerCard);
    await tester.tap(customTimerCard);
    await tester.pumpAndSettle();
    expect(find.text('45:00'), findsOneWidget);

    final customChip = find.widgetWithText(ChoiceChip, 'Custom');
    await tester.ensureVisible(customChip);
    await tester.tap(customChip);
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.enterText(find.byType(TextField), '60');
    await tester.tap(find.text('Set timer'));
    await tester.pumpAndSettle();

    expect(find.text('60:00'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('cancelling custom duration leaves the default unchanged',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: FocusOraApp()));
    await tester.pumpAndSettle();

    final customTimerCard = find.byKey(const ValueKey<String>('quick-start-custom'));
    await tester.ensureVisible(customTimerCard);
    await tester.tap(customTimerCard);
    await tester.pumpAndSettle();

    final customChip = find.widgetWithText(ChoiceChip, 'Custom');
    await tester.ensureVisible(customChip);
    await tester.tap(customChip);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.text('45:00'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('stopwatch starts and can be paused', (WidgetTester tester) async {
    var now = DateTime.utc(2026, 12, 3);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          focusClockProvider.overrideWith((ref) => () => now),
        ],
        child: const FocusOraApp(),
      ),
    );
    await tester.pumpAndSettle();

    final pomodoroCard = find.byKey(
      const ValueKey<String>('quick-start-pomodoro'),
    );
    await tester.ensureVisible(pomodoroCard);
    await tester.tap(pomodoroCard);
    await tester.pumpAndSettle();

    final stopwatchChip = find.widgetWithText(ChoiceChip, 'Stopwatch');
    await tester.tap(stopwatchChip);
    await tester.pumpAndSettle();
    expect(find.text('COUNT-UP SESSION'), findsOneWidget);

    final startButton = find.text('Start session');
    await tester.ensureVisible(startButton);
    await tester.tap(startButton);
    now = now.add(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('00:02'), findsOneWidget);
    await tester.tap(find.text('Pause session'));
    await tester.pump();
    expect(find.text('Start session'), findsOneWidget);
  });
}
