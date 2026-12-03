import 'package:flutter/foundation.dart';

enum FocusMode { pomodoro, shortBreak, longBreak, deepFocus, custom, stopwatch }

extension FocusModeLabel on FocusMode {
  String get label => switch (this) {
        FocusMode.pomodoro => 'Pomodoro',
        FocusMode.shortBreak => 'Short Break',
        FocusMode.longBreak => 'Long Break',
        FocusMode.deepFocus => 'Deep Focus',
        FocusMode.custom => 'Custom',
        FocusMode.stopwatch => 'Stopwatch',
      };

  int get defaultDurationSeconds => switch (this) {
        FocusMode.pomodoro => 25 * 60,
        FocusMode.shortBreak => 5 * 60,
        FocusMode.longBreak => 15 * 60,
        FocusMode.deepFocus => 50 * 60,
        FocusMode.custom => 45 * 60,
        FocusMode.stopwatch => 0,
      };

  bool get isBreak => this == FocusMode.shortBreak || this == FocusMode.longBreak;

  bool get isCountdown => this != FocusMode.stopwatch;
}

@immutable
class FocusSessionSnapshot {
  const FocusSessionSnapshot({
    required this.mode,
    required this.durationSeconds,
    required this.remainingSeconds,
    required this.elapsedSeconds,
    required this.isRunning,
    required this.sessionStartedAtUtc,
    required this.runStartedAtUtc,
    required this.countdownEndsAtUtc,
    this.taskId,
    this.taskTitle,
    this.taskCategory,
    this.note,
  });

  final FocusMode mode;
  final int durationSeconds;
  final int remainingSeconds;
  final int elapsedSeconds;
  final bool isRunning;
  final DateTime? sessionStartedAtUtc;
  final DateTime? runStartedAtUtc;
  final DateTime? countdownEndsAtUtc;
  final int? taskId;
  final String? taskTitle;
  final String? taskCategory;
  final String? note;

  Map<String, Object?> toDatabaseMap() => <String, Object?>{
        'mode': mode.name,
        'duration_seconds': durationSeconds,
        'remaining_seconds': remainingSeconds,
        'elapsed_seconds': elapsedSeconds,
        'is_running': isRunning ? 1 : 0,
        'session_started_at_ms': sessionStartedAtUtc?.millisecondsSinceEpoch,
        'run_started_at_ms': runStartedAtUtc?.millisecondsSinceEpoch,
        'countdown_ends_at_ms': countdownEndsAtUtc?.millisecondsSinceEpoch,
        'task_id': taskId,
        'task_title': taskTitle,
        'task_category': taskCategory,
        'note': note,
      };

  factory FocusSessionSnapshot.fromDatabaseMap(Map<String, Object?> map) {
    final modeName = map['mode'] as String? ?? FocusMode.pomodoro.name;
    final mode = FocusMode.values.firstWhere(
      (value) => value.name == modeName,
      orElse: () => FocusMode.pomodoro,
    );

    DateTime? readDate(String key) {
      final value = map[key] as int?;
      return value == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(value, isUtc: true);
    }

    return FocusSessionSnapshot(
      mode: mode,
      durationSeconds:
          map['duration_seconds'] as int? ?? mode.defaultDurationSeconds,
      remainingSeconds:
          map['remaining_seconds'] as int? ?? mode.defaultDurationSeconds,
      elapsedSeconds: map['elapsed_seconds'] as int? ?? 0,
      isRunning: (map['is_running'] as int? ?? 0) == 1,
      sessionStartedAtUtc: readDate('session_started_at_ms'),
      runStartedAtUtc: readDate('run_started_at_ms'),
      countdownEndsAtUtc: readDate('countdown_ends_at_ms'),
      taskId: map['task_id'] as int?,
      taskTitle: map['task_title'] as String?,
      taskCategory: map['task_category'] as String?,
      note: map['note'] as String?,
    );
  }
}

@immutable
class FocusSessionRecord {
  const FocusSessionRecord({
    this.id,
    required this.mode,
    required this.startedAtUtc,
    required this.completedAtUtc,
    required this.durationSeconds,
    required this.targetDurationSeconds,
    this.taskId,
    this.taskTitle,
    this.taskCategory,
    this.note,
  });

  final int? id;
  final FocusMode mode;
  final DateTime startedAtUtc;
  final DateTime completedAtUtc;
  final int durationSeconds;
  final int targetDurationSeconds;
  final int? taskId;
  final String? taskTitle;
  final String? taskCategory;
  final String? note;

  Map<String, Object?> toDatabaseMap() => <String, Object?>{
        if (id != null) 'id': id,
        'mode': mode.name,
        'started_at_ms': startedAtUtc.millisecondsSinceEpoch,
        'completed_at_ms': completedAtUtc.millisecondsSinceEpoch,
        'duration_seconds': durationSeconds,
        'target_duration_seconds': targetDurationSeconds,
        'task_id': taskId,
        'task_title': taskTitle,
        'task_category': taskCategory,
        'note': note,
      };

  factory FocusSessionRecord.fromDatabaseMap(Map<String, Object?> map) {
    final modeName = map['mode'] as String? ?? FocusMode.pomodoro.name;
    final mode = FocusMode.values.firstWhere(
      (value) => value.name == modeName,
      orElse: () => FocusMode.pomodoro,
    );

    return FocusSessionRecord(
      id: map['id'] as int?,
      mode: mode,
      startedAtUtc: DateTime.fromMillisecondsSinceEpoch(
        map['started_at_ms'] as int,
        isUtc: true,
      ),
      completedAtUtc: DateTime.fromMillisecondsSinceEpoch(
        map['completed_at_ms'] as int,
        isUtc: true,
      ),
      durationSeconds: map['duration_seconds'] as int,
      targetDurationSeconds: map['target_duration_seconds'] as int,
      taskId: map['task_id'] as int?,
      taskTitle: map['task_title'] as String?,
      taskCategory: map['task_category'] as String?,
      note: map['note'] as String?,
    );
  }
}
