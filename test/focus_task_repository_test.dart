import 'package:flutter_test/flutter_test.dart';
import 'package:focusora/features/tasks/domain/focus_task.dart';
import 'package:focusora/features/tasks/domain/focus_task_repository.dart';

void main() {
  group('FocusTask', () {
    test('creates a stable local calendar day key', () {
      final key = FocusTask.dayKeyFor(DateTime(2026, 12, 3, 19, 45));
      expect(key, '2026-12-03');
    });

    test('round-trips optional schedule and task fields through database map', () {
      final planned = DateTime.utc(2026, 12, 3, 10, 30);
      final task = FocusTask(
        id: 7,
        title: 'Math problem set',
        category: 'Homework',
        estimatedMinutes: 45,
        dayKey: '2026-12-03',
        isCompleted: true,
        plannedAtUtc: planned,
        createdAtUtc: DateTime.utc(2026, 12, 3, 8),
        updatedAtUtc: DateTime.utc(2026, 12, 3, 9),
      );

      final restored = FocusTask.fromDatabaseMap(task.toDatabaseMap());

      expect(restored.id, 7);
      expect(restored.title, 'Math problem set');
      expect(restored.category, 'Homework');
      expect(restored.estimatedMinutes, 45);
      expect(restored.dayKey, '2026-12-03');
      expect(restored.isCompleted, isTrue);
      expect(restored.plannedAtUtc, planned);
    });
  });

  group('InMemoryFocusTaskRepository', () {
    test('creates, lists, completes, updates and deletes tasks', () async {
      final repository = InMemoryFocusTaskRepository();
      final today = DateTime(2026, 12, 3);

      final id = await repository.createTask(
        FocusTask(
          title: 'Read Chapter 4',
          category: 'Reading',
          estimatedMinutes: 30,
          dayKey: FocusTask.dayKeyFor(today),
          isCompleted: false,
        ),
      );

      var tasks = await repository.getTasksForDay(today);
      expect(tasks, hasLength(1));
      expect(tasks.single.id, id);
      expect(tasks.single.isCompleted, isFalse);

      await repository.updateTask(tasks.single.copyWith(isCompleted: true));
      tasks = await repository.getTasksForDay(today);
      expect(tasks.single.isCompleted, isTrue);

      await repository.deleteTask(id);
      expect(await repository.getTasksForDay(today), isEmpty);
    });

    test('keeps tasks on different local days separate', () async {
      final repository = InMemoryFocusTaskRepository();
      final today = DateTime(2026, 12, 3);

      for (final date in <DateTime>[today, today.add(const Duration(days: 1))]) {
        await repository.createTask(
          FocusTask(
            title: 'Task ${FocusTask.dayKeyFor(date)}',
            category: 'Study',
            estimatedMinutes: 25,
            dayKey: FocusTask.dayKeyFor(date),
            isCompleted: false,
          ),
        );
      }

      expect(await repository.getTasksForDay(today), hasLength(1));
      expect(
        await repository.getTasksForDay(today.add(const Duration(days: 1))),
        hasLength(1),
      );
    });
  });
}
