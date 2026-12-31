import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:focusora/features/focus/application/focus_journey_controller.dart';
import 'package:focusora/features/focus/application/focus_journey_engine.dart';
import 'package:focusora/features/focus/application/focus_session_controller.dart';
import 'package:focusora/features/focus/domain/focus_journey_models.dart';
import 'package:focusora/features/focus/domain/focus_session_models.dart';
import 'package:focusora/features/focus/domain/focus_session_repository.dart';
import 'package:focusora/features/focus/presentation/focus_mountain_session_page.dart';

const _nativeSystemUi = MethodChannel(
  'com.anshumank.focusora/focus_preview_system_ui',
);

void main() {
  testWidgets(
    'an earlier legacy countdown deadline cannot end a live journey',
    (tester) async {
      var now = DateTime.utc(2026, 12, 31, 8);
      final config = FocusJourneyConfig.custom(
        focusMinutes: 2,
        breakMinutes: 1,
        rounds: 2,
      );
      final runningJourney = FocusJourneyEngine.start(
        FocusJourneyState.initial(config),
        now,
      );
      final legacySnapshot = FocusSessionSnapshot(
        mode: FocusMode.custom,
        durationSeconds: 2 * 60,
        remainingSeconds: 60,
        elapsedSeconds: 60,
        isRunning: true,
        sessionStartedAtUtc: now,
        runStartedAtUtc: now,
        countdownEndsAtUtc: now.add(const Duration(minutes: 1)),
      );
      final repository = InMemoryFocusSessionRepository();
      final container = ProviderContainer(
        overrides: [
          focusSessionRepositoryProvider.overrideWithValue(repository),
          initialFocusJourneySnapshotJsonProvider.overrideWithValue(
            runningJourney.toJsonString(),
          ),
          initialFocusSessionSnapshotProvider.overrideWithValue(
            legacySnapshot,
          ),
          focusJourneyClockProvider.overrideWith((ref) => () => now),
          focusClockProvider.overrideWith((ref) => () => now),
        ],
      );

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(_nativeSystemUi, (call) async => null);
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(_nativeSystemUi, null),
      );

      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1280, 720);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: FocusMountainSessionPage()),
        ),
      );
      await tester.pump();

      expect(
        container.read(focusJourneyProvider).phase,
        FocusJourneyPhase.focusRunning,
      );

      // The legacy countdown expires one minute before the authoritative
      // two-minute journey deadline.
      now = now.add(const Duration(minutes: 1, seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      await tester.pump();

      expect(container.read(focusSessionProvider).isComplete, isTrue);
      expect(
        container.read(focusJourneyProvider).phase,
        FocusJourneyPhase.focusRunning,
      );
      expect(container.read(focusJourneyProvider).isRunning, isTrue);
      expect(
        container.read(focusJourneyProvider).phaseDeadlineAtUtc,
        DateTime.utc(2026, 12, 31, 8).add(const Duration(minutes: 2)),
      );
      expect(tester.takeException(), isNull);

      // Stop both timestamp-driven tickers before Flutter checks for leaked
      // periodic timers at the end of this widget test.
      await container.read(focusJourneyProvider.notifier).pause();
      await container.read(focusSessionProvider.notifier).reset();
      await tester.pumpWidget(const SizedBox.shrink());
      container.dispose();
    },
  );
}
