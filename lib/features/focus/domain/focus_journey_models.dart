import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

enum FocusJourneyMode { pomodoro, deepFocus, custom, stopwatch }

enum FocusJourneyPhase {
  focusReady,
  focusRunning,
  focusPaused,
  breakReady,
  breakRunning,
  breakPaused,
  summitReady,
  ended,
}

enum FocusJourneyBarState { upcoming, active, completed, skipped }

@immutable
class FocusJourneyConfig {
  const FocusJourneyConfig._({
    required this.mode,
    required this.focusMinutes,
    required this.breakMinutes,
    required this.rounds,
  });

  factory FocusJourneyConfig.pomodoro({
    int focusMinutes = 25,
    int breakMinutes = 5,
  }) {
    if (focusMinutes < 1 || focusMinutes > 180) {
      throw ArgumentError.value(
        focusMinutes,
        'focusMinutes',
        'Must be between 1 and 180.',
      );
    }
    if (breakMinutes < 0 || breakMinutes > 60) {
      throw ArgumentError.value(
        breakMinutes,
        'breakMinutes',
        'Must be between 0 and 60.',
      );
    }
    return FocusJourneyConfig._(
      mode: FocusJourneyMode.pomodoro,
      focusMinutes: focusMinutes,
      breakMinutes: breakMinutes,
      rounds: 4,
    );
  }

  factory FocusJourneyConfig.deepFocus({int rounds = 1}) {
    if (rounds < 1 || rounds > 4) {
      throw ArgumentError.value(rounds, 'rounds', 'Must be between 1 and 4.');
    }
    return FocusJourneyConfig._(
      mode: FocusJourneyMode.deepFocus,
      focusMinutes: 50,
      breakMinutes: 10,
      rounds: rounds,
    );
  }

  factory FocusJourneyConfig.custom({
    required int focusMinutes,
    required int breakMinutes,
    required int rounds,
  }) {
    if (focusMinutes < 1 || focusMinutes > 180) {
      throw ArgumentError.value(
        focusMinutes,
        'focusMinutes',
        'Must be between 1 and 180.',
      );
    }
    if (breakMinutes < 0 || breakMinutes > 60) {
      throw ArgumentError.value(
        breakMinutes,
        'breakMinutes',
        'Must be between 0 and 60.',
      );
    }
    if (rounds < 1 || rounds > 8) {
      throw ArgumentError.value(rounds, 'rounds', 'Must be between 1 and 8.');
    }
    return FocusJourneyConfig._(
      mode: FocusJourneyMode.custom,
      focusMinutes: focusMinutes,
      breakMinutes: breakMinutes,
      rounds: rounds,
    );
  }

  factory FocusJourneyConfig.stopwatch() => const FocusJourneyConfig._(
        mode: FocusJourneyMode.stopwatch,
        focusMinutes: 0,
        breakMinutes: 0,
        rounds: 1,
      );

  factory FocusJourneyConfig.fromJson(Map<String, dynamic> json) {
    final mode = FocusJourneyMode.values.byName(json['mode'] as String);
    final focusMinutes = json['focusMinutes'] as int;
    final breakMinutes = json['breakMinutes'] as int;
    final rounds = json['rounds'] as int;
    return switch (mode) {
      FocusJourneyMode.pomodoro => FocusJourneyConfig.pomodoro(
          focusMinutes: focusMinutes,
          breakMinutes: breakMinutes,
        ),
      FocusJourneyMode.deepFocus =>
        FocusJourneyConfig.deepFocus(rounds: rounds),
      FocusJourneyMode.custom => FocusJourneyConfig.custom(
          focusMinutes: focusMinutes,
          breakMinutes: breakMinutes,
          rounds: rounds,
        ),
      FocusJourneyMode.stopwatch => FocusJourneyConfig.stopwatch(),
    };
  }

  final FocusJourneyMode mode;
  final int focusMinutes;
  final int breakMinutes;
  final int rounds;

  bool get isStopwatch => mode == FocusJourneyMode.stopwatch;
  bool get canSkipRegularBreak =>
      mode == FocusJourneyMode.deepFocus || mode == FocusJourneyMode.custom;

  int get focusSeconds => focusMinutes * 60;
  int get breakSeconds => breakMinutes * 60;
  int get totalFocusSeconds =>
      isStopwatch ? 100 * 60 : focusSeconds * rounds;

  /// The post-summit break is optional and is never started automatically.
  int get summitBreakMinutes => switch (mode) {
        FocusJourneyMode.pomodoro => 15,
        FocusJourneyMode.deepFocus => 10,
        FocusJourneyMode.custom => breakMinutes,
        FocusJourneyMode.stopwatch => 0,
      };

  Map<String, Object?> toJson() => <String, Object?>{
        'mode': mode.name,
        'focusMinutes': focusMinutes,
        'breakMinutes': breakMinutes,
        'rounds': rounds,
      };
}

@immutable
class FocusJourneyCheckpoint {
  const FocusJourneyCheckpoint({
    required this.index,
    required this.name,
    required this.progress,
    required this.completed,
  });

  final int index;
  final String name;
  final double progress;
  final bool completed;
}

@immutable
class FocusJourneyState {
  const FocusJourneyState({
    required this.config,
    required this.phase,
    required this.focusRound,
    required this.completedFocusBlocks,
    required this.completedBreaks,
    required this.skippedBreaks,
    required this.totalFocusedSeconds,
    required this.climbFocusedSeconds,
    required this.totalBreakSeconds,
    required this.phaseElapsedSeconds,
    required this.breakStatuses,
    this.sessionStartedAtUtc,
    this.phaseStartedAtUtc,
    this.phaseDeadlineAtUtc,
    this.climbNumber = 1,
    this.isSummitBreak = false,
    this.tickVersion = 0,
    this.persistenceError,
  });

  factory FocusJourneyState.initial(FocusJourneyConfig config) {
    final normalBreakCount =
        config.isStopwatch || config.breakSeconds == 0
            ? 0
            : math.max(0, config.rounds - 1).toInt();
    return FocusJourneyState(
      config: config,
      phase: FocusJourneyPhase.focusReady,
      focusRound: 1,
      completedFocusBlocks: 0,
      completedBreaks: 0,
      skippedBreaks: 0,
      totalFocusedSeconds: 0,
      climbFocusedSeconds: 0,
      totalBreakSeconds: 0,
      phaseElapsedSeconds: 0,
      breakStatuses: List<FocusJourneyBarState>.unmodifiable(
        List<FocusJourneyBarState>.filled(
          normalBreakCount,
          FocusJourneyBarState.upcoming,
        ),
      ),
    );
  }

  factory FocusJourneyState.fromJsonString(String value) {
    return FocusJourneyState.fromJson(
      jsonDecode(value) as Map<String, dynamic>,
    );
  }

  factory FocusJourneyState.fromJson(Map<String, dynamic> json) {
    DateTime? readDate(String key) {
      final value = json[key] as String?;
      return value == null ? null : DateTime.parse(value).toUtc();
    }

    final statuses = (json['breakStatuses'] as List<dynamic>? ?? const [])
        .map(
          (value) => FocusJourneyBarState.values.byName(value as String),
        )
        .toList(growable: false);

    return FocusJourneyState(
      config: FocusJourneyConfig.fromJson(
        json['config'] as Map<String, dynamic>,
      ),
      phase: FocusJourneyPhase.values.byName(json['phase'] as String),
      focusRound: json['focusRound'] as int? ?? 1,
      completedFocusBlocks: json['completedFocusBlocks'] as int? ?? 0,
      completedBreaks: json['completedBreaks'] as int? ?? 0,
      skippedBreaks: json['skippedBreaks'] as int? ?? 0,
      totalFocusedSeconds: json['totalFocusedSeconds'] as int? ?? 0,
      climbFocusedSeconds: json['climbFocusedSeconds'] as int? ?? 0,
      totalBreakSeconds: json['totalBreakSeconds'] as int? ?? 0,
      phaseElapsedSeconds: json['phaseElapsedSeconds'] as int? ?? 0,
      breakStatuses: List<FocusJourneyBarState>.unmodifiable(statuses),
      sessionStartedAtUtc: readDate('sessionStartedAtUtc'),
      phaseStartedAtUtc: readDate('phaseStartedAtUtc'),
      phaseDeadlineAtUtc: readDate('phaseDeadlineAtUtc'),
      climbNumber: json['climbNumber'] as int? ?? 1,
      isSummitBreak: json['isSummitBreak'] as bool? ?? false,
    );
  }

  final FocusJourneyConfig config;
  final FocusJourneyPhase phase;
  final int focusRound;
  final int completedFocusBlocks;
  final int completedBreaks;
  final int skippedBreaks;

  /// All focus seconds in this configured journey, including repeated climbs.
  final int totalFocusedSeconds;

  /// Focus seconds on the current Valley-to-Summit climb.
  final int climbFocusedSeconds;
  final int totalBreakSeconds;

  /// Elapsed seconds at the last persisted transition. Active time is added
  /// from phaseStartedAtUtc so process death does not lose elapsed time.
  final int phaseElapsedSeconds;
  final List<FocusJourneyBarState> breakStatuses;
  final DateTime? sessionStartedAtUtc;
  final DateTime? phaseStartedAtUtc;
  final DateTime? phaseDeadlineAtUtc;
  final int climbNumber;
  final bool isSummitBreak;

  /// Ephemeral UI tick; deliberately excluded from persisted JSON.
  final int tickVersion;
  final String? persistenceError;

  bool get isRunning =>
      phase == FocusJourneyPhase.focusRunning ||
      phase == FocusJourneyPhase.breakRunning;

  bool get isFocusRunning => phase == FocusJourneyPhase.focusRunning;
  bool get isBreakRunning => phase == FocusJourneyPhase.breakRunning;
  bool get isPaused =>
      phase == FocusJourneyPhase.focusPaused ||
      phase == FocusJourneyPhase.breakPaused;

  int get currentBreakDurationSeconds => isSummitBreak
      ? config.summitBreakMinutes * 60
      : config.breakSeconds;

  int phaseElapsedAt(DateTime now) {
    if (!isRunning) return phaseElapsedSeconds;
    final startedAt = phaseStartedAtUtc;
    if (startedAt == null) return phaseElapsedSeconds;
    final runningSeconds = now.toUtc().difference(startedAt).inSeconds;
    return phaseElapsedSeconds + math.max(0, runningSeconds).toInt();
  }

  int focusSecondsAt(DateTime now) {
    final activeFocusSeconds =
        phase == FocusJourneyPhase.focusRunning ||
                phase == FocusJourneyPhase.focusPaused
            ? phaseElapsedAt(now)
            : 0;
    return math.min(
      config.totalFocusSeconds,
      climbFocusedSeconds + activeFocusSeconds,
    ).toInt();
  }

  int totalFocusedSecondsAt(DateTime now) {
    final activeFocusSeconds =
        phase == FocusJourneyPhase.focusRunning ||
                phase == FocusJourneyPhase.focusPaused
            ? phaseElapsedAt(now)
            : 0;
    return totalFocusedSeconds + activeFocusSeconds;
  }

  double progressAt(DateTime now) {
    final target = config.totalFocusSeconds;
    if (target <= 0) return 0;
    return (focusSecondsAt(now) / target).clamp(0.0, 1.0).toDouble();
  }

  double altitudeMetersAt(DateTime now) =>
      1180 + (2220 * progressAt(now));

  int timerSecondsAt(DateTime now) {
    switch (phase) {
      case FocusJourneyPhase.focusReady:
        return config.focusSeconds;
      case FocusJourneyPhase.focusRunning:
        if (config.isStopwatch) {
          return climbFocusedSeconds + phaseElapsedAt(now);
        }
        return math.max(
          0,
          phaseDeadlineAtUtc?.difference(now.toUtc()).inSeconds ??
              (config.focusSeconds - phaseElapsedAt(now)),
        ).toInt();
      case FocusJourneyPhase.focusPaused:
        return config.isStopwatch
            ? climbFocusedSeconds + phaseElapsedSeconds
            : math.max(0, config.focusSeconds - phaseElapsedSeconds).toInt();
      case FocusJourneyPhase.breakReady:
        return currentBreakDurationSeconds;
      case FocusJourneyPhase.breakRunning:
        if (config.isStopwatch && !isSummitBreak) {
          return phaseElapsedAt(now);
        }
        return math.max(
          0,
          phaseDeadlineAtUtc?.difference(now.toUtc()).inSeconds ??
              (currentBreakDurationSeconds - phaseElapsedAt(now)),
        ).toInt();
      case FocusJourneyPhase.breakPaused:
        return config.isStopwatch && !isSummitBreak
            ? phaseElapsedAt(now)
            : math.max(
                0,
                currentBreakDurationSeconds - phaseElapsedSeconds,
              ).toInt();
      case FocusJourneyPhase.summitReady:
      case FocusJourneyPhase.ended:
        return 0;
    }
  }

  List<double> get checkpointThresholds {
    if (config.isStopwatch || config.rounds == 1) {
      return const <double>[.25, .5, .75];
    }
    return List<double>.generate(
      config.rounds - 1,
      (index) => (index + 1) / config.rounds,
      growable: false,
    );
  }

  List<String> get checkpointNames {
    final count = checkpointThresholds.length;
    if (count == 1) return const <String>['Whispering Ridge'];
    if (count == 2) {
      return const <String>['Pine Trail', 'Whispering Ridge'];
    }
    if (count == 3) {
      return const <String>[
        'Pine Trail',
        'Whispering Ridge',
        'Snowline',
      ];
    }
    return List<String>.generate(
      count,
      (index) => 'Camp ${index + 1}',
      growable: false,
    );
  }

  List<FocusJourneyCheckpoint> checkpointsAt(DateTime now) {
    final progress = progressAt(now);
    final thresholds = checkpointThresholds;
    final names = checkpointNames;
    return List<FocusJourneyCheckpoint>.generate(
      thresholds.length,
      (index) => FocusJourneyCheckpoint(
        index: index,
        name: names[index],
        progress: thresholds[index],
        completed: progress >= thresholds[index],
      ),
      growable: false,
    );
  }

  FocusJourneyCheckpoint nextCheckpointAt(DateTime now) {
    for (final checkpoint in checkpointsAt(now)) {
      if (!checkpoint.completed) return checkpoint;
    }
    return const FocusJourneyCheckpoint(
      index: -1,
      name: 'THE SUMMIT',
      progress: 1,
      completed: false,
    );
  }

  String toJsonString() => jsonEncode(toJson());

  Map<String, Object?> toJson() => <String, Object?>{
        'config': config.toJson(),
        'phase': phase.name,
        'focusRound': focusRound,
        'completedFocusBlocks': completedFocusBlocks,
        'completedBreaks': completedBreaks,
        'skippedBreaks': skippedBreaks,
        'totalFocusedSeconds': totalFocusedSeconds,
        'climbFocusedSeconds': climbFocusedSeconds,
        'totalBreakSeconds': totalBreakSeconds,
        'phaseElapsedSeconds': phaseElapsedSeconds,
        'breakStatuses': breakStatuses.map((value) => value.name).toList(),
        'sessionStartedAtUtc': sessionStartedAtUtc?.toUtc().toIso8601String(),
        'phaseStartedAtUtc': phaseStartedAtUtc?.toUtc().toIso8601String(),
        'phaseDeadlineAtUtc': phaseDeadlineAtUtc?.toUtc().toIso8601String(),
        'climbNumber': climbNumber,
        'isSummitBreak': isSummitBreak,
      };

  FocusJourneyState copyWith({
    FocusJourneyConfig? config,
    FocusJourneyPhase? phase,
    int? focusRound,
    int? completedFocusBlocks,
    int? completedBreaks,
    int? skippedBreaks,
    int? totalFocusedSeconds,
    int? climbFocusedSeconds,
    int? totalBreakSeconds,
    int? phaseElapsedSeconds,
    List<FocusJourneyBarState>? breakStatuses,
    DateTime? sessionStartedAtUtc,
    bool clearSessionStartedAtUtc = false,
    DateTime? phaseStartedAtUtc,
    bool clearPhaseStartedAtUtc = false,
    DateTime? phaseDeadlineAtUtc,
    bool clearPhaseDeadlineAtUtc = false,
    int? climbNumber,
    bool? isSummitBreak,
    int? tickVersion,
    String? persistenceError,
    bool clearPersistenceError = false,
  }) {
    return FocusJourneyState(
      config: config ?? this.config,
      phase: phase ?? this.phase,
      focusRound: focusRound ?? this.focusRound,
      completedFocusBlocks:
          completedFocusBlocks ?? this.completedFocusBlocks,
      completedBreaks: completedBreaks ?? this.completedBreaks,
      skippedBreaks: skippedBreaks ?? this.skippedBreaks,
      totalFocusedSeconds: totalFocusedSeconds ?? this.totalFocusedSeconds,
      climbFocusedSeconds: climbFocusedSeconds ?? this.climbFocusedSeconds,
      totalBreakSeconds: totalBreakSeconds ?? this.totalBreakSeconds,
      phaseElapsedSeconds: phaseElapsedSeconds ?? this.phaseElapsedSeconds,
      breakStatuses: breakStatuses ?? this.breakStatuses,
      sessionStartedAtUtc: clearSessionStartedAtUtc
          ? null
          : sessionStartedAtUtc ?? this.sessionStartedAtUtc,
      phaseStartedAtUtc: clearPhaseStartedAtUtc
          ? null
          : phaseStartedAtUtc ?? this.phaseStartedAtUtc,
      phaseDeadlineAtUtc: clearPhaseDeadlineAtUtc
          ? null
          : phaseDeadlineAtUtc ?? this.phaseDeadlineAtUtc,
      climbNumber: climbNumber ?? this.climbNumber,
      isSummitBreak: isSummitBreak ?? this.isSummitBreak,
      tickVersion: tickVersion ?? this.tickVersion,
      persistenceError: clearPersistenceError
          ? null
          : persistenceError ?? this.persistenceError,
    );
  }
}
