import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../tasks/domain/focus_task.dart';
import '../../tasks/domain/focus_task_repository.dart';
import 'focus_session_models.dart';

abstract interface class FocusSessionRepository {
  Future<FocusSessionSnapshot?> getActiveSnapshot();
  Future<void> saveActiveSnapshot(FocusSessionSnapshot snapshot);
  Future<void> clearActiveSnapshot();

  /// Saves the completed record and removes the active snapshot atomically.
  Future<void> completeSession(FocusSessionRecord record);

  Future<List<FocusSessionRecord>> getRecentSessions({int limit = 50});

  /// Returns all completed sessions for accurate lifetime analytics.
  Future<List<FocusSessionRecord>> getAllCompletedSessions();

  /// Returns every completed session in [startUtc, endUtc).
  Future<List<FocusSessionRecord>> getSessionsBetween({
    required DateTime startUtc,
    required DateTime endUtc,
  });
}

class InMemoryFocusSessionRepository
    implements FocusSessionRepository, FocusTaskRepository {
  FocusSessionSnapshot? _activeSnapshot;
  final List<FocusSessionRecord> _records = <FocusSessionRecord>[];
  final List<FocusTask> _tasks = <FocusTask>[];
  int _nextId = 1;
  int _nextTaskId = 1;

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
    _activeSnapshot = null;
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

final focusSessionRepositoryProvider = Provider<FocusSessionRepository>(
  (ref) => InMemoryFocusSessionRepository(),
);

final storageWarningProvider = Provider<String?>((ref) => null);

final recentFocusSessionsProvider =
    FutureProvider.autoDispose<List<FocusSessionRecord>>((ref) {
  return ref.watch(focusSessionRepositoryProvider).getRecentSessions();
});
