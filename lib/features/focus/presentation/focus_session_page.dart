import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/focusora_colors.dart';
import '../../../core/widgets/focusora_horizon_visual.dart';
import '../../../core/widgets/focusora_bottom_navigation.dart';
import '../../tasks/domain/focus_task.dart';
import '../../tasks/domain/focus_task_repository.dart';
import '../application/focus_session_controller.dart';
import '../application/focus_session_notification_service.dart';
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

  Future<void> _openSessionAlertSettings() async {
    final service = ref.read(focusSessionNotificationServiceProvider);
    try {
      final enabled = await service.areNotificationsEnabled();
      if (!mounted) return;
      if (!enabled) {
        ref.read(focusSessionNotificationHintProvider.notifier).show(
              FocusSessionNotificationIssue.permissionDenied,
            );
        return;
      }

      await showModalBottomSheet<void>(
        context: context,
        useSafeArea: true,
        isScrollControlled: true,
        backgroundColor: FocusOraColors.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (_) => const _SessionAlertSettingsSheet(),
      );
    } catch (error, stackTrace) {
      debugPrint('FocusOra could not open session alert settings: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!mounted) return;
      ref.read(focusSessionNotificationHintProvider.notifier).show(
            FocusSessionNotificationIssue.schedulingFailed,
            errorText: error.toString(),
          );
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
      backgroundColor: FocusOraColors.surface,
      selectedColor: FocusOraColors.primary.withAlpha(58),
      side: BorderSide(
        color: session.mode == mode
            ? FocusOraColors.secondary.withAlpha(115)
            : Colors.white.withAlpha(22),
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      materialTapTargetSize: MaterialTapTargetSize.padded,
      labelStyle: TextStyle(
        color: session.mode == mode
            ? FocusOraColors.textPrimary
            : FocusOraColors.textSecondary,
        fontSize: 12,
        fontWeight: FontWeight.w700,
      ),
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
    final visibleStorageWarning = session.persistenceError ?? storageWarning;
    final isStopwatch = session.mode == FocusMode.stopwatch;
    final displayedSeconds = isStopwatch ? session.elapsedSeconds : session.remainingSeconds;
    final progress = session.durationSeconds <= 0
        ? 0.0
        : (session.elapsedSeconds / session.durationSeconds).clamp(0.0, 1.0).toDouble();
    final hasSession = session.sessionStartedAtUtc != null;
    final canChangeTask = !session.isComplete;
    final selectedTaskIsListed = tasks.any((task) => task.id == session.taskId);
    final menuTasks = <DropdownMenuItem<int?>>[
      const DropdownMenuItem<int?>(value: null, child: Text('No task selected')),
      if (session.taskId != null && !selectedTaskIsListed)
        DropdownMenuItem<int?>(
          value: session.taskId,
          child: Text(session.taskTitle ?? 'Previously selected task'),
        ),
      ...tasks.where((task) => task.id != null).map(
            (task) => DropdownMenuItem<int?>(
              value: task.id,
              child: Text(task.title, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ),
    ];

    return Scaffold(
      backgroundColor: FocusOraColors.background,
      appBar: AppBar(
        title: const Text('Focus'),
        actions: <Widget>[
          IconButton(
            key: const ValueKey<String>('active-focus-session-alert-settings'),
            tooltip: 'Session alert settings',
            onPressed: _openSessionAlertSettings,
            icon: const Icon(Icons.notifications_active_outlined),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 9, 20, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                Container(
                  padding: const EdgeInsets.fromLTRB(15, 13, 15, 8),
                  decoration: BoxDecoration(
                    color: FocusOraColors.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: Colors.white.withAlpha(18)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          const Expanded(
                            child: Text(
                              'FOCUSING ON',
                              style: TextStyle(
                                color: FocusOraColors.textSecondary,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.1,
                              ),
                            ),
                          ),
                          if (session.taskCategory != null)
                            Text(
                              session.taskCategory!,
                              style: const TextStyle(
                                color: FocusOraColors.secondary,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<int?>(
                        key: const ValueKey<String>('active-focus-task-selector'),
                        initialValue: session.taskId,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.symmetric(vertical: 8),
                          prefixIcon: Icon(Icons.task_alt_rounded),
                          hintText: 'Choose a task',
                        ),
                        items: menuTasks,
                        onChanged: canChangeTask ? (id) => _assignTask(id, tasks) : null,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 13),
                  decoration: BoxDecoration(
                    color: FocusOraColors.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: Colors.white.withAlpha(18)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          const Expanded(
                            child: Text(
                              'SESSION TYPE',
                              style: TextStyle(
                                color: FocusOraColors.textSecondary,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.1,
                              ),
                            ),
                          ),
                          Text(
                            session.isRunning
                                ? 'In progress'
                                : hasSession && !session.isComplete
                                    ? 'Paused'
                                    : session.isComplete
                                        ? 'Completed'
                                        : 'Ready',
                            style: TextStyle(
                              color: session.isRunning
                                  ? FocusOraColors.success
                                  : FocusOraColors.textSecondary,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        alignment: WrapAlignment.start,
                        spacing: 7,
                        runSpacing: 7,
                        children: <Widget>[
                          _modeChip(FocusMode.pomodoro, session),
                          _modeChip(FocusMode.deepFocus, session),
                          _modeChip(FocusMode.custom, session),
                          _modeChip(FocusMode.stopwatch, session),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.fromLTRB(18, 21, 18, 19),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: <Color>[
                        Color(0xFF211936),
                        Color(0xFF171523),
                        Color(0xFF12111D),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(color: FocusOraColors.secondary.withAlpha(42)),
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: FocusOraColors.primary.withAlpha(24),
                        blurRadius: 28,
                        offset: const Offset(0, 12),
                      ),
                    ],
                  ),
                  child: Column(
                    children: <Widget>[
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                        decoration: BoxDecoration(
                          color: FocusOraColors.primary.withAlpha(32),
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(color: FocusOraColors.primary.withAlpha(72)),
                        ),
                        child: Text(
                          session.mode == FocusMode.stopwatch
                              ? 'COUNT-UP SESSION'
                              : '${session.mode.label.toUpperCase()} · ${session.durationSeconds ~/ 60} MIN',
                          key: const ValueKey<String>('active-focus-mode'),
                          style: const TextStyle(
                            color: FocusOraColors.secondary,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.65,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      FocusOraHorizonVisual(progress: progress, height: 137),
                      const SizedBox(height: 5),
                      Text(
                        isStopwatch ? 'TIME ELAPSED' : 'TIME REMAINING',
                        key: const ValueKey<String>('active-focus-time-label'),
                        style: const TextStyle(
                          color: FocusOraColors.secondary,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _formatTime(displayedSeconds),
                        key: const ValueKey<String>('active-focus-countdown'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 66,
                          height: 1,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -2.4,
                          fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(height: 10),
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
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 9),
                      const FocusSessionNotificationHint(),
                      const SizedBox(height: 15),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          key: const ValueKey<String>('active-focus-pause-resume'),
                          onPressed: session.isComplete
                              ? null
                              : () {
                                  final controller = ref.read(focusSessionProvider.notifier);
                                  if (session.isRunning) {
                                    unawaited(controller.pause());
                                  } else {
                                    unawaited(
                                      startFocusSessionWithNotificationPermission(context, ref),
                                    );
                                  }
                                },
                          icon: Icon(
                            session.isRunning ? Icons.pause_rounded : Icons.play_arrow_rounded,
                          ),
                          label: Text(
                            session.isComplete
                                ? 'Session completed'
                                : session.isRunning
                                    ? 'Pause session'
                                    : hasSession
                                        ? 'Resume session'
                                        : 'Start focus session',
                          ),
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(56),
                            backgroundColor: FocusOraColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (session.note?.isNotEmpty == true) ...<Widget>[
                  const SizedBox(height: 15),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: FocusOraColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.white.withAlpha(18)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Icon(Icons.sticky_note_2_outlined,
                            color: FocusOraColors.secondary, size: 18),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              const Text(
                                'SESSION NOTE',
                                style: TextStyle(
                                  color: FocusOraColors.textSecondary,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.9,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                session.note!,
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: FocusOraColors.textPrimary,
                                  fontSize: 12,
                                  height: 1.45,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (session.persistenceError != null || visibleStorageWarning != null) ...<Widget>[
                  const SizedBox(height: 13),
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
                const SizedBox(height: 15),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const ValueKey<String>('active-focus-end-session'),
                        onPressed: hasSession && !session.isComplete ? () => _endSession(session) : null,
                        icon: const Icon(Icons.stop_rounded, size: 18),
                        label: const Text('End Session'),
                        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.tonalIcon(
                        key: const ValueKey<String>('active-focus-add-note'),
                        onPressed: hasSession && !session.isComplete ? () => _showNoteDialog(session) : null,
                        icon: const Icon(Icons.note_add_outlined, size: 18),
                        label: const Text('Add note'),
                        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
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
                    fontSize: 11,
                    height: 1.45,
                  ),
                ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: const FocusOraBottomNavigation(currentIndex: 1),
    );
  }

}

class _SessionAlertSettingsSheet extends ConsumerWidget {
  const _SessionAlertSettingsSheet();

  Future<void> _selectStyle(
    BuildContext context,
    WidgetRef ref,
    FocusSessionEndAlertStyle style,
  ) async {
    try {
      await ref.read(focusSessionEndAlertStyleProvider.notifier).select(style);
    } catch (error, stackTrace) {
      debugPrint('FocusOra could not save session alert preference: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not save your session alert preference.'),
        ),
      );
    }
  }

  Future<void> _selectNotificationStyle(
    BuildContext context,
    WidgetRef ref,
    FocusSessionNotificationStyle style,
  ) async {
    try {
      await ref
          .read(focusSessionNotificationStyleProvider.notifier)
          .select(style);
    } catch (error, stackTrace) {
      debugPrint('FocusOra could not change notification style: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not change the notification style.'),
        ),
      );
    }
  }

  Future<void> _openAndroidChannelSettings(
    BuildContext context,
    WidgetRef ref,
    FocusSessionEndAlertStyle style,
  ) async {
    try {
      await ref
          .read(focusSessionNotificationServiceProvider)
          .openEndAlertChannelSettings(style: style);
    } catch (error, stackTrace) {
      debugPrint('FocusOra could not open Android channel settings: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not open Android notification settings.'),
        ),
      );
    }
  }

  IconData _iconFor(FocusSessionEndAlertStyle style) => switch (style) {
        FocusSessionEndAlertStyle.soundAndVibration =>
          Icons.notifications_active_outlined,
        FocusSessionEndAlertStyle.soundOnly => Icons.volume_up_outlined,
        FocusSessionEndAlertStyle.vibrationOnly => Icons.vibration_rounded,
        FocusSessionEndAlertStyle.silent => Icons.notifications_off_outlined,
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedStyle = ref.watch(focusSessionEndAlertStyleProvider);
    final selectedNotificationStyle =
        ref.watch(focusSessionNotificationStyleProvider);

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: FocusOraColors.textSecondary.withAlpha(100),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Session alerts',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: FocusOraColors.textPrimary,
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 5),
          const Text(
            'Choose how FocusOra notifies you when a session ends.',
            style: TextStyle(
              color: FocusOraColors.textSecondary,
              fontSize: 12,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          RadioGroup<FocusSessionEndAlertStyle>(
            groupValue: selectedStyle,
            onChanged: (value) {
              if (value != null) {
                unawaited(_selectStyle(context, ref, value));
              }
            },
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                for (final style in FocusSessionEndAlertStyle.values)
                  ListTile(
                    key: ValueKey<String>(
                      'session-alert-style-${style.preferenceValue}',
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                    leading: Radio<FocusSessionEndAlertStyle>(value: style),
                    title: Text(
                      style.label,
                      style: TextStyle(
                        color: selectedStyle == style
                            ? FocusOraColors.textPrimary
                            : FocusOraColors.textSecondary,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    trailing: Icon(
                      _iconFor(style),
                      size: 18,
                      color: FocusOraColors.secondary,
                    ),
                    onTap: () => unawaited(_selectStyle(context, ref, style)),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Notification style',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: FocusOraColors.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 3),
          const Text(
            'Choose the layout used by an active focus notification.',
            style: TextStyle(
              color: FocusOraColors.textSecondary,
              fontSize: 12,
              height: 1.4,
            ),
          ),
          RadioGroup<FocusSessionNotificationStyle>(
            groupValue: selectedNotificationStyle,
            onChanged: (value) {
              if (value != null) {
                unawaited(_selectNotificationStyle(context, ref, value));
              }
            },
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                for (final style in FocusSessionNotificationStyle.values)
                  ListTile(
                    key: ValueKey<String>(
                      'session-notification-style-${style.preferenceValue}',
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                    leading: Radio<FocusSessionNotificationStyle>(value: style),
                    title: Text(
                      style.label,
                      style: TextStyle(
                        color: selectedNotificationStyle == style
                            ? FocusOraColors.textPrimary
                            : FocusOraColors.textSecondary,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    trailing: Icon(
                      style == FocusSessionNotificationStyle.bigTimer
                          ? Icons.timer_outlined
                          : Icons.view_agenda_outlined,
                      size: 18,
                      color: FocusOraColors.secondary,
                    ),
                    onTap: () => unawaited(
                      _selectNotificationStyle(context, ref, style),
                    ),
                  ),
              ],
            ),
          ),
          const Divider(height: 12, color: Colors.white12),
          SizedBox(
            width: double.infinity,
            child: TextButton.icon(
              onPressed: () => unawaited(
                _openAndroidChannelSettings(context, ref, selectedStyle),
              ),
              icon: const Icon(Icons.tune_rounded, size: 18),
              label: const Text('More sound options'),
            ),
          ),
        ],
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
