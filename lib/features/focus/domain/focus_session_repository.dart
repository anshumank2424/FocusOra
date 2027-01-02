import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../tasks/domain/focus_task.dart';
import '../../tasks/domain/focus_task_repository.dart';
import 'focus_session_models.dart';
import 'focus_journey_repository.dart';

abstract interface class FocusSessionRepository {
  Future<FocusSessionSnapshot?> getActiveSnapshot();
  Future<void> saveActiveSnapshot(FocusSessionSnapshot snapshot);
  Future<void> clearActiveSnapshot();

  /// Saves a record and removes the active snapshot atomically, without
  /// requiring a particular active session.
  Future<void> completeSession(FocusSessionRecord record);

  /// Updates the active row only while it still belongs to [expectedSnapshot].
  Future<bool> saveActiveSnapshotIfCurrent(
    FocusSessionSnapshot snapshot,
    FocusSessionSnapshot expectedSnapshot,
  );

  /// Clears the active row only while it still belongs to [expectedSnapshot].
  Future<bool> clearActiveSnapshotIfCurrent(FocusSessionSnapshot expectedSnapshot);

  /// Completes and clears the active row in one transaction, only if its
  /// session start still matches [expectedSnapshot].
  Future<bool> completeActiveSessionIfCurrent(
    FocusSessionRecord record,
    FocusSessionSnapshot expectedSnapshot,
  );

  Future<List<FocusSessionRecord>> getRecentSessions({int limit = 50});

  /// Returns all completed sessions for accurate lifetime analytics.
  Future<List<FocusSessionRecord>> getAllCompletedSessions();

  /// Returns every completed session in [startUtc, endUtc).
  Future<List<FocusSessionRecord>> getSessionsBetween({
    required DateTime startUtc,
    required DateTime endUtc,
  });
}

/// Atomically updates the active session and its journey for a notification
/// action. A null next snapshot removes the active row.
abstract interface class NotificationActionTransactionRepository {
  Future<bool> commitNotificationAction({
    required FocusSessionSnapshot expected,
    FocusSessionSnapshot? next,
    FocusSessionRecord? completed,
    required String Function(String) updateJourney,
  });
}

class InMemoryFocusSessionRepository
    implements FocusSessionRepository, FocusTaskRepository, FocusJourneyRepository {
  FocusSessionSnapshot? _activeSnapshot;
  String? _activeJourneySnapshotJson;
  final List<FocusSessionRecord> _records = <FocusSessionRecord>[];
  final List<FocusTask> _tasks = <FocusTask>[];
  int _nextId = 1;
  int _nextTaskId = 1;

  @override
  Future<String?> getActiveJourneySnapshotJson() async =>
      _activeJourneySnapshotJson;

  @override
  Future<void> saveActiveJourneySnapshotJson(String snapshotJson) async {
    _activeJourneySnapshotJson = snapshotJson;
  }

  @override
  Future<void> clearActiveJourneySnapshot() async {
    _activeJourneySnapshotJson = null;
  }

  @override
  Future<FocusSessionSnapshot?> getActiveSnapshot() async => _activeSnapshot;

  @override
  Future<void> saveActiveSnapshot(FocusSessionSnapshot snapshot) async {
    _activeSnapshot = snapshot;
  }

  @override
  Future<void> clearActiveSnapshot() async {
    _activeSnapshot = null;
  }

  @override
  Future<void> completeSession(FocusSessionRecord record) async {
    _appendCompletedRecord(record);
    _activeSnapshot = null;
  }

  @override
  Future<bool> saveActiveSnapshotIfCurrent(
    FocusSessionSnapshot snapshot,
    FocusSessionSnapshot expectedSnapshot,
  ) async {
    if (!_sameFocusSessionSnapshot(_activeSnapshot, expectedSnapshot)) {
      return false;
    }
    _activeSnapshot = snapshot;
    return true;
  }

  @override
  Future<bool> clearActiveSnapshotIfCurrent(
    FocusSessionSnapshot expectedSnapshot,
  ) async {
    if (!_sameFocusSessionSnapshot(_activeSnapshot, expectedSnapshot)) {
      return false;
    }
    _activeSnapshot = null;
    return true;
  }

  @override
  Future<bool> completeActiveSessionIfCurrent(
    FocusSessionRecord record,
    FocusSessionSnapshot expectedSnapshot,
  ) async {
    if (!_sameFocusSessionSnapshot(_activeSnapshot, expectedSnapshot)) {
      return false;
    }
    _appendCompletedRecord(record);
    _activeSnapshot = null;
    return true;
  }

  void _appendCompletedRecord(FocusSessionRecord record) {
    _records.add(
      FocusSessionRecord(
        id: _nextId++,
        mode: record.mode,
        startedAtUtc: record.startedAtUtc,
        completedAtUtc: record.completedAtUtc,
        durationSeconds: record.durationSeconds,
        targetDurationSeconds: record.targetDurationSeconds,
        taskId: record.taskId,
        taskTitle: record.taskTitle,
        taskCategory: record.taskCategory,
        note: record.note,
      ),
    );
  }

  @override
  Future<List<FocusSessionRecord>> getRecentSessions({int limit = 50}) async {
    final sorted = List<FocusSessionRecord>.of(_records)
      ..sort((a, b) => b.completedAtUtc.compareTo(a.completedAtUtc));
    return sorted.take(limit.clamp(1, 500).toInt()).toList(growable: false);
  }

  @override
  Future<List<FocusSessionRecord>> getAllCompletedSessions() async {
    final sorted = List<FocusSessionRecord>.of(_records)
      ..sort((a, b) => b.completedAtUtc.compareTo(a.completedAtUtc));
    return sorted;
  }

  @override
  Future<List<FocusSessionRecord>> getSessionsBetween({
    required DateTime startUtc,
    required DateTime endUtc,
  }) async {
    final matching = _records.where((record) {
      return !record.completedAtUtc.isBefore(startUtc) &&
          record.completedAtUtc.isBefore(endUtc);
    }).toList()
      ..sort((a, b) => a.completedAtUtc.compareTo(b.completedAtUtc));
    return matching;
  }

  @override
  Future<List<FocusTask>> getTasksForDay(DateTime localDay) async {
    final key = FocusTask.dayKeyFor(localDay);
    final tasks = _tasks.where((task) => task.dayKey == key).toList()
      ..sort((a, b) {
        if (a.isCompleted != b.isCompleted) {
          return a.isCompleted ? 1 : -1;
        }
        final aTime = a.plannedAtUtc;
        final bTime = b.plannedAtUtc;
        if (aTime != null && bTime != null) return aTime.compareTo(bTime);
        if (aTime != null) return -1;
        if (bTime != null) return 1;
        return (a.createdAtUtc ?? DateTime.utc(0))
            .compareTo(b.createdAtUtc ?? DateTime.utc(0));
      });
    return tasks;
  }

  @override
  Future<int> createTask(FocusTask task) async {
    final id = _nextTaskId++;
    _tasks.add(task.copyWith(id: id));
    return id;
  }

  @override
  Future<void> updateTask(FocusTask task) async {
    final index = _tasks.indexWhere((item) => item.id == task.id);
    if (index >= 0) _tasks[index] = task;
  }

  @override
  Future<void> deleteTask(int id) async {
    _tasks.removeWhere((task) => task.id == id);
  }
}

bool _sameFocusSessionSnapshot(
  FocusSessionSnapshot? actual,
  FocusSessionSnapshot expected,
) {
  if (actual == null) return false;
  final actualValues = actual.toDatabaseMap();
  final expectedValues = expected.toDatabaseMap();
  return expectedValues.entries.every(
    (entry) => actualValues[entry.key] == entry.value,
  );
}

final focusSessionRepositoryProvider = Provider<FocusSessionRepository>(
  (ref) => InMemoryFocusSessionRepository(),
);

final storageWarningProvider = Provider<String?>((ref) => null);

final recentFocusSessionsProvider =
    FutureProvider.autoDispose<List<FocusSessionRecord>>((ref) {
  return ref.watch(focusSessionRepositoryProvider).getRecentSessions();
});

/// Counts fully completed Pomodoro sessions linked to each task.
/// Breaks, other focus modes, unassigned sessions, and early finishes are excluded.
final completedPomodoroCountsByTaskProvider =
    FutureProvider.autoDispose<Map<int, int>>((ref) async {
  // The timer invalidates recent sessions when a session is recorded.
  ref.watch(recentFocusSessionsProvider);
  final records = await ref
      .watch(focusSessionRepositoryProvider)
      .getAllCompletedSessions();
  final counts = <int, int>{};
  for (final record in records) {
    final taskId = record.taskId;
    if (taskId == null ||
        record.mode != FocusMode.pomodoro ||
        record.durationSeconds < record.targetDurationSeconds) {
      continue;
    }
    counts.update(taskId, (count) => count + 1, ifAbsent: () => 1);
  }
  return Map<int, int>.unmodifiable(counts);
});

