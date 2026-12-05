import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focusora/features/focus/application/focus_session_controller.dart';
import 'package:focusora/features/focus/application/focus_session_notification_content.dart';
import 'package:focusora/features/focus/application/focus_session_notification_service.dart';

class _FakeNotificationService implements FocusSessionNotificationService {
  @override
  String? get initializationError => _initializationError;
  set initializationError(String? value) => _initializationError = value;
  String? _initializationError;

  bool enabled = true;
  bool shouldPrompt = false;
  bool permissionGranted = true;
  bool exactAllowed = true;
  final List<({FocusMode mode, DateTime endsAtUtc})> scheduled = [];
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
  Future<void> showCompletion({required FocusSessionState session}) async {
    completionContent.add(FocusSessionNotificationCopy.completion(session));
  }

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
  }) async {
    scheduled.add((mode: session.mode, endsAtUtc: endsAtUtc.toUtc()));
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
  group('FocusSessionNotificationScheduler', () {
    test('formats completion alerts and mode-specific UI actions', () async {
      final service = _FakeNotificationService();
      final focusComplete = _session(
        isRunning: false,
        isComplete: true,
        elapsedSeconds: 25 * 60,
      );
      await service.showCompletion(session: focusComplete);

      final focusContent = service.completionContent.single;
      expect(focusContent.title, 'Session complete');
      expect(focusContent.body, '25 min focused · +25 XP');
      expect(
        focusContent.actions.map((action) => action.label),
        ['Start 5-min break', 'New session'],
      );
      expect(
        focusContent.actions.map((action) => action.id),
        [focusSessionStartBreakActionId, focusSessionNewSessionActionId],
      );
      expect(
        focusContent.actions.every((action) => action.showsUserInterface),
        isTrue,
      );

      final breakComplete = _session(
        mode: FocusMode.shortBreak,
        isRunning: false,
        isComplete: true,
        elapsedSeconds: 5 * 60,
      );
      await service.showCompletion(session: breakComplete);
      final breakContent = service.completionContent.last;
      expect(breakContent.body, '5 min break complete.');
      expect(
        breakContent.actions.map((action) => action.label),
        ['Start focus'],
      );
      expect(breakContent.actions.single.id, focusSessionStartFocusActionId);
      expect(breakContent.actions.single.showsUserInterface, isTrue);
    });

    test('scheduled completion uses planned focus duration and actions', () async {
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


    test('formats ongoing notifications with task, note, mode duration and deadline',
        () async {
      final service = _FakeNotificationService();
      final session = _session(
        mode: FocusMode.custom,
        durationSeconds: 38 * 60,
        deadline: DateTime.utc(2026, 12, 4, 10, 50),
        taskTitle: 'Physics numericals',
        note: 'Start with question 3.',
      );

      await service.showOngoingSession(session: session);

      final content = service.ongoingContent.single;
      expect(content.title, 'Focus · 38 min');
      expect(content.body, 'Physics numericals');
      expect(content.body, isNot('Custom'));
      expect(content.subText, startsWith('Ends '));
      expect(content.subText, matches(r'^Ends \d{1,2}:\d{2} (AM|PM)$'));
    });

    test('uses a note when no task is attached and avoids Custom as title/body',
        () async {
      final service = _FakeNotificationService();
      final custom = _session(
        mode: FocusMode.custom,
        durationSeconds: 45 * 60,
        note: 'Revise integration by parts.',
      );
      await service.showOngoingSession(session: custom);

      expect(service.ongoingContent.single.title, 'Focus · 45 min');
      expect(service.ongoingContent.single.body, 'Revise integration by parts.');

      final pomodoro = _session();
      await service.showOngoingSession(session: pomodoro);
      expect(service.ongoingContent.last.title, 'Focus · 25 min');
      expect(service.ongoingContent.last.body, 'Pomodoro');
    });

    test('formats stopwatch and break notification titles correctly', () async {
      final service = _FakeNotificationService();
      final stopwatch = _session(
        mode: FocusMode.stopwatch,
        durationSeconds: 0,
        deadline: null,
      );
      await service.showOngoingSession(session: stopwatch);
      expect(service.ongoingContent.single.title, 'Stopwatch');
      expect(service.ongoingContent.single.subText, isNull);
      expect(service.ongoingContent.single.body, 'Stopwatch');

      final shortBreak = _session(mode: FocusMode.shortBreak);
      await service.showOngoingSession(session: shortBreak);
      expect(service.ongoingContent.last.title, 'Break · 5 min');
      expect(service.ongoingContent.last.body, 'Short Break');
    });

    test('refreshes ongoing copy when only the task or note changes', () async {
      final service = _FakeNotificationService();
      final scheduler = FocusSessionNotificationScheduler(
        service: service,
        onHintChanged: (_) {},
        clock: () => DateTime.utc(2026, 12, 4, 10),
      );
      final started = _session();
      await scheduler.restore(started);
      final annotated = started.copyWith(
        taskTitle: 'Chemistry revision',
        note: 'Coordination compounds',
      );
      await scheduler.onSessionChanged(previous: started, next: annotated);

      expect(service.ongoingContent, hasLength(2));
      expect(service.ongoingContent.last.body, 'Chemistry revision');
      expect(service.scheduled, hasLength(1));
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

    test('cancels scheduled alert and shows completion in foreground',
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

      final completed = _session(isRunning: false, isComplete: true);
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
));
    });

    test('uses a note when no task is attached and avoids Custom as title/body',
        () async {
      final service = _FakeNotificationService();
      final custom = _session(
        mode: FocusMode.custom,
        durationSeconds: 45 * 60,
        note: 'Revise integration by parts.',
      );
      await service.showOngoingSession(session: custom);

      expect(service.ongoingContent.single.title, 'Focus · 45 min');
      expect(service.ongoingContent.single.body, 'Revise integration by parts.');

      final pomodoro = _session();
      await service.showOngoingSession(session: pomodoro);
      expect(service.ongoingContent.last.title, 'Focus · 25 min');
      expect(service.ongoingContent.last.body, 'Pomodoro');
    });

    test('formats stopwatch and break notification titles correctly', () async {
      final service = _FakeNotificationService();
      final stopwatch = _session(
        mode: FocusMode.stopwatch,
        durationSeconds: 0,
        deadline: null,
      );
      await service.showOngoingSession(session: stopwatch);
      expect(service.ongoingContent.single.title, 'Stopwatch');
      expect(service.ongoingContent.single.subText, isNull);
      expect(service.ongoingContent.single.body, 'Stopwatch');

      final shortBreak = _session(mode: FocusMode.shortBreak);
      await service.showOngoingSession(session: shortBreak);
      expect(service.ongoingContent.last.title, 'Break · 5 min');
      expect(service.ongoingContent.last.body, 'Short Break');
    });

    test('refreshes ongoing copy when only the task or note changes', () async {
      final service = _FakeNotificationService();
      final scheduler = FocusSessionNotificationScheduler(
        service: service,
        onHintChanged: (_) {},
        clock: () => DateTime.utc(2026, 12, 4, 10),
      );
      final started = _session();
      await scheduler.restore(started);
      final annotated = started.copyWith(
        taskTitle: 'Chemistry revision',
        note: 'Coordination compounds',
      );
      await scheduler.onSessionChanged(previous: started, next: annotated);

      expect(service.ongoingContent, hasLength(2));
      expect(service.ongoingContent.last.body, 'Chemistry revision');
      expect(service.scheduled, hasLength(1));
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

      final completed = _session(isRunning: false, isComplete: true);
      await scheduler.onSessionChanged(previous: started, next: completed);

      expect(service.cancelCount, 1);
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
      expect(service.cancelCount, 1);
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
