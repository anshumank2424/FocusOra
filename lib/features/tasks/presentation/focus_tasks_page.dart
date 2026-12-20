import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/focusora_colors.dart';
import '../../../core/widgets/focusora_bottom_navigation.dart';
import '../domain/focus_task.dart';
import '../domain/focus_task_repository.dart';
import '../../focus/application/focus_session_durations.dart';
import '../../focus/domain/focus_session_repository.dart';
import 'focus_task_editor_dialog.dart';
import 'focus_task_tile.dart';

class FocusTasksPage extends ConsumerStatefulWidget {
  const FocusTasksPage({super.key});

  @override
  ConsumerState<FocusTasksPage> createState() => _FocusTasksPageState();
}

class _FocusTasksPageState extends ConsumerState<FocusTasksPage> {
  static const _categories = <String>['All', 'Work', 'Study', 'Personal'];

  String _query = '';
  String _category = 'All';
  bool _showAllCompleted = false;

  Future<void> _openEditor({FocusTask? task}) async {
    final result = await showFocusTaskEditorDialog(context, existingTask: task);
    if (!mounted || result == null) return;
    try {
      final repository = ref.read(focusTaskRepositoryProvider);
      if (task?.id == null) {
        await repository.createTask(result);
      } else {
        await repository.updateTask(result);
      }
      if (!mounted) return;
      ref.invalidate(todayFocusTasksProvider);
    } catch (error, stackTrace) {
      debugPrint('FocusOra could not save the task: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save this task.')),
        );
      }
    }
  }

  Future<void> _toggleTask(FocusTask task, bool completed) async {
    try {
      await ref.read(focusTaskRepositoryProvider).updateTask(
            task.copyWith(
              isCompleted: completed,
              updatedAtUtc: DateTime.now().toUtc(),
            ),
          );
      if (!mounted) return;
      ref.invalidate(todayFocusTasksProvider);
    } catch (error, stackTrace) {
      debugPrint('FocusOra could not update the task: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not update this task.')),
        );
      }
    }
  }

  Future<void> _deleteTask(FocusTask task) async {
    final id = task.id;
    if (id == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete task?'),
        content: Text('Remove "${task.title}" from today’s plan?'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    try {
      await ref.read(focusTaskRepositoryProvider).deleteTask(id);
      if (!mounted) return;
      ref.invalidate(todayFocusTasksProvider);
    } catch (error, stackTrace) {
      debugPrint('FocusOra could not delete the task: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not delete this task.')),
        );
      }
    }
  }

  bool _matchesCategory(FocusTask task) {
    if (_category == 'All') return true;
    if (_category == 'Study') {
      return const <String>{'Study', 'Homework', 'Reading'}
          .contains(task.category);
    }
    return task.category.toLowerCase() == _category.toLowerCase();
  }

  List<FocusTask> _filteredTasks(List<FocusTask> tasks) {
    final query = _query.trim().toLowerCase();
    return tasks.where((task) {
      final matchesQuery = query.isEmpty ||
          task.title.toLowerCase().contains(query) ||
          task.category.toLowerCase().contains(query);
      return matchesQuery && _matchesCategory(task);
    }).toList(growable: false);
  }

  Widget _sectionHeader({
    required String title,
    Widget? action,
    IconData? icon,
  }) {
    return Row(
      children: <Widget>[
        if (icon != null) ...<Widget>[
          Icon(icon, color: FocusOraColors.secondary, size: 17),
          const SizedBox(width: 8),
        ],
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              color: FocusOraColors.textPrimary,
              fontFamily: 'Inter',
              fontSize: 14,
              fontWeight: FontWeight.w700,
              letterSpacing: -.1,
            ),
          ),
        ),
        ?action,
      ],
    );
  }

  Widget _taskPanel({
    required Key key,
    required List<FocusTask> tasks,
    required Map<int, int> completedPomodorosByTask,
    required int pomodoroDurationMinutes,
    required bool completed,
    required String emptyMessage,
    required int maxItems,
  }) {
    final shownTasks = completed && !_showAllCompleted
        ? tasks.take(maxItems).toList(growable: false)
        : tasks;

    return Container(
      key: key,
      padding: const EdgeInsets.fromLTRB(10, 5, 10, 5),
      decoration: BoxDecoration(
        color: const Color(0xD9110D20),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: Colors.white.withAlpha(19)),
      ),
      child: tasks.isEmpty
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 17, horizontal: 8),
              child: Text(
                emptyMessage,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: FocusOraColors.textSecondary,
                  fontFamily: 'Inter',
                  fontSize: 11,
                  height: 1.35,
                ),
              ),
            )
          : Column(
              children: <Widget>[
                for (var index = 0; index < shownTasks.length; index++) ...<Widget>[
                  if (index > 0)
                    Divider(
                      height: 1,
                      indent: 44,
                      color: Colors.white.withAlpha(15),
                    ),
                  FocusTaskTile(
                    key: ValueKey<String>(
                      'tasks-task-${shownTasks[index].id}',
                    ),
                    task: shownTasks[index],
                    completedPomodoros:
                        completedPomodorosByTask[shownTasks[index].id] ?? 0,
                    pomodoroDurationMinutes: pomodoroDurationMinutes,
                    onToggle: (value) =>
                        _toggleTask(shownTasks[index], value),
                    onEdit: () => _openEditor(task: shownTasks[index]),
                    onDelete: () => _deleteTask(shownTasks[index]),
                  ),
                ],
              ],
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tasksAsync = ref.watch(todayFocusTasksProvider);
    final pomodoroDurationMinutes =
        ref.watch(focusSessionDurationsProvider).maybeWhen(
              data: (durations) => durations.pomodoroMinutes,
              orElse: () => defaultFocusSessionDurations.pomodoroMinutes,
            );
    final completedPomodorosAsync =
        ref.watch(completedPomodoroCountsByTaskProvider);
    final completedPomodorosByTask = completedPomodorosAsync.maybeWhen(
      data: (counts) => counts,
      orElse: () => const <int, int>{},
    );
    final tasks = tasksAsync.maybeWhen(
      data: (items) => items,
      orElse: () => <FocusTask>[],
    );
    final filteredTasks = _filteredTasks(tasks);
    final activeTasks =
        filteredTasks.where((task) => !task.isCompleted).toList(growable: false);
    final completedTasks =
        filteredTasks.where((task) => task.isCompleted).toList(growable: false);

    return Scaffold(
      backgroundColor: FocusOraColors.background,
      appBar: AppBar(
        centerTitle: true,
        title: const Text(
          'Tasks',
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(
              key: const ValueKey<String>('focusora-tasks-page'),
              padding: const EdgeInsets.fromLTRB(17, 8, 17, 28),
              children: <Widget>[
                TextField(
                  key: const ValueKey<String>('tasks-search-field'),
                  onChanged: (value) => setState(() => _query = value),
                  style: const TextStyle(
                    color: FocusOraColors.textPrimary,
                    fontFamily: 'Inter',
                    fontSize: 12,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Search',
                    hintStyle: const TextStyle(
                      color: FocusOraColors.textSecondary,
                      fontSize: 11,
                    ),
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      color: FocusOraColors.textSecondary,
                      size: 18,
                    ),
                    filled: true,
                    fillColor: const Color(0xD9181428),
                    contentPadding: const EdgeInsets.symmetric(vertical: 11),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(
                        color: Colors.white.withAlpha(14),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: _categories.map((category) {
                      final selected = _category == category;
                      return Padding(
                        padding: const EdgeInsets.only(right: 7),
                        child: ChoiceChip(
                          key: ValueKey<String>(
                            'tasks-category-${category.toLowerCase()}',
                          ),
                          label: Text(category),
                          selected: selected,
                          onSelected: (_) => setState(() {
                            _category = category;
                          }),
                          labelStyle: TextStyle(
                            color: selected
                                ? Colors.white
                                : FocusOraColors.textSecondary,
                            fontFamily: 'Inter',
                            fontSize: 10,
                            fontWeight: selected
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                          selectedColor: const Color(0xFF6725C8),
                          backgroundColor: const Color(0xD9181428),
                          side: BorderSide(
                            color: selected
                                ? const Color(0xFFB78AFF)
                                : Colors.white.withAlpha(18),
                          ),
                          visualDensity: VisualDensity.compact,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                        ),
                      );
                    }).toList(growable: false),
                  ),
                ),
                const SizedBox(height: 21),
                tasksAsync.when(
                  loading: () => const Padding(
                    padding: EdgeInsets.all(28),
                    child: Center(
                      child: CircularProgressIndicator(
                        color: FocusOraColors.secondary,
                        strokeWidth: 2,
                      ),
                    ),
                  ),
                  error: (_, _) => const _TaskMessage(
                    title: 'Tasks could not be loaded',
                    message: 'Reopen this screen and try again.',
                    icon: Icons.error_outline_rounded,
                  ),
                  data: (items) {
                    if (items.isEmpty) {
                      return _TaskMessage(
                        title: 'No tasks planned yet',
                        message: 'Add one small task to get started.',
                        icon: Icons.checklist_rounded,
                        action: FocusOraReferenceAction(
                          label: 'Add your first task',
                          onPressed: () => _openEditor(),
                        ),
                      );
                    }

                    if (filteredTasks.isEmpty) {
                      return _TaskMessage(
                        title: 'No matching tasks',
                        message:
                            'Try another search or choose a different category.',
                        icon: Icons.search_off_rounded,
                        action: FocusOraReferenceAction(
                          label: 'Clear filters',
                          onPressed: () => setState(() {
                            _query = '';
                            _category = 'All';
                          }),
                        ),
                      );
                    }

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        _sectionHeader(
                          title: 'Tasks',
                          icon: Icons.format_list_bulleted_rounded,
                          action: TextButton.icon(
                            key: const ValueKey<String>('tasks-add-task'),
                            onPressed: () => _openEditor(),
                            icon: const Icon(Icons.add_rounded, size: 16),
                            label: const Text('Add Task'),
                            style: TextButton.styleFrom(
                              foregroundColor: FocusOraColors.secondary,
                              textStyle: const TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                              visualDensity: VisualDensity.compact,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        _taskPanel(
                          key: const ValueKey<String>('tasks-active-section'),
                          tasks: activeTasks,
                          completedPomodorosByTask: completedPomodorosByTask,
                          pomodoroDurationMinutes: pomodoroDurationMinutes,
                          completed: false,
                          emptyMessage: 'No active tasks in this category.',
                          maxItems: 99,
                        ),
                        const SizedBox(height: 22),
                        _sectionHeader(
                          title: 'Completed Tasks',
                          icon: Icons.check_circle_rounded,
                          action: completedTasks.length > 3
                              ? TextButton(
                                  key: const ValueKey<String>(
                                    'tasks-completed-see-all',
                                  ),
                                  onPressed: () => setState(() {
                                    _showAllCompleted = !_showAllCompleted;
                                  }),
                                  style: TextButton.styleFrom(
                                    foregroundColor:
                                        FocusOraColors.secondary,
                                    textStyle: const TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                    ),
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  child: Text(
                                    _showAllCompleted ? 'Show less' : 'See all',
                                  ),
                                )
                              : null,
                        ),
                        const SizedBox(height: 10),
                        _taskPanel(
                          key: const ValueKey<String>(
                            'tasks-completed-section',
                          ),
                          tasks: completedTasks,
                          completedPomodorosByTask: completedPomodorosByTask,
                          pomodoroDurationMinutes: pomodoroDurationMinutes,
                          completed: true,
                          emptyMessage: 'Completed tasks will appear here.',
                          maxItems: 3,
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar:
          const FocusOraBottomNavigation(currentIndex: 2),
    );
  }
}

class FocusOraReferenceAction extends StatelessWidget {
  const FocusOraReferenceAction({
    super.key,
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onPressed,
      child: Text(label),
    );
  }
}

class _TaskMessage extends StatelessWidget {
  const _TaskMessage({
    required this.title,
    required this.message,
    required this.icon,
    this.action,
  });

  final String title;
  final String message;
  final IconData icon;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 26, 18, 24),
      decoration: BoxDecoration(
        color: const Color(0xD9110D20),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withAlpha(18)),
      ),
      child: Column(
        children: <Widget>[
          Icon(icon, color: FocusOraColors.secondary, size: 28),
          const SizedBox(height: 10),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: FocusOraColors.textPrimary,
              fontFamily: 'Inter',
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: FocusOraColors.textSecondary,
              fontFamily: 'Inter',
              fontSize: 12,
              height: 1.4,
            ),
          ),
          if (action != null) ...<Widget>[
            const SizedBox(height: 13),
            action!,
          ],
        ],
      ),
    );
  }
}
