import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/focusora_colors.dart';
import '../../tasks/domain/focus_task.dart';
import '../../tasks/domain/focus_task_repository.dart';
import '../application/focus_session_controller.dart';
import '../domain/focus_session_repository.dart';

class FocusSessionPage extends ConsumerStatefulWidget {
  const FocusSessionPage({super.key, this.initialMode});

  final FocusMode? initialMode;

  @override
  ConsumerState<FocusSessionPage> createState() => _FocusSessionPageState();
}

class _FocusSessionPageState extends ConsumerState<FocusSessionPage> {
  @override
  void initState() {
    super.initState();
    final initialMode = widget.initialMode;
    if (initialMode != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final current = ref.read(focusSessionProvider);
        if (!current.isRunning && current.sessionStartedAtUtc == null) {
          unawaited(
            ref.read(focusSessionProvider.notifier).selectMode(initialMode),
          );
        }
      });
    }
  }

  Future<void> _selectMode(FocusMode mode) async {
    final controller = ref.read(focusSessionProvider.notifier);
    if (mode != FocusMode.custom) {
      await controller.selectMode(mode);
      return;
    }

    final minutes = await showDialog<int>(
      context: context,
      builder: (_) => const _CustomDurationDialog(),
    );
    if (!mounted || minutes == null) return;
    await controller.setCustomDuration(minutes);
  }

  Widget _modeChip(FocusMode mode, FocusSessionState session) {
    return ChoiceChip(
      label: Text(mode.label),
      selected: session.mode == mode,
      onSelected: session.isRunning ? null : (_) => unawaited(_selectMode(mode)),
      visualDensity: VisualDensity.compact,
      labelStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
    );
  }

  String _formatTime(int seconds) {
    final safeSeconds = math.max(0, seconds);
    final minutes = safeSeconds ~/ 60;
    final remainder = safeSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${remainder.toString().padLeft(2, '0')}';
  }

  Future<void> _showNoteDialog(FocusSessionState session) async {
    final note = await showDialog<String>(
      context: context,
      builder: (_) => _SessionNoteDialog(initialNote: session.note ?? ''),
    );
    if (!mounted || note == null) return;

    await ref.read(focusSessionProvider.notifier).saveSessionNote(note);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Session note saved.')),
    );
  }

  Future<void> _endSession(FocusSessionState session) async {
    if (session.sessionStartedAtUtc == null || session.isComplete) return;

    final elapsed = _formatTime(session.elapsedSeconds);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('End this session?'),
        content: Text(
          session.mode.isBreak
              ? 'Your recorded break time will be $elapsed. This session will be saved in your history.'
              : 'Your recorded focus time will be $elapsed. This session will be saved in your history.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Keep focusing'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('End session'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;

    final controller = ref.read(focusSessionProvider.notifier);
    if (session.mode == FocusMode.stopwatch) {
      await controller.finishStopwatch();
    } else {
      await controller.finishEarly();
    }
  }

  void _assignTask(
    int? id,
    List<FocusTask> tasks,
  ) {
    final controller = ref.read(focusSessionProvider.notifier);
    if (id == null) {
      unawaited(controller.assignTask());
      return;
    }

    FocusTask? task;
    for (final candidate in tasks) {
      if (candidate.id == id) {
        task = candidate;
        break;
      }
    }
    if (task == null) return;

    unawaited(
      controller.assignTask(
        taskId: task.id,
        taskTitle: task.title,
        taskCategory: task.category,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(focusSessionProvider);
    final tasksAsync = ref.watch(todayFocusTasksProvider);
    final tasks = tasksAsync.maybeWhen(
      data: (items) => items,
      orElse: () => <FocusTask>[],
    );
    final storageWarning = ref.watch(storageWarningProvider);
    final visibleStorageWarning =
        session.persistenceError ?? storageWarning;

    final isStopwatch = session.mode == FocusMode.stopwatch;
    final displayedSeconds =
        isStopwatch ? session.elapsedSeconds : session.remainingSeconds;
    final progress = session.durationSeconds <= 0
        ? 0.0
        : (session.elapsedSeconds / session.durationSeconds)
            .clamp(0.0, 1.0)
            .toDouble();

    final hasSession = session.sessionStartedAtUtc != null;
    final canChangeTask = !session.isComplete;
    final selectedTaskIsListed =
        tasks.any((task) => task.id == session.taskId);
    final menuTasks = <DropdownMenuItem<int?>>[
      const DropdownMenuItem<int?>(
        value: null,
        child: Text('No task selected'),
      ),
      if (session.taskId != null && !selectedTaskIsListed)
        DropdownMenuItem<int?>(
          value: session.taskId,
          child: Text(session.taskTitle ?? 'Previously selected task'),
        ),
      ...tasks.where((task) => task.id != null).map(
            (task) => DropdownMenuItem<int?>(
              value: task.id,
              child: Text(
                task.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
    ];

    return Scaffold(
      backgroundColor: FocusOraColors.background,
      appBar: AppBar(
        centerTitle: true,
        title: const Text(
          'Focus',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 12, 22, 25),
              child: Column(
                children: <Widget>[
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'CURRENT TASK',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: FocusOraColors.textSecondary,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.25,
                          ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    key: const ValueKey<String>('active-focus-task-selector'),
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: FocusOraColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.white.withAlpha(19)),
                    ),
                    child: DropdownButtonFormField<int?>(
                      key: ValueKey<String>('active-focus-task-dropdown-${session.taskId ?? 'none'}'),
                      initialValue: session.taskId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        border: InputBorder.none,
                        prefixIcon: Icon(Icons.task_alt_rounded),
                        hintText: 'Choose a task',
                      ),
                      items: menuTasks,
                      onChanged: canChangeTask
                          ? (id) => _assignTask(id, tasks)
                          : null,
                    ),
                  ),
                  if (session.taskCategory != null) ...<Widget>[
                    const SizedBox(height: 7),
                    Text(
                      session.taskCategory!,
                      style: const TextStyle(
                        color: FocusOraColors.textSecondary,
                        fontSize: 11,
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 7,
                    runSpacing: 5,
                    children: <Widget>[
                      _modeChip(FocusMode.pomodoro, session),
                      _modeChip(FocusMode.deepFocus, session),
                      _modeChip(FocusMode.custom, session),
                      _modeChip(FocusMode.stopwatch, session),
                    ],
                  ),
                  const SizedBox(height: 19),
                  Text(
                    session.mode == FocusMode.stopwatch
                        ? 'COUNT-UP SESSION'
                        : '${session.mode.label.toUpperCase()} · ${session.durationSeconds ~/ 60} MINUTES',
                    style: const TextStyle(
                      color: FocusOraColors.textSecondary,
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.15,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: FocusOraColors.primary.withAlpha(28),
                      borderRadius: BorderRadius.circular(30),
                      border: Border.all(
                        color: FocusOraColors.primary.withAlpha(90),
                      ),
                    ),
                    child: Text(
                      session.mode.label,
                      key: const ValueKey<String>('active-focus-mode'),
                      style: const TextStyle(
                        color: FocusOraColors.secondary,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                  const SizedBox(height: 19),
                  Text(
                    _formatTime(displayedSeconds),
                    key: const ValueKey<String>('active-focus-countdown'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 68,
                      height: 1,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -2.3,
                      fontFeatures: <FontFeature>[
                        FontFeature.tabularFigures(),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    session.isComplete
                        ? 'Session complete.'
                        : session.isRunning
                            ? 'Stay with one task.'
                            : hasSession
                                ? 'Your session is paused.'
                                : 'Begin when you are ready.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: FocusOraColors.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 5),
                  _MountainFocusArtwork(
                    height: 166,
                    progress: progress,
                  ),
                  const SizedBox(height: 2),
                  Container(
                    width: 88,
                    height: 88,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: <BoxShadow>[
                        BoxShadow(
                          color: FocusOraColors.primary.withAlpha(75),
                          blurRadius: 30,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: FilledButton(
                      key: const ValueKey<String>('active-focus-pause-resume'),
                      onPressed: session.isComplete
                          ? null
                          : () {
                              final controller =
                                  ref.read(focusSessionProvider.notifier);
                              if (session.isRunning) {
                                unawaited(controller.pause());
                              } else {
                                unawaited(controller.start());
                              }
                            },
                      style: FilledButton.styleFrom(
                        backgroundColor: FocusOraColors.primary,
                        shape: const CircleBorder(),
                        padding: EdgeInsets.zero,
                      ),
                      child: Icon(
                        session.isRunning
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        size: 39,
                      ),
                    ),
                  ),
                  if (session.note?.isNotEmpty == true) ...<Widget>[
                    const SizedBox(height: 18),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(13),
                      decoration: BoxDecoration(
                        color: FocusOraColors.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.white.withAlpha(16)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          const Icon(
                            Icons.sticky_note_2_outlined,
                            color: FocusOraColors.secondary,
                            size: 17,
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Text(
                              session.note!,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: FocusOraColors.textSecondary,
                                fontSize: 11,
                                height: 1.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (session.persistenceError != null ||
                      visibleStorageWarning != null) ...<Widget>[
                    const SizedBox(height: 14),
                    Text(
                      visibleStorageWarning!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: FocusOraColors.accent,
                        fontSize: 11,
                        height: 1.4,
                      ),
                    ),
                  ],
                  const SizedBox(height: 23),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: OutlinedButton.icon(
                          key: const ValueKey<String>('active-focus-end-session'),
                          onPressed: hasSession && !session.isComplete
                              ? () => _endSession(session)
                              : null,
                          icon: const Icon(Icons.stop_rounded),
                          label: const Text('End Session'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton.tonalIcon(
                          key: const ValueKey<String>('active-focus-add-note'),
                          onPressed: hasSession && !session.isComplete
                              ? () => _showNoteDialog(session)
                              : null,
                          icon: const Icon(Icons.note_add_outlined),
                          label: const Text('Add Note'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 13),
                  Text(
                    session.isComplete
                        ? 'Your completed session is saved in local history.'
                        : 'Your session and any saved note stay on this device.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: FocusOraColors.textSecondary,
                      fontSize: 10,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SessionNoteDialog extends StatefulWidget {
  const _SessionNoteDialog({required this.initialNote});

  final String initialNote;

  @override
  State<_SessionNoteDialog> createState() => _SessionNoteDialogState();
}

class _SessionNoteDialogState extends State<_SessionNoteDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialNote);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Session note'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLength: 500,
        maxLines: 4,
        minLines: 3,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(
          hintText: 'What did you work on or learn?',
          border: OutlineInputBorder(),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _controller.text.trim()),
          child: const Text('Save note'),
        ),
      ],
    );
  }
}

class _MountainFocusArtwork extends StatelessWidget {
  const _MountainFocusArtwork({
    required this.height,
    required this.progress,
  });

  final double height;
  final double progress;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: height,
      child: CustomPaint(
        painter: _MountainFocusPainter(progress: progress),
      ),
    );
  }
}

class _MountainFocusPainter extends CustomPainter {
  const _MountainFocusPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final glowBounds = Rect.fromCenter(
      center: Offset(size.width * 0.5, size.height * 0.55),
      width: size.width * 0.8,
      height: size.height * 0.8,
    );
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            FocusOraColors.primary.withAlpha(55),
            FocusOraColors.background.withAlpha(0),
          ],
        ).createShader(glowBounds),
    );

    void drawMountain({
      required List<Offset> points,
      required Color color,
    }) {
      final path = Path()..moveTo(points.first.dx * size.width, points.first.dy * size.height);
      for (final point in points.skip(1)) {
        path.lineTo(point.dx * size.width, point.dy * size.height);
      }
      path
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height)
        ..close();
      canvas.drawPath(path, Paint()..color = color);
    }

    drawMountain(
      points: const <Offset>[
        Offset(0, .72), Offset(.14, .53), Offset(.24, .68),
        Offset(.39, .39), Offset(.52, .67), Offset(.68, .48),
        Offset(.83, .68), Offset(.94, .54), Offset(1, .71),
      ],
      color: const Color(0xFF271A4C).withAlpha(205),
    );
    drawMountain(
      points: const <Offset>[
        Offset(0, .84), Offset(.17, .64), Offset(.31, .82),
        Offset(.49, .57), Offset(.65, .82), Offset(.82, .62),
        Offset(1, .84),
      ],
      color: const Color(0xFF17142F).withAlpha(240),
    );

    final horizonY = size.height * .82;
    final line = Paint()
      ..color = FocusOraColors.secondary.withAlpha((65 + progress * 75).round())
      ..strokeWidth = 1.2
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5);
    canvas.drawLine(
      Offset(size.width * .12, horizonY),
      Offset(size.width * .88, horizonY),
      line,
    );
  }

  @override
  bool shouldRepaint(covariant _MountainFocusPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

class _CustomDurationDialog extends StatefulWidget {
  const _CustomDurationDialog();

  @override
  State<_CustomDurationDialog> createState() => _CustomDurationDialogState();
}

class _CustomDurationDialogState extends State<_CustomDurationDialog> {
  late final TextEditingController _inputController;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _inputController = TextEditingController(text: '45');
  }

  void _submit() {
    final minutes = int.tryParse(_inputController.text.trim());
    if (minutes == null || minutes < 1 || minutes > 180) {
      setState(() => _errorText = 'Enter a whole number from 1 to 180.');
      return;
    }
    Navigator.of(context).pop(minutes);
  }

  @override
  void dispose() {
    _inputController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Custom focus duration'),
      content: TextField(
        controller: _inputController,
        autofocus: true,
        keyboardType: TextInputType.number,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _submit(),
        onChanged: (_) {
          if (_errorText != null) setState(() => _errorText = null);
        },
        decoration: InputDecoration(
          labelText: 'Minutes',
          helperText: _errorText == null
              ? 'Choose between 1 and 180 minutes.'
              : null,
          errorText: _errorText,
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('Set timer'),
        ),
      ],
    );
  }
}
