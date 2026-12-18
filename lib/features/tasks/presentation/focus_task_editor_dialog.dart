import 'package:flutter/material.dart';

import '../domain/focus_task.dart';

Future<FocusTask?> showFocusTaskEditorDialog(
  BuildContext context, {
  FocusTask? existingTask,
  bool startWithSchedule = false,
}) {
  return showDialog<FocusTask>(
    context: context,
    builder: (_) => FocusTaskEditorDialog(
      existingTask: existingTask,
      startWithSchedule: startWithSchedule,
    ),
  );
}

class FocusTaskEditorDialog extends StatefulWidget {
  const FocusTaskEditorDialog({
    super.key,
    this.existingTask,
    this.startWithSchedule = false,
  });

  final FocusTask? existingTask;
  final bool startWithSchedule;

  @override
  State<FocusTaskEditorDialog> createState() => _FocusTaskEditorDialogState();
}

class _FocusTaskEditorDialogState extends State<FocusTaskEditorDialog> {
  late final TextEditingController _titleController;
  late final TextEditingController _minutesController;
  late String _category;
  late bool _scheduled;
  DateTime? _plannedAt;
  String? _validationError;

  @override
  void initState() {
    super.initState();
    final task = widget.existingTask;
    _titleController = TextEditingController(text: task?.title ?? '');
    _minutesController = TextEditingController(text: (task?.estimatedMinutes ?? 45).toString());
    _category = task?.category ?? 'Study';
    _scheduled = widget.startWithSchedule || task?.plannedAtUtc != null;
    _plannedAt = task?.plannedAtUtc?.toLocal();
    if (_scheduled && _plannedAt == null) {
      _plannedAt = DateTime.now().add(const Duration(minutes: 30));
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _minutesController.dispose();
    super.dispose();
  }

  Future<void> _chooseTime() async {
    final initial = TimeOfDay.fromDateTime(_plannedAt ?? DateTime.now().add(const Duration(minutes: 30)));
    final selected = await showTimePicker(context: context, initialTime: initial);
    if (!mounted || selected == null) return;
    final now = DateTime.now();
    setState(() {
      _plannedAt = DateTime(now.year, now.month, now.day, selected.hour, selected.minute);
      _scheduled = true;
    });
  }

  void _save() {
    final title = _titleController.text.trim();
    final minutes = int.tryParse(_minutesController.text.trim());
    if (title.isEmpty) {
      setState(() => _validationError = 'Enter a task name.');
      return;
    }
    if (minutes == null || minutes < 1 || minutes > 600) {
      setState(() => _validationError = 'Duration must be between 1 and 600 minutes.');
      return;
    }
    final now = DateTime.now().toUtc();
    final existing = widget.existingTask;
    Navigator.pop(
      context,
      FocusTask(
        id: existing?.id,
        title: title,
        category: _category,
        estimatedMinutes: minutes,
        dayKey: existing?.dayKey ?? FocusTask.dayKeyFor(DateTime.now()),
        isCompleted: existing?.isCompleted ?? false,
        plannedAtUtc: _scheduled
            ? (_plannedAt ?? DateTime.now().add(const Duration(minutes: 30))).toUtc()
            : null,
        createdAtUtc: existing?.createdAtUtc ?? now,
        updatedAtUtc: now,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.existingTask == null ? 'Add a task' : 'Edit task'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            TextField(
              key: const ValueKey<String>('focus-task-title-field'),
              controller: _titleController,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              maxLength: 70,
              decoration: const InputDecoration(labelText: 'Task name', hintText: 'e.g. Math problem set', counterText: ''),
              onChanged: (_) {
                if (_validationError != null) setState(() => _validationError = null);
              },
            ),
            const SizedBox(height: 10),
            TextField(
              key: const ValueKey<String>('focus-task-minutes-field'),
              controller: _minutesController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Estimated duration (minutes)'),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _category,
              decoration: const InputDecoration(labelText: 'Category'),
              items: const <DropdownMenuItem<String>>[
                DropdownMenuItem(value: 'Work', child: Text('Work')),
                DropdownMenuItem(value: 'Study', child: Text('Study')),
                DropdownMenuItem(value: 'Personal', child: Text('Personal')),
                DropdownMenuItem(value: 'Homework', child: Text('Homework')),
                DropdownMenuItem(value: 'Reading', child: Text('Reading')),
              ],
              onChanged: (value) {
                if (value != null) setState(() => _category = value);
              },
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Schedule this task'),
              subtitle: const Text('Save a planned time; reminders are not enabled yet.'),
              value: _scheduled,
              onChanged: (value) => setState(() {
                _scheduled = value;
                _plannedAt ??= DateTime.now().add(const Duration(minutes: 30));
              }),
            ),
            if (_scheduled)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _chooseTime,
                  icon: const Icon(Icons.schedule_rounded),
                  label: Text(_plannedAt == null ? 'Choose time' : TimeOfDay.fromDateTime(_plannedAt!).format(context)),
                ),
              ),
            if (_validationError != null) ...<Widget>[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(_validationError!, style: const TextStyle(color: Colors.redAccent, fontSize: 11)),
              ),
            ],
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: _save, child: const Text('Save task')),
      ],
    );
  }
}
