import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

final focusClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

enum FocusMode { pomodoro, deepFocus, custom, stopwatch }

extension FocusModeLabel on FocusMode {
  String get label => switch (this) {
        FocusMode.pomodoro => 'Pomodoro',
        FocusMode.deepFocus => 'Deep Focus',
        FocusMode.custom => 'Custom',
        FocusMode.stopwatch => 'Stopwatch',
      };

  int get defaultDurationSeconds => switch (this) {
        FocusMode.pomodoro => 25 * 60,
        FocusMode.deepFocus => 50 * 60,
        FocusMode.custom => 45 * 60,
        FocusMode.stopwatch => 0,
      };

  bool get isCountdown => this != FocusMode.stopwatch;
}

class FocusSessionState {
  const FocusSessionState({
    required this.mode,
    required this.durationSeconds,
    required this.remainingSeconds,
    required this.elapsedSeconds,
    required this.isRunning,
    required this.isComplete,
  });

  factory FocusSessionState.forMode(FocusMode mode) {
    final duration = mode.defaultDurationSeconds;
    return FocusSessionState(
      mode: mode,
      durationSeconds: duration,
      remainingSeconds: duration,
      elapsedSeconds: 0,
      isRunning: false,
      isComplete: false,
    );
  }

  final FocusMode mode;
  final int durationSeconds;
  final int remainingSeconds;
  final int elapsedSeconds;
  final bool isRunning;
  final bool isComplete;

  FocusSessionState copyWith({
    FocusMode? mode,
    int? durationSeconds,
    int? remainingSeconds,
    int? elapsedSeconds,
    bool? isRunning,
    bool? isComplete,
  }) {
    return FocusSessionState(
      mode: mode ?? this.mode,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      remainingSeconds: remainingSeconds ?? this.remainingSeconds,
      elapsedSeconds: elapsedSeconds ?? this.elapsedSeconds,
      isRunning: isRunning ?? this.isRunning,
      isComplete: isComplete ?? this.isComplete,
    );
  }
}

final focusSessionProvider =
    NotifierProvider<FocusSessionController, FocusSessionState>(
  FocusSessionController.new,
);

class FocusSessionController extends Notifier<FocusSessionState> {
  Timer? _ticker;
  DateTime? _countdownEndsAt;
  DateTime? _stopwatchStartedAt;

  @override
  FocusSessionState build() {
    ref.onDispose(_cancelTicker);
    return FocusSessionState.forMode(FocusMode.pomodoro);
  }

  void selectMode(FocusMode mode) {
    if (state.isRunning) return;
    _cancelTicker();
    _countdownEndsAt = null;
    _stopwatchStartedAt = null;
    state = FocusSessionState.forMode(mode);
  }

  void setCustomDuration(int minutes) {
    if (state.isRunning || minutes < 1 || minutes > 180) return;
    _cancelTicker();
    _countdownEndsAt = null;
    _stopwatchStartedAt = null;
    final seconds = minutes * 60;
    state = FocusSessionState(
      mode: FocusMode.custom,
      durationSeconds: seconds,
      remainingSeconds: seconds,
      elapsedSeconds: 0,
      isRunning: false,
      isComplete: false,
    );
  }

  void start() {
    if (state.isRunning) return;
    if (state.mode.isCountdown) {
      if (state.remainingSeconds <= 0) {
        state = state.copyWith(
          remainingSeconds: state.durationSeconds,
          elapsedSeconds: 0,
          isComplete: false,
        );
      }
      _countdownEndsAt = _now().add(
        Duration(seconds: state.remainingSeconds),
      );
    } else {
      _stopwatchStartedAt = _now().subtract(
        Duration(seconds: state.elapsedSeconds),
      );
    }
    state = state.copyWith(isRunning: true, isComplete: false);
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void pause() {
    if (!state.isRunning) return;
    _tick();
    if (!state.isRunning) return;
    _cancelTicker();
    _countdownEndsAt = null;
    _stopwatchStartedAt = null;
    state = state.copyWith(isRunning: false);
  }

  void reset() {
    _cancelTicker();
    _countdownEndsAt = null;
    _stopwatchStartedAt = null;
    state = FocusSessionState.forMode(state.mode).copyWith(
      durationSeconds: state.durationSeconds,
      remainingSeconds: state.durationSeconds,
    );
  }

  DateTime _now() => ref.read(focusClockProvider)();

  void _tick() {
    if (!state.isRunning) return;
    if (!state.mode.isCountdown) {
      final startedAt = _stopwatchStartedAt;
      if (startedAt == null) return;
      state = state.copyWith(
        elapsedSeconds: _now().difference(startedAt).inSeconds,
      );
      return;
    }

    final endAt = _countdownEndsAt;
    if (endAt == null) return;
    final remaining = endAt.difference(_now()).inSeconds;
    if (remaining <= 0) {
      _cancelTicker();
      _countdownEndsAt = null;
      state = state.copyWith(
        remainingSeconds: 0,
        elapsedSeconds: state.durationSeconds,
        isRunning: false,
        isComplete: true,
      );
      return;
    }
    state = state.copyWith(
      remainingSeconds: remaining,
      elapsedSeconds: state.durationSeconds - remaining,
    );
  }

  void _cancelTicker() {
    _ticker?.cancel();
    _ticker = null;
  }
}
