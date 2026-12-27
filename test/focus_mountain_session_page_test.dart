import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:focusora/features/focus/application/focus_journey_controller.dart';
import 'package:focusora/features/focus/application/focus_journey_engine.dart';
import 'package:focusora/features/focus/application/focus_session_controller.dart';
import 'package:focusora/features/focus/domain/focus_journey_models.dart';
import 'package:focusora/features/focus/domain/focus_session_repository.dart';
import 'package:focusora/features/focus/presentation/focus_mountain_session_page.dart';

const _nativeSystemUi = MethodChannel(
  'com.anshumank.focusora/focus_preview_system_ui',
);
final DateTime _baseTime = DateTime.utc(2026, 12, 26, 8);

FocusJourneyState _running(FocusJourneyConfig config) {
  return FocusJourneyEngine.start(
    FocusJourneyState.initial(config),
    _baseTime,
  );
}

FocusJourneyState _paused(FocusJourneyState running, Duration elapsed) {
  return FocusJourneyEngine.pause(
    running,
    _baseTime.add(elapsed),
  );
}

FocusJourneyState _breakReady(FocusJourneyConfig config) {
  final running = _running(config);
  return FocusJourneyEngine.refresh(
    running,
    _baseTime.add(Duration(seconds: config.focusSeconds)),
  );
}

FocusJourneyState _breakRunning(FocusJourneyConfig config) {
  final ready = _breakReady(config);
  final atBreak = _baseTime.add(Duration(seconds: config.focusSeconds));
  return FocusJourneyEngine.start(ready, atBreak);
}

FocusJourneyState _breakPaused(FocusJourneyConfig config) {
  final running = _breakRunning(config);
  final atBreak = _baseTime.add(Duration(seconds: config.focusSeconds));
  return FocusJourneyEngine.pause(
    running,
    atBreak.add(const Duration(minutes: 1)),
  );
}

FocusJourneyState _summitReady(FocusJourneyConfig config) {
  var state = FocusJourneyState.initial(config);
  var cursor = _baseTime;
  for (var block = 0; block < config.rounds; block++) {
    state = FocusJourneyEngine.start(state, cursor);
    cursor = cursor.add(Duration(seconds: config.focusSeconds));
    state = FocusJourneyEngine.refresh(state, cursor);
    if (block < config.rounds - 1 && config.breakSeconds > 0) {
      state = FocusJourneyEngine.start(state, cursor);
      cursor = cursor.add(Duration(seconds: config.breakSeconds));
      state = FocusJourneyEngine.refresh(state, cursor);
    }
  }
  return state;
}

FocusJourneyState _stopwatchBreakRunning() {
  final running = _running(FocusJourneyConfig.stopwatch());
  return FocusJourneyEngine.startStopwatchBreak(
    running,
    _baseTime.add(const Duration(minutes: 25)),
  );
}

Future<void> _pumpSession(
  WidgetTester tester,
  FocusJourneyState state, {
  DateTime? now,
  Size size = const Size(1280, 720),
  InMemoryFocusSessionRepository? repository,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(_nativeSystemUi, (call) async => null);
  addTearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_nativeSystemUi, null),
  );

  final fixedNow = now ?? _baseTime;
  final sessionRepository = repository ?? InMemoryFocusSessionRepository();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        focusSessionRepositoryProvider.overrideWithValue(sessionRepository),
        initialFocusJourneySnapshotJsonProvider.overrideWithValue(
          state.toJsonString(),
        ),
        focusJourneyClockProvider.overrideWithValue(() => fixedNow),
        focusClockProvider.overrideWithValue(() => fixedNow),
      ],
      child: const MaterialApp(home: FocusMountainSessionPage()),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 40));
  expect(tester.takeException(), isNull);
}

void _expectBarCounts(
  WidgetTester tester, {
  required int focus,
  required int breaks,
}) {
  for (var index = 0; index < focus; index++) {
    expect(
      find.byKey(ValueKey<String>('focus-session-progress-focus-$index')),
      findsOneWidget,
    );
  }
  for (var index = focus; index < 8; index++) {
    expect(
      find.byKey(ValueKey<String>('focus-session-progress-focus-$index')),
      findsNothing,
    );
  }
  for (var index = 0; index < breaks; index++) {
    expect(
      find.byKey(ValueKey<String>('focus-session-progress-break-$index')),
      findsOneWidget,
    );
  }
  for (var index = breaks; index < 8; index++) {
    expect(
      find.byKey(ValueKey<String>('focus-session-progress-break-$index')),
      findsNothing,
    );
  }
}

void main() {
  group('FocusMountainSessionPage timed phases', () {
    testWidgets('Pomodoro ready state waits for Start Focus', (tester) async {
      await _pumpSession(
        tester,
        FocusJourneyState.initial(FocusJourneyConfig.pomodoro()),
      );

      expect(
        find.byKey(const ValueKey<String>('focus-session-start-focus')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey<String>('focus-session-pause')), findsNothing);
      expect(find.byKey(const ValueKey<String>('focus-session-end')), findsNothing);
      expect(find.text('25:00'), findsOneWidget);
      expect(find.text('THE VALLEY'), findsWidgets);
      expect(find.text('1180 M'), findsWidgets);
      expect(
        find.byKey(const ValueKey<String>('focus-session-info-NEXT')),
        findsOneWidget,
      );
      _expectBarCounts(tester, focus: 4, breaks: 3);
    });

    testWidgets('running and paused Pomodoro expose Pause and Resume', (tester) async {
      final running = _running(FocusJourneyConfig.pomodoro());
      final now = _baseTime.add(const Duration(seconds: 90));
      await _pumpSession(tester, running, now: now);

      expect(find.byKey(const ValueKey<String>('focus-session-pause')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('focus-session-resume')), findsNothing);
      expect(find.text('23:30'), findsOneWidget);
      final todayRichText = tester.widgetList<RichText>(
        find.descendant(
          of: find.byKey(
            const ValueKey<String>('focus-session-info-TODAY FOCUSED'),
          ),
          matching: find.byType(RichText),
        ),
      );
      expect(
        todayRichText.any(
          (item) => item.text.toPlainText().contains('1 MINUTES'),
        ),
        isTrue,
      );
      _expectBarCounts(tester, focus: 4, breaks: 3);

      final paused = _paused(running, const Duration(seconds: 90));
      await _pumpSession(tester, paused, now: now);
      expect(find.byKey(const ValueKey<String>('focus-session-resume')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('focus-session-pause')), findsNothing);
    });

    testWidgets('Pomodoro break waits for Start Break and cannot be skipped',
        (tester) async {
      final ready = _breakReady(FocusJourneyConfig.pomodoro());
      final now = _baseTime.add(
        Duration(seconds: FocusJourneyConfig.pomodoro().focusSeconds),
      );
      await _pumpSession(tester, ready, now: now);

      expect(find.text('BREAK'), findsWidgets);
      expect(
        find.byKey(const ValueKey<String>('focus-session-start-break')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey<String>('focus-session-skip-break')), findsNothing);
      expect(find.text('Skip'), findsNothing);
    });

    testWidgets('Deep Focus and Custom break states allow Skip', (tester) async {
      final deepConfig = FocusJourneyConfig.deepFocus(rounds: 2);
      final deepNow = _baseTime.add(Duration(seconds: deepConfig.focusSeconds));
      await _pumpSession(
        tester,
        _breakReady(deepConfig),
        now: deepNow,
      );
      expect(find.byKey(const ValueKey<String>('focus-session-start-break')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('focus-session-skip-break')), findsOneWidget);
      _expectBarCounts(tester, focus: 2, breaks: 1);

      final customConfig = FocusJourneyConfig.custom(
        focusMinutes: 15,
        breakMinutes: 3,
        rounds: 2,
      );
      final customNow = _baseTime.add(Duration(seconds: customConfig.focusSeconds));
      await _pumpSession(
        tester,
        _breakReady(customConfig),
        now: customNow,
      );
      expect(find.byKey(const ValueKey<String>('focus-session-skip-break')), findsOneWidget);
      _expectBarCounts(tester, focus: 2, breaks: 1);
    });

    testWidgets('running and paused breaks expose Pause and Resume', (tester) async {
      final config = FocusJourneyConfig.custom(
        focusMinutes: 15,
        breakMinutes: 5,
        rounds: 2,
      );
      final running = _breakRunning(config);
      final runningNow =
          _baseTime.add(Duration(seconds: config.focusSeconds));
      await _pumpSession(tester, running, now: runningNow);
      expect(find.text('BREAK'), findsWidgets);
      expect(find.byKey(const ValueKey<String>('focus-session-pause')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('focus-session-resume')), findsNothing);

      final paused = _breakPaused(config);
      final pausedNow = runningNow.add(const Duration(minutes: 1));
      await _pumpSession(tester, paused, now: pausedNow);
      expect(find.byKey(const ValueKey<String>('focus-session-resume')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('focus-session-pause')), findsNothing);
    });
  });

  group('FocusMountainSessionPage summit and Repeat states', () {
    testWidgets('Pomodoro Summit offers optional 15-minute break, Repeat and Done',
        (tester) async {
      final state = _summitReady(FocusJourneyConfig.pomodoro());
      await _pumpSession(tester, state);

      expect(find.text('SUMMIT'), findsOneWidget);
      expect(find.text('THE SUMMIT'), findsWidgets);
      expect(find.text('3400 M'), findsWidgets);
      expect(find.byKey(const ValueKey<String>('focus-session-start-summit-break')), findsOneWidget);
      expect(find.text('Start 15m Break'), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('focus-session-repeat')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('focus-session-done')), findsOneWidget);
      _expectBarCounts(tester, focus: 4, breaks: 3);
    });

    testWidgets('Deep Focus and Custom use their configured Summit break', (tester) async {
      final deep = _summitReady(FocusJourneyConfig.deepFocus(rounds: 2));
      await _pumpSession(tester, deep);
      expect(find.text('Start 10m Break'), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('focus-session-done')), findsOneWidget);

      final customConfig = FocusJourneyConfig.custom(
        focusMinutes: 15,
        breakMinutes: 7,
        rounds: 2,
      );
      final custom = _summitReady(customConfig);
      await _pumpSession(tester, custom);
      expect(find.text('Start 7m Break'), findsOneWidget);

      final customWithoutBreak = _summitReady(
        FocusJourneyConfig.custom(
          focusMinutes: 15,
          breakMinutes: 0,
          rounds: 1,
        ),
      );
      await _pumpSession(tester, customWithoutBreak);
      expect(find.byKey(const ValueKey<String>('focus-session-start-summit-break')), findsNothing);
      expect(find.byKey(const ValueKey<String>('focus-session-done')), findsOneWidget);
    });

  });

  group('FocusMountainSessionPage Stopwatch states', () {
    testWidgets('Stopwatch has four 25-minute focus bars and explicit Start Break',
        (tester) async {
      final running = _running(FocusJourneyConfig.stopwatch());
      final now = _baseTime.add(const Duration(minutes: 25));
      await _pumpSession(tester, running, now: now);

      expect(find.byKey(const ValueKey<String>('focus-session-pause')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('focus-session-start-break')), findsOneWidget);
      expect(find.text('FOCUS'), findsWidgets);
      _expectBarCounts(tester, focus: 4, breaks: 0);
    });

    testWidgets('Stopwatch break shows a small resting bar and Resume Focus',
        (tester) async {
      final state = _stopwatchBreakRunning();
      final now = _baseTime.add(const Duration(minutes: 26));
      await _pumpSession(tester, state, now: now);

      expect(find.text('BREAK'), findsWidgets);
      expect(find.byKey(const ValueKey<String>('focus-session-resume-focus')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('focus-session-pause')), findsOneWidget);
      expect(find.text('01:00'), findsOneWidget);
      _expectBarCounts(tester, focus: 4, breaks: 1);
    });

    testWidgets('Stopwatch break pause exposes Resume and Resume Focus',
        (tester) async {
      final running = _stopwatchBreakRunning();
      final now = _baseTime.add(const Duration(minutes: 27));
      final paused = FocusJourneyEngine.pause(running, now);
      await _pumpSession(tester, paused, now: now);

      expect(find.byKey(const ValueKey<String>('focus-session-resume')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('focus-session-resume-focus')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('focus-session-pause')), findsNothing);
      _expectBarCounts(tester, focus: 4, breaks: 1);
    });

    testWidgets('Stopwatch rolls into a new Valley climb at 100 minutes',
        (tester) async {
      final running = _running(FocusJourneyConfig.stopwatch());
      final rolloverTime = _baseTime.add(const Duration(minutes: 100));
      final nextClimb = FocusJourneyEngine.refresh(running, rolloverTime);

      expect(nextClimb.phase, FocusJourneyPhase.focusRunning);
      expect(nextClimb.climbNumber, 2);
      expect(nextClimb.climbFocusedSeconds, 0);
      expect(nextClimb.progressAt(rolloverTime), 0);
      await _pumpSession(tester, nextClimb, now: rolloverTime);

      expect(find.text('THE VALLEY'), findsWidgets);
      expect(find.text('SUMMIT'), findsNothing);
      expect(find.byKey(const ValueKey<String>('focus-session-phase-label')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('focus-session-start-focus')), findsNothing);
    });
  });

  testWidgets('real session preserves the approved transparent Focus layout',
      (tester) async {
    final running = _running(FocusJourneyConfig.pomodoro());
    final now = _baseTime.add(const Duration(seconds: 90));
    await _pumpSession(tester, running, now: now);

    for (final key in const <String>[
      'focus-session-logo-lockup',
      'focus-session-logo-symbol',
      'focus-session-logo-wordmark',
      'focus-session-logo-tagline',
      'focus-session-phase-label',
      'focus-session-timer-layout',
      'focus-session-timer',
      'focus-session-progress-bar',
      'focus-session-bottom-controls',
      'focus-session-quote',
      'focus-session-history-button',
      'focus-session-note-button',
      'focus-session-summit-peak-dot',
      'focus-session-summit-label',
    ]) {
      expect(find.byKey(ValueKey<String>(key)), findsOneWidget, reason: key);
    }

    expect(find.text('23:30'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('focus-session-info-panel')), findsNothing);
    expect(find.textContaining('CLIMB'), findsNothing);
    expect(find.text('FOCUS  •  BREAK'), findsNothing);
    expect(find.text('RISE  •  FOCUS  •  ELEVATE'), findsNothing);

    final timer = tester.widget<Text>(
      find.byKey(const ValueKey<String>('focus-session-timer')),
    );
    expect(timer.style?.fontWeight, FontWeight.w400);
    expect(timer.style?.shadows, isNotEmpty);

    final pause = tester.widget<OutlinedButton>(
      find.byKey(const ValueKey<String>('focus-session-pause')),
    );
    final end = tester.widget<OutlinedButton>(
      find.byKey(const ValueKey<String>('focus-session-end')),
    );
    expect(pause.style?.shape?.resolve(<WidgetState>{}), isA<StadiumBorder>());
    expect(end.style?.shape?.resolve(<WidgetState>{}), isA<StadiumBorder>());
    expect(pause.style?.side?.resolve(<WidgetState>{})?.width, 1);
    expect(end.style?.side?.resolve(<WidgetState>{})?.width, 1);

    final endRect = tester.getRect(
      find.byKey(const ValueKey<String>('focus-session-end')),
    );
    final quoteRect = tester.getRect(
      find.byKey(const ValueKey<String>('focus-session-quote')),
    );
    expect(quoteRect.left, greaterThan(endRect.right));
    expect(quoteRect.center.dy, closeTo(endRect.center.dy, 8));
    expect(tester.takeException(), isNull);
  });

  testWidgets('focus and break segments share one interleaved progress row',
      (tester) async {
    await _pumpSession(
      tester,
      FocusJourneyState.initial(FocusJourneyConfig.pomodoro()),
    );

    final rowFinder = find.byKey(
      const ValueKey<String>('focus-session-progress-row'),
    );
    expect(rowFinder, findsOneWidget);
    expect(
      find.ancestor(
        of: find.byKey(
          const ValueKey<String>('focus-session-progress-focus-0'),
        ),
        matching: rowFinder,
      ),
      findsOneWidget,
    );

    final expectedOrder = <String>[
      'focus-session-progress-focus-0',
      'focus-session-progress-break-0',
      'focus-session-progress-focus-1',
      'focus-session-progress-break-1',
      'focus-session-progress-focus-2',
      'focus-session-progress-break-2',
      'focus-session-progress-focus-3',
    ];
    final centers = <double>[];
    for (final key in expectedOrder) {
      final segment = find.byKey(ValueKey<String>(key));
      expect(segment, findsOneWidget, reason: key);
      expect(
        find.ancestor(of: segment, matching: rowFinder),
        findsOneWidget,
        reason: '$key must be a direct part of the single progress row',
      );
      centers.add(tester.getCenter(segment).dx);
    }
    for (var index = 0; index < centers.length - 1; index++) {
      expect(
        centers[index],
        lessThan(centers[index + 1]),
        reason: 'Progress segments must remain interleaved in path order.',
      );
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('session fits a short landscape viewport without layout errors',
      (tester) async {
    await _pumpSession(
      tester,
      FocusJourneyState.initial(FocusJourneyConfig.pomodoro()),
      size: const Size(800, 360),
    );
    expect(find.byKey(const ValueKey<String>('focus-session-left-content')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('focus-session-bottom-controls')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('focus-session-logo-lockup')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('focus-session-progress-row')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
