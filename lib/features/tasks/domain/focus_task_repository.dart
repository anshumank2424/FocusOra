import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'focus_task.dart';

abstract interface class FocusTaskRepository {
  Future<List<FocusTask>> getTasksForDay(DateTime localDay);

  Future<int> createTask(FocusTask task);

  Future<void> updateTask(FocusTask task);

  Future<void> deleteTask(int id);
}

class InMemoryFocusTaskRepository implements FocusTaskRepository {
  final List<FocusTask> _tasks = <FocusTask>[];
  int _nextId = 1;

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
    final id = _nextId++;
    _tasks.add(task.copyWith(id: id));
    return id;
  }

  @override
  Future<void> updateTask(FocusTask task) async {
    final index = _tasks.indexWhere((item) => item.id == task.id);
    if (index < 0) return;
    _tasks[index] = task;
  }

  @override
  Future<void> deleteTask(int id) async {
    _tasks.removeWhere((task) => task.id == id);
  }
}

final focusTaskRepositoryProvider = Provider<FocusTaskRepository>(
  (ref) => InMemoryFocusTaskRepository(),
);

final todayFocusTasksProvider =
    FutureProvider.autoDispose<List<FocusTask>>((ref) {
  return ref.watch(focusTaskRepositoryProvider).getTasksForDay(DateTime.now());
});
