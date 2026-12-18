import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/focusora_colors.dart';
import '../../../core/widgets/focusora_bottom_navigation.dart';
import '../domain/focus_task.dart';
import '../domain/focus_task_repository.dart';
import 'focus_task_editor_dialog.dart';
import 'focus_task_tile.dart';

enum _TaskFilter { all, active, completed }

class FocusTasksPage extends ConsumerStatefulWidget {
  const FocusTasksPage({super.key});

  @override
  ConsumerState<FocusTasksPage> createState() => _FocusTasksPageState();
}

class _FocusTasksPageState extends ConsumerState<FocusTasksPage> {
  String _query = '';
  String? _category;
  _TaskFilter _filter = _TaskFilter.all;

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
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not save this task.')));
    }
  }

  Future<void> _toggleTask(FocusTask task, bool completed) async {
    try {
      await ref.read(focusTaskRepositoryProvider).updateTask(task.copyWith(
        isCompleted: completed,
        updatedAtUtc: DateTime.now().toUtc(),
      ));
      if (!mounted) return;
      ref.invalidate(todayFocusTasksProvider);
    } catch (error, stackTrace) {
      debugPrint('FocusOra could not update the task: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not update this task.')));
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
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Delete')),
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
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not delete this task.')));
    }
  }

  String _todayLabel() {
    final date = DateTime.now();
    const months = <String>['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return 'Today · ${months[date.month - 1]} ${date.day}';
  }

  List<FocusTask> _visibleTasks(List<FocusTask> tasks) {
    final query = _query.trim().toLowerCase();
    return tasks.where((task) {
      final matchesFilter = switch (_filter) {
        _TaskFilter.all => true,
        _TaskFilter.active => !task.isCompleted,
        _TaskFilter.completed => task.isCompleted,
      };
      final matchesCategory = _category == null || task.category == _category;
      final matchesQuery = query.isEmpty || task.title.toLowerCase().contains(query) || task.category.toLowerCase().contains(query);
      return matchesFilter && matchesCategory && matchesQuery;
    }).toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final tasksAsync = ref.watch(todayFocusTasksProvider);
    final tasks = tasksAsync.maybeWhen(data: (items) => items, orElse: () => <FocusTask>[]);
    final completedCount = tasks.where((task) => task.isCompleted).length;
    final progress = tasks.isEmpty ? 0.0 : completedCount / tasks.length;
    final categories = tasks.map((task) => task.category).toSet().toList()..sort();
    final visibleTasks = _visibleTasks(tasks);

    return Scaffold(
      backgroundColor: FocusOraColors.background,
      appBar: AppBar(
        title: const Text('Tasks'),
        actions: <Widget>[
          IconButton(
            key: const ValueKey<String>('tasks-add-task'),
            tooltip: 'Add task',
            onPressed: () => _openEditor(),
            icon: const Icon(Icons.add_rounded),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              key: const ValueKey<String>('focusora-tasks-page'),
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
              children: <Widget>[
                Text(_todayLabel(), style: const TextStyle(color: FocusOraColors.secondary, fontSize: 12, fontWeight: FontWeight.w700)),
                const SizedBox(height: 5),
                const Text('Plan one thing at a time.', style: TextStyle(color: FocusOraColors.textSecondary, fontSize: 13)),
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: FocusOraColors.surface, borderRadius: BorderRadius.circular(18), border: Border.all(color: Colors.white.withAlpha(18))),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(children: <Widget>[
                        const Expanded(child: Text('Today’s progress', style: TextStyle(color: FocusOraColors.textSecondary, fontSize: 12, fontWeight: FontWeight.w600))),
                        Text('$completedCount/${tasks.length}', key: const ValueKey<String>('tasks-completion-count'), style: const TextStyle(color: FocusOraColors.textPrimary, fontSize: 14, fontWeight: FontWeight.w700)),
                      ]),
                      const SizedBox(height: 11),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: LinearProgressIndicator(
                          key: const ValueKey<String>('tasks-completion-progress'),
                          value: progress,
                          minHeight: 6,
                          backgroundColor: Colors.white.withAlpha(18),
                          valueColor: const AlwaysStoppedAnimation<Color>(FocusOraColors.secondary),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  key: const ValueKey<String>('tasks-search-field'),
                  onChanged: (value) => setState(() => _query = value),
                  decoration: InputDecoration(
                    hintText: 'Search tasks or categories',
                    prefixIcon: const Icon(Icons.search_rounded),
                    filled: true,
                    fillColor: FocusOraColors.surface,
                    contentPadding: const EdgeInsets.symmetric(vertical: 13),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: <Widget>[
                    _TaskFilterChip(key: const ValueKey<String>('tasks-filter-all'), label: 'All', selected: _filter == _TaskFilter.all, onTap: () => setState(() => _filter = _TaskFilter.all)),
                    _TaskFilterChip(key: const ValueKey<String>('tasks-filter-active'), label: 'To do', selected: _filter == _TaskFilter.active, onTap: () => setState(() => _filter = _TaskFilter.active)),
                    _TaskFilterChip(key: const ValueKey<String>('tasks-filter-completed'), label: 'Completed', selected: _filter == _TaskFilter.completed, onTap: () => setState(() => _filter = _TaskFilter.completed)),
                  ],
                ),
                if (categories.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 11),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: <Widget>[
                        _TaskFilterChip(key: const ValueKey<String>('tasks-category-all'), label: 'All categories', selected: _category == null, onTap: () => setState(() => _category = null)),
                        const SizedBox(width: 7),
                        ...categories.map((category) => Padding(
                          padding: const EdgeInsets.only(right: 7),
                          child: _TaskFilterChip(label: category, selected: _category == category, onTap: () => setState(() => _category = category)),
                        )),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 17),
                tasksAsync.when(
                  loading: () => const Padding(padding: EdgeInsets.all(28), child: Center(child: CircularProgressIndicator(color: FocusOraColors.secondary, strokeWidth: 2))),
                  error: (_, _) => const _TaskMessage(title: 'Tasks could not be loaded', message: 'Reopen this screen and try again.', icon: Icons.error_outline_rounded),
                  data: (items) {
                    if (items.isEmpty) {
                      return _TaskMessage(
                        title: 'No tasks planned yet',
                        message: 'Add one small task to get started.',
                        icon: Icons.checklist_rounded,
                        action: FilledButton.icon(key: const ValueKey<String>('tasks-empty-add'), onPressed: () => _openEditor(), icon: const Icon(Icons.add_rounded), label: const Text('Add your first task')),
                      );
                    }
                    if (visibleTasks.isEmpty) {
                      return _TaskMessage(
                        title: 'No matching tasks',
                        message: 'Try another search or clear the selected filters.',
                        icon: Icons.search_off_rounded,
                        action: TextButton(
                          onPressed: () => setState(() { _query = ''; _category = null; _filter = _TaskFilter.all; }),
                          child: const Text('Clear filters'),
                        ),
                      );
                    }
                    return Container(
                      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
                      decoration: BoxDecoration(color: FocusOraColors.surface, borderRadius: BorderRadius.circular(18), border: Border.all(color: Colors.white.withAlpha(18))),
                      child: Column(
                        children: <Widget>[
                          Row(children: <Widget>[
                            const Expanded(child: Text('Your tasks', style: TextStyle(color: FocusOraColors.textSecondary, fontSize: 12, fontWeight: FontWeight.w600))),
                            Text('${visibleTasks.length} shown', style: const TextStyle(color: FocusOraColors.textSecondary, fontSize: 11)),
                          ]),
                          const SizedBox(height: 4),
                          ...visibleTasks.map((task) => FocusTaskTile(
                            key: ValueKey<String>('tasks-task-${task.id}'),
                            task: task,
                            onToggle: (completed) => _toggleTask(task, completed),
                            onEdit: () => _openEditor(task: task),
                            onDelete: () => _deleteTask(task),
                          )),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: const FocusOraBottomNavigation(currentIndex: 2),
    );
  }
}

class _TaskFilterChip extends StatelessWidget {
  const _TaskFilterChip({super.key, required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      labelStyle: TextStyle(color: selected ? FocusOraColors.textPrimary : FocusOraColors.textSecondary, fontSize: 11, fontWeight: selected ? FontWeight.w700 : FontWeight.w500),
      selectedColor: FocusOraColors.primary.withAlpha(95),
      backgroundColor: FocusOraColors.surface,
      side: BorderSide(color: selected ? FocusOraColors.secondary.withAlpha(90) : Colors.white.withAlpha(18)),
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
  }
}

class _TaskMessage extends StatelessWidget {
  const _TaskMessage({required this.title, required this.message, required this.icon, this.action});
  final String title;
  final String message;
  final IconData icon;
  final Widget? action;
  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 28, 18, 24),
      decoration: BoxDecoration(color: FocusOraColors.surface, borderRadius: BorderRadius.circular(18), border: Border.all(color: Colors.white.withAlpha(18))),
      child: Column(
        children: <Widget>[
          Icon(icon, color: FocusOraColors.secondary, size: 28),
          const SizedBox(height: 10),
          Text(title, textAlign: TextAlign.center, style: const TextStyle(color: FocusOraColors.textPrimary, fontSize: 15, fontWeight: FontWeight.w700)),
          const SizedBox(height: 5),
          Text(message, textAlign: TextAlign.center, style: const TextStyle(color: FocusOraColors.textSecondary, fontSize: 12, height: 1.4)),
          if (action != null) ...<Widget>[const SizedBox(height: 13), action!],
        ],
      ),
    );
  }
}
