import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:focusora/features/focus/application/focus_journey_controller.dart';
import 'package:focusora/features/focus/application/focus_session_controller.dart';
import 'package:focusora/features/focus/application/focus_session_notification_service.dart';
import 'package:focusora/features/focus/domain/focus_journey_models.dart';
import 'package:focusora/features/focus/domain/focus_session_repository.dart';
import 'package:focusora/features/focus/presentation/focus_mountain_session_page.dart';

const _nativeSystemUi = MethodChannel(
  'com.anshumank.focusora/focus_preview_system_ui',
);

Future<ProviderContainer> _pumpJourneySetup(
  WidgetTester tester, {
  required FocusJourneyConfig config,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(1280, 720);
  addTearDown(tester.view.reset);

  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(_nativeSystemUi, (call) async => null);
  addTearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_nativeSystemUi, null),
  );

  var now = DateTime.utc(2026, 12, 31, 10);
  final container = ProviderContainer(
    overrides: [
      focusSessionRepositoryProvider.overrideWithValue(
        InMemoryFocusSessionRepository(),
      ),
      initialFocusJourneySnapshotJsonProvider.overrideWithValue(
        FocusJourneyState.initial(config).toJsonString(),
      ),
      focusJourneyClockProvider.overrideWith((ref) => () => now),
      focusClockProvider.overrideWith((ref) => () => now),
      focusSessionNotificationServiceProvider.overrideWithValue(
        NoopFocusSessionNotificationService(),
      ),
    ],
  );

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(home: FocusMountainSessionPage()),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 40));
  expect(tester.takeException(), isNull);

  // The caller advances both clocks through the provider overrides.
  _testClocks[container] = (value) => now = value;
  return container;
}

final Map<ProviderContainer, void Function(DateTime)> _testClocks = {};

Future<void> _pumpAsync(WidgetTester tester) async {
  // Start handlers await repository and notification-service futures. A few
  // bounded frames flush those futures without waiting on the pulsing artwork.
  for (var frame = 0; frame < 6; frame++) {
    await tester.pump(const Duration(milliseconds: 20));
  }
}

void _advanceClock(ProviderContainer container, DateTime value) {
  final setClock = _testClocks[container];
  if (setClock == null) throw StateError('Test clock was not registered.');
  setClock(value);
}

Future<void> _startFocus(WidgetTester tester) async {
  await tester.tap(
    find.byKey(const ValueKey<String>('focus-session-start-focus')),
  );
  await _pumpAsync(tester);
}

Future<void> _startBreak(WidgetTester tester) async {
  await tester.tap(
    find.byKey(const ValueKey<String>('focus-session-start-break')),
  );
  await _pumpAsync(tester);
}

Future<void> _cleanupJourneyTest(
  WidgetTester tester,
  ProviderContainer container,
) async {
  // Start creates real periodic ticker timers in both controllers. Explicitly
  // pause/reset them before the widget-test binding checks for leaked timers.
  await container.read(focusJourneyProvider.notifier).pause();
  await container.read(focusSessionProvider.notifier).reset();
  await tester.pump();
  await tester.pumpWidget(const SizedBox.shrink());
  container.dispose();
  _testClocks.remove(container);
}

void main() {
  testWidgets(
    'Pomodoro setup, Start, expiry and explicit Start Break stay in Pomodoro',
    (tester) async {
      final config = FocusJourneyConfig.pomodoro(
        focusMinutes: 1,
        breakMinutes: 1,
      );
      final container = await _pumpJourneySetup(tester, config: config);
      final startedAt = DateTime.utc(2026, 12, 31, 10);

      expect(
        container.read(focusJourneyProvider).phase,
        FocusJourneyPhase.focusReady,
      );
      expect(
        find.byKey(const ValueKey<String>('focus-session-start-focus')),
        findsOneWidget,
      );

      await _startFocus(tester);
      expect(
        container.read(focusJourneyProvider).phase,
        FocusJourneyPhase.focusRunning,
      );
      expect(container.read(focusJourneyProvider).isRunning, isTrue);
      expect(container.read(focusSessionProvider).mode, FocusMode.pomodoro);

      _advanceClock(
        container,
        startedAt.add(Duration(seconds: config.focusSeconds)),
      );
      await container.read(focusJourneyProvider.notifier).refresh();
      await tester.pump();

      expect(
        container.read(focusJourneyProvider).phase,
        FocusJourneyPhase.breakReady,
      );
      expect(container.read(focusJourneyProvider).isRunning, isFalse);
      expect(
        find.byKey(const ValueKey<String>('focus-session-start-break')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('focus-session-skip-break')),
        findsNothing,
      );
      await container.read(focusJourneyProvider.notifier).skipBreak();
      expect(
        container.read(focusJourneyProvider).phase,
        FocusJourneyPhase.breakReady,
      );

      await _startBreak(tester);
      expect(
        container.read(focusJourneyProvider).phase,
        FocusJourneyPhase.breakRunning,
      );
      expect(container.read(focusJourneyProvider).isRunning, isTrue);
      expect(container.read(focusSessionProvider).mode, FocusMode.shortBreak);
      expect(tester.takeException(), isNull);
      await _cleanupJourneyTest(tester, container);
    },
  );

  testWidgets(
    'Deep Focus two rounds: setup, Start, expiry, Start Break and round two',
    (tester) async {
      final config = FocusJourneyConfig.deepFocus(rounds: 2);
      final container = await _pumpJourneySetup(tester, config: config);
      addTearDown(() => _testClocks.remove(container));
      final startedAt = DateTime.utc(2026, 12, 31, 10);

      await _startFocus(tester);
      expect(
        container.read(focusJourneyProvider).phase,
        FocusJourneyPhase.focusRunning,
      );
      expect(container.read(focusSessionProvider).mode, FocusMode.deepFocus);

      final firstFocusEndedAt =
          startedAt.add(Duration(seconds: config.focusSeconds));
      _advanceClock(container, firstFocusEndedAt);
      await container.read(focusJourneyProvider.notifier).refresh();
      await tester.pump();

      final firstBreakReady = container.read(focusJourneyProvider);
      expect(firstBreakReady.phase, FocusJourneyPhase.breakReady);
      expect(firstBreakReady.isRunning, isFalse);
      expect(firstBreakReady.completedFocusBlocks, 1);
      expect(firstBreakReady.focusRound, 2);
      expect(
        find.byKey(const ValueKey<String>('focus-session-start-break')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('focus-session-skip-break')),
        findsOneWidget,
      );

      await _startBreak(tester);
      expect(
        container.read(focusJourneyProvider).phase,
        FocusJourneyPhase.breakRunning,
      );
      expect(container.read(focusSessionProvider).mode, FocusMode.shortBreak);

      final secondFocusReadyAt = firstFocusEndedAt.add(
        Duration(seconds: config.breakSeconds),
      );
      _advanceClock(container, secondFocusReadyAt);
      await container.read(focusJourneyProvider.notifier).refresh();
      await tester.pump();
      expect(
        container.read(focusJourneyProvider).phase,
        FocusJourneyPhase.focusReady,
      );
      expect(container.read(focusJourneyProvider).isRunning, isFalse);

      await _startFocus(tester);
      expect(
        container.read(focusJourneyProvider).phase,
        FocusJourneyPhase.focusRunning,
      );
      expect(container.read(focusJourneyProvider).focusRound, 2);

      _advanceClock(
        container,
        secondFocusReadyAt.add(Duration(seconds: config.focusSeconds)),
      );
      await container.read(focusJourneyProvider.notifier).refresh();
      await tester.pump();
      expect(
        container.read(focusJourneyProvider).phase,
        FocusJourneyPhase.summitReady,
      );
      expect(container.read(focusJourneyProvider).isRunning, isFalse);
      expect(tester.takeException(), isNull);
      await _cleanupJourneyTest(tester, container);
    },
  );

  testWidgets(
    'Custom setup, Start, expiry and explicit Start Break preserve Custom',
    (tester) async {
      final config = FocusJourneyConfig.custom(
        focusMinutes: 1,
        breakMinutes: 1,
        rounds: 2,
      );
      final container = await _pumpJourneySetup(tester, config: config);
      addTearDown(() => _testClocks.remove(container));
      final startedAt = DateTime.utc(2026, 12, 31, 10);

      await _startFocus(tester);
      expect(
        container.read(focusJourneyProvider).phase,
        FocusJourneyPhase.focusRunning,
      );
      expect(container.read(focusSessionProvider).mode, FocusMode.custom);

      _advanceClock(
        container,
        startedAt.add(Duration(seconds: config.focusSeconds)),
      );
      await container.read(focusJourneyProvider.notifier).refresh();
      await tester.pump();

      expect(
        container.read(focusJourneyProvider).phase,
        FocusJourneyPhase.breakReady,
      );
      expect(container.read(focusJourneyProvider).isRunning, isFalse);
      expect(
        find.byKey(const ValueKey<String>('focus-session-start-break')),
        findsOneWidget,
      );

      await _startBreak(tester);
      expect(
        container.read(focusJourneyProvider).phase,
        FocusJourneyPhase.breakRunning,
      );
      expect(container.read(focusSessionProvider).mode, FocusMode.shortBreak);
      expect(tester.takeException(), isNull);
      await _cleanupJourneyTest(tester, container);
    },
  );
}
