import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focusora/features/focus/application/focus_session_controller.dart';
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

  @override
  Future<void> initialize() async {}

  @override
  void setNotificationTapHandler(void Function(String? actionId)? handler) {
    tapHandler = handler;
  }

  @override
  Future<void> showOngoingSession({required FocusSessionState session}) async {
    ongoingPosts.add(session);
  }

  @override
  Future<void> showPausedSession({required FocusSessionState session}) async {
    pausedPosts.add(session);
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
    required FocusMode mode,
    required DateTime endsAtUtc,
  }) async {
    scheduled.add((mode: mode, endsAtUtc: endsAtUtc.toUtc()));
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
}) {
  return FocusSessionState(
    mode: mode,
    durationSeconds: mode.defaultDurationSeconds,
    remainingSeconds: mode.defaultDurationSeconds,
    elapsedSeconds: 0,
    isRunning: isRunning,
    isComplete: isComplete,
    sessionStartedAtUtc: DateTime.utc(2026, 12, 4, 10),
    countdownEndsAtUtc: deadline ?? DateTime.utc(2026, 12, 4, 10, 25),
  );
}

void main() {
  group('FocusSessionNotificationScheduler', () {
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
