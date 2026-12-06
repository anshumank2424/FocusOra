import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focusora/features/focus/application/focus_session_controller.dart';
import 'package:focusora/features/focus/application/focus_session_notification_content.dart';
import 'package:focusora/features/focus/application/focus_session_notification_decoration.dart';
import 'package:focusora/features/focus/application/focus_session_notification_service.dart';

class _FakeNotificationService implements FocusSessionNotificationService {
  @override
  FocusSessionEndAlertStyle get endAlertStyle => selectedStyle;

  @override
  FocusSessionNotificationStyle get notificationStyle =>
      selectedNotificationStyle;

  @override
  String? get initializationError => _initializationError;
  set initializationError(String? value) => _initializationError = value;
  String? _initializationError;

  bool enabled = true;
  bool shouldPrompt = false;
  bool permissionGranted = true;
  bool exactAllowed = true;
  FocusSessionEndAlertStyle selectedStyle =
      FocusSessionEndAlertStyle.defaultStyle;
  FocusSessionNotificationStyle selectedNotificationStyle =
      FocusSessionNotificationStyle.defaultStyle;
  final List<({
    FocusMode mode,
    DateTime endsAtUtc,
    FocusSessionEndAlertStyle style,
  })> scheduled = [];
  int cancelCount = 0;
  int promptHandledCount = 0;
  void Function(String? actionId)? tapHandler;
  final List<FocusSessionState> ongoingPosts = [];
  final List<FocusSessionState> pausedPosts = [];
  final List<FocusSessionNotificationContent> ongoingContent = [];
  final List<FocusSessionNotificationContent> pausedContent = [];
  final List<FocusSessionNotificationContent> scheduledCompletionContent = [];
  final List<FocusSessionNotificationContent> completionContent = [];

  @override
  Future<void> initialize() async {}

  @override
  void setNotificationTapHandler(void Function(String? actionId)? handler) {
    tapHandler = handler;
  }

  @override
  Future<void> showOngoingSession({required FocusSessionState session}) async {
    ongoingPosts.add(session);
    ongoingContent.add(
      FocusSessionNotificationCopy.ongoing(session, paused: false),
    );
  }

  @override
  Future<void> showPausedSession({required FocusSessionState session}) async {
    pausedPosts.add(session);
    pausedContent.add(
      FocusSessionNotificationCopy.ongoing(session, paused: true),
    );
  }

  @override
  Future<void> showCompletion({
    required FocusSessionState session,
    required FocusSessionEndAlertStyle endAlertStyle,
  }) async {
    completionContent.add(FocusSessionNotificationCopy.completion(session));
  }

  @override
  Future<void> setEndAlertStyle(FocusSessionEndAlertStyle style) async {
    selectedStyle = style;
  }

  @override
  Future<void> setNotificationStyle(FocusSessionNotificationStyle style) async {
    selectedNotificationStyle = style;
  }

  @override
  Future<void> openEndAlertChannelSettings({
    required FocusSessionEndAlertStyle style,
  }) async {}

  @override
  Future<bool> areNotificationsEnabled() async => enabled;

  @override
  Future<bool> shouldRequestNotificationPermission() async => shouldPrompt;

  @override
  Future<bool> requestNotificationPermission() async => permissionGranted;

  @override
  Future<void> markNotificationPermissionHandled() async {
    promptHandledCount++;
  }

  @override
  Future<bool> scheduleCompletion({
    required FocusSessionState session,
    required DateTime endsAtUtc,
    required FocusSessionEndAlertStyle endAlertStyle,
  }) async {
    scheduled.add((
      mode: session.mode,
      endsAtUtc: endsAtUtc.toUtc(),
      style: endAlertStyle,
    ));
    scheduledCompletionContent.add(
      FocusSessionNotificationCopy.completion(session),
    );
    return exactAllowed;
  }

  @override
  Future<bool> requestExactAlarmsPermission() async => exactAllowed;

  @override
  Future<void> openNotificationSettings() async {}

  @override
  Future<void> cancelCompletion() async {
    cancelCount++;
  }
}

FocusSessionState _session({
  FocusMode mode = FocusMode.pomodoro,
  bool isRunning = true,
  bool isComplete = false,
  DateTime? deadline,
  int? durationSeconds,
  int elapsedSeconds = 0,
  String? taskTitle,
  String? note,
}) {
  return FocusSessionState(
    mode: mode,
    durationSeconds: durationSeconds ?? mode.defaultDurationSeconds,
    remainingSeconds: durationSeconds ?? mode.defaultDurationSeconds,
    elapsedSeconds: elapsedSeconds,
    isRunning: isRunning,
    isComplete: isComplete,
    sessionStartedAtUtc: DateTime.utc(2026, 12, 4, 10),
    countdownEndsAtUtc: deadline ?? DateTime.utc(2026, 12, 4, 10, 25),
    taskTitle: taskTitle,
    note: note,
  );
}

void main() {
  group('FocusSessionNotificationStyle', () {
    test('defaults to Big timer and persists a selected Simple style', () async {
      final service = _FakeNotificationService();
      final container = ProviderContainer(
        overrides: [
          focusSessionNotificationServiceProvider.overrideWithValue(service),
        ],
      );
      addTearDown(container.dispose);

      expect(
        container.read(focusSessionNotificationStyleProvider),
        FocusSessionNotificationStyle.bigTimer,
      );

      await container
          .read(focusSessionNotificationStyleProvider.notifier)
          .select(FocusSessionNotificationStyle.simple);

      expect(
        service.selectedNotificationStyle,
        FocusSessionNotificationStyle.simple,
      );
      expect(
        container.read(focusSessionNotificationStyleProvider),
        FocusSessionNotificationStyle.simple,
      );
    });

    test('falls back to the already-posted Simple notification if decoration throws',
        () async {
      var simplePosted = false;
      var decorationAttempted = false;
      Object? loggedError;

      final decorated = await postSimpleThenDecorate(
        postSimple: () async {
          simplePosted = true;
        },
        shouldDecorate: true,
        decorate: () async {
          decorationAttempted = true;
          throw StateError('RemoteViews decoration failed');
        },
        onDecorationError: (error, stackTrace) {
          loggedError = error;
        },
      );

      expect(simplePosted, isTrue);
      expect(decorationAttempted, isTrue);
      expect(decorated, isFalse);
      expect(loggedError, isA<StateError>());
    });

    test('Simple preference never attempts native decoration', () async {
      var simplePosted = false;
      var decorationAttempted = false;

      final decorated = await postSimpleThenDecorate(
        postSimple: () async {
          simplePosted = true;
        },
        shouldDecorate: false,
        decorate: () async {
          decorationAttempted = true;
        },
        onDecorationError: (_, __) {},
      );

      expect(simplePosted, isTrue);
      expect(decorationAttempted, isFalse);
      expect(decorated, isFalse);
    });
  });

  test('ongoing actions run in background while completion actions open UI',
      () {
    final now = DateTime.utc(2026, 12, 5, 9);
    final running = FocusSessionState(
      mode: FocusMode.pomodoro,
      durationSeconds: 1500,
      remainingSeconds: 900,
      elapsedSeconds: 600,
      isRunning: true,
      isComplete: false,
      sessionStartedAtUtc: now,
      countdownEndsAtUtc: now.add(const Duration(minutes: 15)),
    );
    final ongoing = FocusSessionNotificationCopy.ongoing(
      running,
      paused: false,
    );
    final paused = FocusSessionNotificationCopy.ongoing(
      running.copyWith(isRunning: false, clearCountdownEndsAtUtc: true),
      paused: true,
    );
    final completion = FocusSessionNotificationCopy.completion(
      running.copyWith(isRunning: false, isComplete: true),
    );

    expect(
      ongoing.actions.map((action) => action.showsUserInterface),
      everyElement(isFalse),
    );
    expect(
      paused.actions.map((action) => action.showsUserInterface),
      everyElement(isFalse),
    );
    expect(
      completion.actions.map((action) => action.label),
      ['Start 5-min break', 'New session'],
    );
    expect(
      completion.actions.map((action) => action.showsUserInterface),
      everyElement(isTrue),
    );
  });


  group('FocusSessionNotificationScheduler', () {
    test('new installs default to sound and vibration', () {
      expect(
        FocusSessionEndAlertStyle.fromPreferenceValue(null),
        FocusSessionEndAlertStyle.soundAndVibration,
      );
      expect(
        _FakeNotificationService().endAlertStyle,
        FocusSessionEndAlertStyle.soundAndVibration,
      );
    });

    test('selects the configured end-alert style for every channel option',
        () async {
      for (final style in FocusSessionEndAlertStyle.values) {
        final service = _FakeNotificationService();
        final scheduler = FocusSessionNotificationScheduler(
          service: service,
          onHintChanged: (_) {},
          endAlertStyle: style,
          clock: () => DateTime.utc(2026, 12, 4, 10),
        );

        await scheduler.restore(_session());

        expect(service.scheduled, hasLength(1));
        expect(service.scheduled.single.style, style);
        await scheduler.dispose();
      }
    });

    test('reschedules an active countdown when alert style changes',
        () async {
      final service = _FakeNotificationService();
      final scheduler = FocusSessionNotificationScheduler(
        service: service,
        onHintChanged: (_) {},
        clock: () => DateTime.utc(2026, 12, 4, 10),
      );
      await scheduler.restore(_session());
      expect(
        service.scheduled.single.style,
        FocusSessionEndAlertStyle.soundAndVibration,
      );

      await scheduler.onEndAlertStyleChanged(
        FocusSessionEndAlertStyle.vibrationOnly,
      );

      expect(service.cancelCount, 1);
      expect(service.scheduled, hasLength(2));
      expect(
        service.scheduled.last.style,
        FocusSessionEndAlertStyle.vibrationOnly,
      );
      await scheduler.dispose();
    });

    test('formats ongoing content using task, note, planned duration and deadline',
        () async {
      final service = _FakeNotificationService();
      final custom = _session(
        mode: FocusMode.custom,
        durationSeconds: 38 * 60,
        deadline: DateTime.utc(2026, 12, 4, 10, 50),
        taskTitle: 'Physics numericals',
        note: 'Start with question 3.',
      );

      await service.showOngoingSession(session: custom);
      final content = service.ongoingContent.single;
      expect(content.title, 'Focus · 38 min');
      expect(content.body, 'Physics numericals');
      expect(content.body, isNot('Custom'));
      expect(content.subText, matches(r'^Ends \d{1,2}:\d{2} (AM|PM)$'));

      final noteOnly = _session(
        mode: FocusMode.custom,
        durationSeconds: 45 * 60,
        note: 'Revise integration by parts.',
      );
      await service.showOngoingSession(session: noteOnly);
      expect(service.ongoingContent.last.title, 'Focus · 45 min');
      expect(service.ongoingContent.last.body, 'Revise integration by parts.');

      await service.showOngoingSession(session: _session());
      expect(service.ongoingContent.last.title, 'Focus · 25 min');
      expect(service.ongoingContent.last.body, 'Pomodoro');
    });

    test('uses stopwatch and break-specific ongoing titles', () async {
      final service = _FakeNotificationService();
      await service.showOngoingSession(
        session: _session(
          mode: FocusMode.stopwatch,
          durationSeconds: 0,
          deadline: null,
          elapsedSeconds: 75,
        ),
      );
      expect(service.ongoingContent.single.title, 'Stopwatch');
      expect(service.ongoingContent.single.subText, isNull);

      await service.showOngoingSession(
        session: _session(mode: FocusMode.shortBreak),
      );
      expect(service.ongoingContent.last.title, 'Break · 5 min');
      expect(service.ongoingContent.last.body, 'Short Break');
    });

    test('refreshes ongoing content when task or note changes', () async {
      final service = _FakeNotificationService();
      final scheduler = FocusSessionNotificationScheduler(
        service: service,
        onHintChanged: (_) {},
        clock: () => DateTime.utc(2026, 12, 4, 10),
      );
      final started = _session();
      await scheduler.restore(started);
      await scheduler.onSessionChanged(
        previous: started,
        next: started.copyWith(taskTitle: 'Chemistry revision'),
      );

      expect(service.ongoingContent, hasLength(2));
      expect(service.ongoingContent.last.body, 'Chemistry revision');
      expect(service.scheduled, hasLength(1));
      await scheduler.dispose();
    });

    test('completion content contains earned focus XP and correct actions',
        () async {
      final service = _FakeNotificationService();
      await service.showCompletion(
        session: _session(
          isRunning: false,
          isComplete: true,
          elapsedSeconds: 25 * 60,
        ),
        endAlertStyle: FocusSessionEndAlertStyle.defaultStyle,
      );
      final focus = service.completionContent.single;
      expect(focus.title, 'Session complete');
      expect(focus.body, '25 min focused · +25 XP');
      expect(
        focus.actions.map((action) => action.label),
        ['Start 5-min break', 'New session'],
      );
      expect(
        focus.actions.map((action) => action.id),
        [focusSessionStartBreakActionId, focusSessionNewSessionActionId],
      );
      expect(focus.actions.every((action) => action.showsUserInterface), isTrue);

      await service.showCompletion(
        session: _session(
          mode: FocusMode.shortBreak,
          isRunning: false,
          isComplete: true,
          elapsedSeconds: 5 * 60,
        ),
        endAlertStyle: FocusSessionEndAlertStyle.defaultStyle,
      );
      final rest = service.completionContent.last;
      expect(rest.body, '5 min break complete.');
      expect(rest.actions.map((action) => action.label), ['Start focus']);
      expect(rest.actions.single.id, focusSessionStartFocusActionId);
      expect(rest.actions.single.showsUserInterface, isTrue);
    });

    test('scheduled end alert includes completion text and actions', () async {
      final service = _FakeNotificationService();
      final scheduler = FocusSessionNotificationScheduler(
        service: service,
        onHintChanged: (_) {},
        clock: () => DateTime.utc(2026, 12, 4, 10),
      );
      await scheduler.restore(_session());
      expect(service.scheduledCompletionContent.single.title, 'Session complete');
      expect(
        service.scheduledCompletionContent.single.body,
        '25 min focused · +25 XP',
      );
      expect(
        service.scheduledCompletionContent.single.actions.map((action) => action.label),
        ['Start 5-min break', 'New session'],
      );
      await scheduler.dispose();
    });

    test('schedules the exact UTC deadline immediately when countdown starts',
        () async {
      final service = _FakeNotificationService();
      final hints = <FocusSessionNotificationHintState?>[];
      final scheduler = FocusSessionNotificationScheduler(
        service: service,
        onHintChanged: hints.add,
        clock: () => DateTime.utc(2026, 12, 4, 10),
      );

      await scheduler.restore(_session());

      expect(service.scheduled, hasLength(1));
      expect(service.ongoingPosts, hasLength(1));
      expect(service.ongoingPosts.single.isRunning, isTrue);
      expect(service.scheduled.single.mode, FocusMode.pomodoro);
      expect(
        service.scheduled.single.endsAtUtc,
        DateTime.utc(2026, 12, 4, 10, 25),
      );
      expect(hints.last, isNull);

      await scheduler.onLifecycleChanged(AppLifecycleState.paused);
      expect(service.scheduled, hasLength(1));
      await scheduler.dispose();
    });

    test('does not reschedule on countdown ticks with the same deadline',
        () async {
      final service = _FakeNotificationService();
      final scheduler = FocusSessionNotificationScheduler(
        service: service,
        onHintChanged: (_) {},
        clock: () => DateTime.utc(2026, 12, 4, 10),
      );
      final started = _session();
      await scheduler.restore(started);
      await scheduler.onLifecycleChanged(AppLifecycleState.paused);
      await scheduler.onSessionChanged(
        previous: started,
        next: started.copyWith(remainingSeconds: started.remainingSeconds - 1),
      );

      expect(service.scheduled, hasLength(1));
      expect(service.cancelCount, 0);
      await scheduler.dispose();
    });

    test('cancels on pause and reschedules at the new resumed deadline',
        () async {
      final service = _FakeNotificationService();
      final scheduler = FocusSessionNotificationScheduler(
        service: service,
        onHintChanged: (_) {},
        clock: () => DateTime.utc(2026, 12, 4, 10),
      );
      final started = _session();
      await scheduler.restore(started);
      await scheduler.onLifecycleChanged(AppLifecycleState.paused);

      final paused = FocusSessionState(
        mode: FocusMode.pomodoro,
        durationSeconds: 1500,
        remainingSeconds: 1400,
        elapsedSeconds: 100,
        isRunning: false,
        isComplete: false,
        sessionStartedAtUtc: started.sessionStartedAtUtc,
        countdownEndsAtUtc: null,
      );
      await scheduler.onSessionChanged(previous: started, next: paused);
      expect(service.cancelCount, 1);

      final resumed = _session(
        deadline: DateTime.utc(2026, 12, 4, 10, 12),
      );
      await scheduler.onSessionChanged(previous: paused, next: resumed);
      expect(service.scheduled, hasLength(2));
      expect(
        service.scheduled.last.endsAtUtc,
        DateTime.utc(2026, 12, 4, 10, 12),
      );
      await scheduler.dispose();
    });

    test('replaces the ongoing notification with a static paused notification',
        () async {
      final service = _FakeNotificationService();
      final scheduler = FocusSessionNotificationScheduler(
        service: service,
        onHintChanged: (_) {},
        clock: () => DateTime.utc(2026, 12, 4, 10),
      );
      final started = _session();
      await scheduler.restore(started);

      final paused = FocusSessionState(
        mode: started.mode,
        durationSeconds: started.durationSeconds,
        remainingSeconds: 1400,
        elapsedSeconds: 100,
        isRunning: false,
        isComplete: false,
        sessionStartedAtUtc: started.sessionStartedAtUtc,
      );
      await scheduler.onSessionChanged(previous: started, next: paused);

      expect(service.ongoingPosts, hasLength(1));
      expect(service.pausedPosts, hasLength(1));
      expect(service.pausedPosts.single.isRunning, isFalse);
      expect(service.cancelCount, 1);
      await scheduler.dispose();
    });

    test('cancels the ongoing notification when the session is reset',
        () async {
      final service = _FakeNotificationService();
      final scheduler = FocusSessionNotificationScheduler(
        service: service,
        onHintChanged: (_) {},
        clock: () => DateTime.utc(2026, 12, 4, 10),
      );
      final started = _session();
      await scheduler.restore(started);

      await scheduler.onSessionChanged(
        previous: started,
        next: FocusSessionState.forMode(FocusMode.pomodoro),
      );

      expect(service.ongoingPosts, hasLength(1));
      expect(service.cancelCount, 1);
      await scheduler.dispose();
    });

    test('cancels a scheduled alert when session completes in foreground',
        () async {
      final service = _FakeNotificationService();
      final scheduler = FocusSessionNotificationScheduler(
        service: service,
        onHintChanged: (_) {},
        clock: () => DateTime.utc(2026, 12, 4, 10),
      );
      final started = _session();
      await scheduler.restore(started);
      expect(service.scheduled, hasLength(1));

      final completed = _session(
        isRunning: false,
        isComplete: true,
        elapsedSeconds: 25 * 60,
      );
      await scheduler.onSessionChanged(previous: started, next: completed);

      expect(service.cancelCount, 1);
      expect(service.completionContent, hasLength(1));
      expect(service.completionContent.single.body, '25 min focused · +25 XP');
      await scheduler.dispose();
    });

    test('keeps OS alert if timer completes while app is backgrounded',
        () async {
      final service = _FakeNotificationService();
      final scheduler = FocusSessionNotificationScheduler(
        service: service,
        onHintChanged: (_) {},
        clock: () => DateTime.utc(2026, 12, 4, 10),
      );
      final started = _session();
      await scheduler.restore(started);
      await scheduler.onLifecycleChanged(AppLifecycleState.paused);

      final completed = _session(isRunning: false, isComplete: true);
      await scheduler.onSessionChanged(previous: started, next: completed);

      expect(service.scheduled, hasLength(1));
      expect(service.cancelCount, 0);

      await scheduler.onLifecycleChanged(AppLifecycleState.resumed);
      expect(service.cancelCount, 0);
      expect(service.completionContent, isEmpty);
      await scheduler.dispose();
    });

    test('does not schedule stopwatch sessions and cancels stale alerts',
        () async {
      final service = _FakeNotificationService();
      final scheduler = FocusSessionNotificationScheduler(
        service: service,
        onHintChanged: (_) {},
        clock: () => DateTime.utc(2026, 12, 4, 10),
      );
      final countdown = _session();
      await scheduler.restore(countdown);
      await scheduler.onLifecycleChanged(AppLifecycleState.paused);

      final stopwatch = FocusSessionState(
        mode: FocusMode.stopwatch,
        durationSeconds: 0,
        remainingSeconds: 0,
        elapsedSeconds: 20,
        isRunning: true,
        isComplete: false,
        sessionStartedAtUtc: countdown.sessionStartedAtUtc,
        runStartedAtUtc: DateTime.utc(2026, 12, 4, 10),
        countdownEndsAtUtc: null,
      );
      await scheduler.onSessionChanged(previous: countdown, next: stopwatch);

      expect(service.scheduled, hasLength(1));
      expect(service.cancelCount, 1);
      await scheduler.dispose();
    });

    test('cancels on reset and completion while foregrounded', () async {
      final service = _FakeNotificationService();
      final scheduler = FocusSessionNotificationScheduler(
        service: service,
        onHintChanged: (_) {},
        clock: () => DateTime.utc(2026, 12, 4, 10),
      );
      final started = _session();
      await scheduler.restore(started);

      final reset = FocusSessionState.forMode(FocusMode.pomodoro);
      await scheduler.onSessionChanged(previous: started, next: reset);
      expect(service.cancelCount, 1);

      final secondStart = _session();
      await scheduler.onSessionChanged(previous: reset, next: secondStart);
      expect(service.scheduled, hasLength(2));

      final completed = _session(isRunning: false, isComplete: true);
      await scheduler.onSessionChanged(
        previous: secondStart,
        next: completed,
      );
      expect(service.cancelCount, 2);
      await scheduler.dispose();
    });


    test('does not recreate a completion notification after background Stop',
        () async {
      final service = _FakeNotificationService();
      final scheduler = FocusSessionNotificationScheduler(
        service: service,
        onHintChanged: (_) {},
        clock: () => DateTime.utc(2026, 12, 4, 10),
      );
      final started = _session();
      await scheduler.restore(started);
      await service.cancelCompletion();

      final stoppedByBackgroundAction = _session(
        isRunning: false,
        isComplete: true,
      ).copyWith(suppressCompletionNotification: true);
      await scheduler.onSessionChanged(
        previous: started,
        next: stoppedByBackgroundAction,
      );

      expect(service.completionContent, isEmpty);
      expect(service.cancelCount, 1);
      await scheduler.dispose();
    });

    test('retries with exact scheduling after exact-alarm access is granted',
        () async {
      final service = _FakeNotificationService()..exactAllowed = false;
      final scheduler = FocusSessionNotificationScheduler(
        service: service,
        onHintChanged: (_) {},
        clock: () => DateTime.utc(2026, 12, 4, 10),
      );
      final started = _session();
      await scheduler.restore(started);
      expect(service.scheduled, hasLength(1));

      service.exactAllowed = true;
      await scheduler.onLifecycleChanged(AppLifecycleState.resumed);

      expect(service.scheduled, hasLength(2));
      expect(service.cancelCount, 1);
      await scheduler.dispose();
    });

    test('shows an exact-alarm hint while retaining the inexact alert', () async {
      final service = _FakeNotificationService()..exactAllowed = false;
      final hints = <FocusSessionNotificationHintState?>[];
      final scheduler = FocusSessionNotificationScheduler(
        service: service,
        onHintChanged: hints.add,
        clock: () => DateTime.utc(2026, 12, 4, 10),
      );

      await scheduler.restore(_session());

      expect(service.scheduled, hasLength(1));
      expect(
        hints.last?.issue,
        FocusSessionNotificationIssue.exactAlarmNotAllowed,
      );
      await scheduler.dispose();
    });

    test('surfaces timezone/plugin initialization failures instead of falling back',
        () async {
      final service = _FakeNotificationService()
        ..initializationError = 'TimeZoneInitException: invalid database';
      final hints = <FocusSessionNotificationHintState?>[];
      final scheduler = FocusSessionNotificationScheduler(
        service: service,
        onHintChanged: hints.add,
      );

      await scheduler.restore(_session());

      expect(service.scheduled, isEmpty);
      expect(
        hints.last?.issue,
        FocusSessionNotificationIssue.initializationFailed,
      );
      expect(hints.last?.errorText, contains('TimeZoneInitException'));
      await scheduler.dispose();
    });

    test('shows a hint and avoids scheduling when permission is denied',
        () async {
      final service = _FakeNotificationService()..enabled = false;
      final hints = <FocusSessionNotificationHintState?>[];
      final scheduler = FocusSessionNotificationScheduler(
        service: service,
        onHintChanged: hints.add,
        clock: () => DateTime.utc(2026, 12, 4, 10),
      );
      await scheduler.restore(_session());

      expect(service.scheduled, isEmpty);
      expect(
        hints.last?.issue,
        FocusSessionNotificationIssue.permissionDenied,
      );
      expect(service.cancelCount, greaterThan(0));
      await scheduler.dispose();
    });
  });
}
