import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:focusora/main.dart';
import 'package:focusora/core/theme/app_theme.dart';
import 'package:focusora/features/blocking/presentation/app_blocker_screen.dart';
import 'package:focusora/features/focus/data/local/focus_stats_store.dart';
import 'package:focusora/features/focus/presentation/session_completed_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  void usePhoneViewport(WidgetTester tester) {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  testWidgets('Onboarding continues into the five-tab app shell',
      (WidgetTester tester) async {
    usePhoneViewport(tester);
    await tester.pumpWidget(const FocusOraApp(showOnboarding: true));
    await tester.pumpAndSettle();

    expect(find.text('Focus deeply.'), findsNothing);
    expect(find.textContaining('Focus deeply.'), findsOneWidget);
    expect(find.text('Get Started'), findsOneWidget);

    await tester.tap(find.text('Get Started'));
    await tester.pumpAndSettle();

    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Analytics'), findsOneWidget);
    expect(find.text('Blockers'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);
  });

  testWidgets('Home and bottom navigation show each main destination',
      (WidgetTester tester) async {
    usePhoneViewport(tester);
    await tester.pumpWidget(const FocusOraApp(showOnboarding: false));
    await tester.pumpAndSettle();

    final BuildContext homeContext = tester.element(find.byType(Scaffold).first);
    final ThemeData appTheme = Theme.of(homeContext);
    expect(appTheme.colorScheme.primary, AppTheme.brandPurple);
    expect(appTheme.scaffoldBackgroundColor, AppTheme.background);
    expect(appTheme.textTheme.bodyMedium?.fontFamily, AppTheme.fontFamily);

    expect(find.text('Ready to focus?'), findsOneWidget);
    expect(find.text('YOUR SPACE TO FOCUS'), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
    expect(find.text('Choose your focus mode'), findsOneWidget);
    expect(find.text('Pomodoro'), findsOneWidget);
    expect(find.text('Deep Focus'), findsOneWidget);
    expect(find.text('Stopwatch'), findsOneWidget);
    expect(find.text('Custom timer'), findsOneWidget);

    await tester.tap(find.text('Focus'));
    await tester.pumpAndSettle();
    expect(find.text('25:00'), findsOneWidget);
    expect(find.text('FOCUS HORIZON'), findsOneWidget);

    await tester.ensureVisible(find.text('Pomodoro'));
    await tester.tap(find.text('Pomodoro'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Pause session'), findsOneWidget);

    await tester.ensureVisible(find.text('Pause session'));
    await tester.tap(find.text('Pause session'));
    await tester.pump();
    expect(find.text('Start focusing'), findsOneWidget);

    await tester.ensureVisible(find.text('15 min'));
    await tester.tap(find.text('15 min'));
    await tester.pump();
    expect(find.text('15:00'), findsOneWidget);

    await tester.tap(find.text('Analytics'));
    await tester.pumpAndSettle();
    expect(find.text('A clear view of your effort.'), findsOneWidget);
    await tester.ensureVisible(find.text('View session history'));
    await tester.tap(find.text('View session history'));
    await tester.pumpAndSettle();
    expect(find.text('Your focus, over time.'), findsOneWidget);
    expect(find.text('RECENT SESSIONS'), findsOneWidget);
    expect(find.text('No completed sessions yet'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Blockers'));
    await tester.pumpAndSettle();
    expect(find.text('Blocking is not active'), findsOneWidget);

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Profile & settings'), findsOneWidget);

    await tester.tap(find.text('YouTube Study Mode'));
    await tester.pumpAndSettle();
    expect(find.text('Planned feature · Post-MVP'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

  });

  testWidgets('Pomodoro setup opens the focus workspace',
      (WidgetTester tester) async {
    usePhoneViewport(tester);
    await tester.pumpWidget(const FocusOraApp(showOnboarding: false));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Pomodoro').first);
    await tester.pumpAndSettle();
    expect(find.text('Work in focused intervals.'), findsOneWidget);
    expect(find.text('25:00'), findsOneWidget);

    await tester.tap(find.text('Short'));
    await tester.pumpAndSettle();
    expect(find.text('05:00'), findsOneWidget);
    expect(find.text('Start short break'), findsOneWidget);
    final startBreakButton = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Start short break'),
    );
    expect(startBreakButton.onPressed, isNotNull);

    await tester.tap(find.text('Start short break'));
    await tester.pump();
    expect(find.text('Pause short break'), findsOneWidget);
    await tester.tap(find.text('Pause short break'));
    await tester.pump();

    await tester.tap(find.text('Focus').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start focus block'));
    await tester.pump();
    expect(find.text('Pause focus block'), findsOneWidget);
    await tester.tap(find.text('Pause focus block'));
    await tester.pump();

    await tester.ensureVisible(find.text('Use Focus Horizon timer instead'));
    await tester.tap(find.text('Use Focus Horizon timer instead'));
    await tester.pumpAndSettle();
    expect(find.text('FOCUS HORIZON'), findsOneWidget);
  });



  testWidgets('App blocker opens its focus shield preview route',
      (WidgetTester tester) async {
    usePhoneViewport(tester);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Builder(
          builder: (context) => AppBlockerScreen(
            onPreviewShield: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (routeContext) => FocusModeActiveScreen(
                    onReturnToFocus: () => Navigator.of(routeContext).pop(),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Preview focus shield screen'));
    await tester.tap(find.text('Preview focus shield screen'));
    await tester.pumpAndSettle();
    expect(
      find.text('PREVIEW ONLY — APP BLOCKING IS NOT CONNECTED'),
      findsOneWidget,
    );
  });

  testWidgets('Home and focus workspace fit a compact phone viewport',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const FocusOraApp(showOnboarding: false));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Focus'));
    await tester.pumpAndSettle();
    expect(find.text('FOCUS HORIZON'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });


  testWidgets('Analytics shows weekly totals and saved subject breakdown',
      (WidgetTester tester) async {
    usePhoneViewport(tester);
    final now = DateTime.now();
    var current = const FocusStats.empty();

    current = await FocusStatsStore.recordSession(
      current: current,
      minutes: 60,
      startedAt: now.subtract(const Duration(hours: 3)),
      completedAt: now.subtract(const Duration(hours: 2)),
      elapsedSeconds: 3600,
      subject: 'Physics',
      mode: 'timer',
    );
    await FocusStatsStore.recordSession(
      current: current,
      minutes: 30,
      startedAt: now.subtract(const Duration(hours: 1)),
      completedAt: now,
      elapsedSeconds: 1800,
      subject: 'Chemistry',
      mode: 'stopwatch',
    );

    await tester.pumpWidget(const FocusOraApp(showOnboarding: false));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Analytics'));
    await tester.pumpAndSettle();

    expect(find.text('Weekly activity'), findsOneWidget);
    expect(find.text('2 completed sessions · Last 7 days'), findsOneWidget);
    expect(find.text('Focus by subject'), findsOneWidget);
    expect(find.text('Physics'), findsOneWidget);
    expect(find.text('Chemistry'), findsOneWidget);
  });

  testWidgets('Session completion screen only displays supplied saved metrics',
      (WidgetTester tester) async {
    usePhoneViewport(tester);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: const SessionCompletedScreen(
          focusMinutes: 25,
          xpEarned: 25,
          completedSessions: 3,
          totalFocusMinutes: 95,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Session complete.'), findsOneWidget);
    expect(find.text('25 min'), findsOneWidget);
    expect(find.text('+25'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('View analytics'), findsOneWidget);
  });
}
