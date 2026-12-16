import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focusora/app/focusora_app.dart';
import 'package:focusora/features/focus/application/focus_session_controller.dart';
import 'package:focusora/features/focus/domain/focus_session_models.dart';
import 'package:focusora/features/focus/domain/focus_session_repository.dart';
import 'package:focusora/features/focus/application/focus_session_notification_service.dart';
import 'package:focusora/core/widgets/focusora_horizon_visual.dart';
import 'package:focusora/features/tasks/domain/focus_task.dart';
import 'package:focusora/features/tasks/domain/focus_task_repository.dart';
import 'package:focusora/features/focus/presentation/focus_clock_components.dart' show CosmicFocusBackdrop;
import 'package:focusora/ui/widgets/flip_clock.dart' as split_flap;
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

void main() {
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

    final focusBackground = find.byWidgetPredicate(
      (widget) =>
          widget is Image &&
          widget.image is AssetImage &&
          (widget.image as AssetImage).assetName ==
              'assets/images/bg_focus.webp',
    );
    expect(focusBackground, findsOneWidget);
    expect(find.byType(CosmicFocusBackdrop), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('active-focus-mode-selector')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('active-focus-duration-selector')),
      findsOneWidget,
    );
    expect(find.byType(split_flap.FlipClock), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('active-focus-countdown')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Flip clock animates individual digits when time changes',
      (tester) async {
    Widget buildClock(int seconds) {
      return MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 360,
              child: split_flap.FlipClock(
                minutes: seconds ~/ 60,
                seconds: seconds % 60,
                fontSize: 62,
              ),
            ),
          ),
        ),
      );
    }

    await tester.pumpWidget(buildClock(60));
    expect(find.byType(split_flap.FlipClock), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(buildClock(59));
    await tester.pump(const Duration(milliseconds: 180));
    expect(find.byType(split_flap.FlipClock), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pump(const Duration(milliseconds: 500));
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

  testWidgets('Pomodoro Play opens Active Focus with note and end actions',
      (WidgetTester tester) async {
    var now = DateTime.utc(2026, 12, 3, 12);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          focusClockProvider.overrideWith((ref) => () => now),
        ],
        child: const FocusOraApp(initialLocation: '/pomodoro'),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const ValueKey<String>('pomodoro-play-pause')),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey<String>('active-focus-countdown')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('active-focus-more-options')),
      findsOneWidget,
    );

    now = now.add(const Duration(seconds: 8));
    await tester.pump(const Duration(seconds: 1));

    final moreOptions = find.byKey(
      const ValueKey<String>('active-focus-more-options'),
    );
    await tester.ensureVisible(moreOptions);
    await tester.pumpAndSettle();
    await tester.tap(moreOptions);
    await tester.pumpAndSettle();
    final addNoteButton = find.byKey(
      const ValueKey<String>('active-focus-add-note'),
    );
    await tester.ensureVisible(addNoteButton);
    await tester.tap(addNoteButton);
    await tester.pumpAndSettle();

    final noteInput = find.byType(TextField).last;
    await tester.ensureVisible(noteInput);
    await tester.enterText(noteInput, 'Reviewed the key formula.');
    await tester.tap(find.text('Save note'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(moreOptions);
    await tester.pumpAndSettle();
    await tester.tap(moreOptions);
    await tester.pumpAndSettle();
    expect(find.text('Edit your saved note'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();

    final endSessionButton = find.byKey(
      const ValueKey<String>('active-focus-end-session'),
    );
    await tester.ensureVisible(endSessionButton);
    await tester.tap(endSessionButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text('End session'));
    await tester.pumpAndSettle();

    expect(find.text('Session complete.'), findsOneWidget);
    expect(
      tester.widget<Semantics>(
        find.byKey(const ValueKey<String>('active-focus-countdown')),
      ).properties.value,
      '00:00',
    );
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

    expect(find.text('Focus deeply.'), findsOneWidget);
    expect(find.text('Achieve consistently.'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('onboarding-brand-lockup')),
      findsOneWidget,
    );
    expect(find.text('FocusOra'), findsOneWidget);
    expect(find.text('Focus. Achieve. Grow.'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('focusora-brand-divider')),
      findsOneWidget,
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

  testWidgets('Home hero starts the default Pomodoro session', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: FocusOraApp()));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey<String>('dashboard-home-timer')),
      findsOneWidget,
    );
    expect(find.text('25:00'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('home-horizon-arc')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('home-progress-sparkline')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('daily-focus-goal-progress')),
      findsOneWidget,
    );

    await tester.tap(
      find.byKey(const ValueKey<String>('dashboard-primary-focus-action')),
    );
    // A running session has a periodic ticker, so use bounded pumps instead
    // of waiting for the frame scheduler to become completely idle.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();

    expect(
      find.byKey(const ValueKey<String>('active-focus-countdown')),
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
    expect(find.text('Focus Horizon'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Quick Start'),
      180,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Quick Start'), findsOneWidget);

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

    expect(find.byType(FocusOraHorizonVisual), findsOneWidget);
    expect(find.byType(split_flap.FlipClock), findsOneWidget);
    expect(
      tester.widget<Semantics>(
        find.byKey(const ValueKey<String>('pomodoro-countdown')),
      ).properties.value,
      '25:00',
    );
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
    expect(find.text('Session history'), findsOneWidget);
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

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          focusSessionRepositoryProvider.overrideWithValue(repository),
        ],
        child: const FocusOraApp(initialLocation: '/history'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Today Mathematics'), findsOneWidget);
    expect(find.text('Yesterday Physics'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('history-date-picker')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('${yesterday.day}'));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    expect(find.text('Sessions on ${yesterday.day} ${_monthAbbreviation(yesterday.month)} ${yesterday.year}'), findsOneWidget);
    expect(find.text('Yesterday Physics'), findsOneWidget);
    expect(find.text('Today Mathematics'), findsNothing);
    expect(find.byKey(const ValueKey<String>('history-clear-date')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('history-clear-date')));
    await tester.pumpAndSettle();
    expect(find.text('Today Mathematics'), findsOneWidget);
    expect(find.text('Yesterday Physics'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Settings uses the shared FocusOra brand lockup',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: FocusOraApp(initialLocation: '/settings'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('FocusOra'),
      160,
      scrollable: find.byType(Scrollable).first,
    );

    expect(find.text('FocusOra'), findsOneWidget);
    expect(find.text('Focus. Achieve. Grow.'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('focusora-brand-mark')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('focusora-brand-divider')),
      findsOneWidget,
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

  testWidgets('Home shows reference sections and opens a Pomodoro session',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: FocusOraApp()));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey<String>('focusora-brand-lockup')),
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
      find.byKey(const ValueKey<String>('daily-focus-goal-progress')),
      findsOneWidget,
    );

    final homeTab = find.descendant(
      of: find.byKey(const ValueKey<String>('focusora-bottom-navigation')),
      matching: find.text('Home'),
    );
    await tester.tap(homeTab);
    await tester.pumpAndSettle();
    expect(find.text('Ready to focus?'), findsOneWidget);
    expect(tester.takeException(), isNull);

    final dashboardScroll = find.byType(Scrollable).first;
    expect(find.text('Ready to focus?'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Quick Start'),
      180,
      scrollable: dashboardScroll,
    );
    expect(find.text('Quick Start'), findsOneWidget);
    expect(find.text('Pomodoro'), findsOneWidget);
    expect(find.text('Plan'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Today’s Tasks'),
      220,
      scrollable: dashboardScroll,
    );
    expect(find.text('Today’s Tasks'), findsOneWidget);

    // Return to the top before opening a Quick Start card above the task list.
    await tester.drag(dashboardScroll, const Offset(0, 900));
    await tester.pumpAndSettle();

    final pomodoroCard = find.byKey(
      const ValueKey<String>('quick-start-pomodoro'),
    );
    await tester.scrollUntilVisible(
      pomodoroCard,
      180,
      scrollable: dashboardScroll,
    );
    await tester.ensureVisible(pomodoroCard);
    await tester.pumpAndSettle();
    await tester.tap(pomodoroCard);
    await tester.pumpAndSettle();

    expect(find.text('Pomodoro'), findsOneWidget);
    expect(
      tester.widget<Semantics>(
        find.byKey(const ValueKey<String>('pomodoro-countdown')),
      ).properties.value,
      '25:00',
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey<String>('pomodoro-cycle-selector')),
        matching: find.text('Focus'),
      ),
      findsOneWidget,
    );
    expect(find.text('Short Break'), findsOneWidget);
    expect(find.text('Long Break'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('pomodoro-today-summary')),
      findsOneWidget,
    );

    await tester.tap(find.text('Short Break'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Semantics>(
        find.byKey(const ValueKey<String>('pomodoro-countdown')),
      ).properties.value,
      '05:00',
    );

    await tester.tap(find.text('Long Break'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Semantics>(
        find.byKey(const ValueKey<String>('pomodoro-countdown')),
      ).properties.value,
      '15:00',
    );
  });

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
    expect(find.text('Plan one thing at a time.'), findsOneWidget);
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

    await tester.tap(find.byKey(const ValueKey<String>('tasks-filter-completed')));
    await tester.pumpAndSettle();
    expect(find.text('Physics revision'), findsOneWidget);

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
    expect(
      find.byKey(const ValueKey<String>('analytics-period-7')),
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
    expect(find.text('Manage your FocusOra experience.'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Session history'),
      160,
      scrollable: find.byType(Scrollable).first,
    );

    await tester.tap(find.text('Session history'));
    await tester.pumpAndSettle();
    expect(find.text('Session history'), findsOneWidget);

    await tester.tap(find.text('Focus'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('active-focus-countdown')), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey<String>('active-focus-open-menu')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(find.text('Focus Horizon'), findsOneWidget);

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tasks'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('focusora-tasks-page')), findsOneWidget);
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('focusora-home-dashboard')), findsOneWidget);
  });

  testWidgets('custom focus duration can be entered without a disposal error',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: FocusOraApp()));
    await tester.pumpAndSettle();

    final customCard = find.byKey(
      const ValueKey<String>('quick-start-custom'),
    );
    await tester.scrollUntilVisible(
      customCard,
      180,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(customCard);
    await tester.pumpAndSettle();
    await tester.tap(customCard);
    await tester.pumpAndSettle();

    expect(
      tester.widget<Semantics>(
        find.byKey(const ValueKey<String>('active-focus-countdown')),
      ).properties.value,
      '45:00',
    );

    await tester.tap(
      find.byKey(const ValueKey<String>('active-focus-duration-selector')),
    );
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.enterText(find.byType(TextField), '60');
    await tester.tap(find.text('Set timer'));
    await tester.pumpAndSettle();

    expect(
      tester.widget<Semantics>(
        find.byKey(const ValueKey<String>('active-focus-countdown')),
      ).properties.value,
      '60:00',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('cancelling custom duration leaves the default unchanged',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: FocusOraApp()));
    await tester.pumpAndSettle();

    final customCard = find.byKey(
      const ValueKey<String>('quick-start-custom'),
    );
    await tester.scrollUntilVisible(
      customCard,
      180,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(customCard);
    await tester.pumpAndSettle();
    await tester.tap(customCard);
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const ValueKey<String>('active-focus-duration-selector')),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(
      tester.widget<Semantics>(
        find.byKey(const ValueKey<String>('active-focus-countdown')),
      ).properties.value,
      '45:00',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('stopwatch starts and can be paused', (WidgetTester tester) async {
    var now = DateTime.utc(2026, 12, 3);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          focusClockProvider.overrideWith((ref) => () => now),
        ],
        child: const FocusOraApp(initialLocation: '/focus?mode=stopwatch'),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(DropdownButton<FocusMode>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Stopwatch').last);
    await tester.pumpAndSettle();
    expect(find.text('COUNT-UP SESSION'), findsOneWidget);

    final startButton = find.byKey(
      const ValueKey<String>('active-focus-pause-resume'),
    );
    await tester.ensureVisible(startButton);
    await tester.tap(startButton);
    now = now.add(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 1));

    expect(
      tester.widget<Semantics>(
        find.byKey(const ValueKey<String>('active-focus-countdown')),
      ).properties.value,
      '00:02',
    );
    await tester.tap(find.byKey(const ValueKey<String>('active-focus-pause')));
    await tester.pump();
    expect(find.text('Your session is paused.'), findsOneWidget);
  });
}
