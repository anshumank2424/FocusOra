import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart' as sqflite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:focusora/features/focus/application/focus_journey_controller.dart';
import 'package:focusora/features/focus/application/focus_journey_engine.dart';
import 'package:focusora/features/focus/application/focus_session_controller.dart';
import 'package:focusora/features/focus/application/focus_session_notification_content.dart';
import 'package:focusora/features/focus/data/flutter_local_focus_session_notification_service.dart';
import 'package:focusora/features/focus/data/sqlite_focus_session_repository.dart';
import 'package:focusora/features/focus/domain/focus_journey_models.dart';
import 'package:focusora/features/focus/domain/focus_session_models.dart';
import 'package:focusora/features/focus/domain/focus_session_repository.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    sqflite.databaseFactory = databaseFactoryFfi;
  });

  test('notification actions leave the shared database open and UI can adopt them',
      () async {
    final directory = await Directory.systemTemp.createTemp('focusora_sync_');
    final path = p.join(directory.path, 'focusora.db');
    final appRepository = await SqliteFocusSessionRepository.open(
      databasePathOverride: path,
    );
    addTearDown(() async {
      await appRepository.close();
      await directory.delete(recursive: true);
    });

    final started = DateTime.utc(2026, 12, 1, 9);
    var now = started;
    final journey = FocusJourneyEngine.start(
      FocusJourneyState.initial(FocusJourneyConfig.pomodoro()), started,
    );
    final snapshot = FocusSessionSnapshot(
      mode: FocusMode.pomodoro,
      durationSeconds: 1500,
      remainingSeconds: 1500,
      elapsedSeconds: 0,
      isRunning: true,
      sessionStartedAtUtc: started,
      runStartedAtUtc: started,
      countdownEndsAtUtc: started.add(const Duration(minutes: 25)),
    );
    await appRepository.saveActiveSnapshot(snapshot);
    await appRepository.saveActiveJourneySnapshotJson(journey.toJsonString());
    await expectLater(
      appRepository.commitNotificationAction(
        expected: snapshot,
        completed: FocusSessionRecord(
          mode: FocusMode.pomodoro,
          startedAtUtc: started,
          completedAtUtc: started,
          durationSeconds: 0,
          targetDurationSeconds: 1500,
        ),
        updateJourney: (_) => throw StateError('simulated failure'),
      ),
      throwsStateError,
    );
    expect((await appRepository.getActiveSnapshot())?.isRunning, isTrue);
    expect(await appRepository.getRecentSessions(), isEmpty);
    final container = ProviderContainer(overrides: [
      focusSessionRepositoryProvider.overrideWithValue(appRepository),
      initialFocusSessionSnapshotProvider.overrideWithValue(snapshot),
      initialFocusJourneySnapshotJsonProvider.overrideWithValue(journey.toJsonString()),
      focusClockProvider.overrideWithValue(() => now),
      focusJourneyClockProvider.overrideWithValue(() => now),
    ]);
    addTearDown(container.dispose);
    final session = container.read(focusSessionProvider.notifier);
    final journeyController = container.read(focusJourneyProvider.notifier);

    Future<void> send(String action) => handleFocusOraNotificationActionInBackground(
        actionId: action,
        payload: 'focusora-session-start:${started.millisecondsSinceEpoch}',
        openRepository: () => SqliteFocusSessionRepository.open(databasePathOverride: path),
        createNotifications: _TestNotifications.new,
        clock: () => now,
      );

    Future<void> act(String action) async {
      await send(action);
      // Reading through the original handle catches accidental shared closes.
      await appRepository.getActiveSnapshot();
      await journeyController.syncFromRepository();
      await session.syncFromRepository();
    }

    now = started.add(const Duration(minutes: 5));
    await act(focusSessionPauseActionId);
    expect(container.read(focusSessionProvider).isRunning, isFalse);
    expect(container.read(focusJourneyProvider).phase, FocusJourneyPhase.focusPaused);
    expect(container.read(focusSessionProvider).elapsedSeconds, 300);

    now = now.add(const Duration(minutes: 2));
    await act(focusSessionResumeActionId);
    expect(container.read(focusSessionProvider).isRunning, isTrue);
    expect(container.read(focusJourneyProvider).phase, FocusJourneyPhase.focusRunning);

    now = now.add(const Duration(minutes: 1));
    await Future.wait([
      send(focusSessionStopActionId),
      send(focusSessionStopActionId),
    ]);
    await journeyController.syncFromRepository();
    await session.syncFromRepository();
    await act(focusSessionStopActionId);
    expect(container.read(focusSessionProvider).isComplete, isTrue);
    expect(container.read(focusJourneyProvider).phase, FocusJourneyPhase.ended);
    final records = await appRepository.getRecentSessions();
    expect(records, hasLength(1));
    expect(records.single.durationSeconds, 360);
  });
}

class _TestNotifications extends FlutterLocalFocusSessionNotificationService {
  @override
  Future<void> initialize() async {}
  @override
  Future<void> cancelActionNotifications() async {}
  @override
  Future<void> postRunningSession(FocusSessionState session) async {}
  @override
  Future<void> postPausedSession(FocusSessionState session) async {}
  @override
  Future<void> postCompletedSession(FocusSessionState session) async {}
  @override
  Future<void> scheduleActionEndAlert(FocusSessionState session) async {}
}
