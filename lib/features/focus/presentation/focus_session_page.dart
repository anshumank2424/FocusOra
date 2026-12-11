import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/focusora_colors.dart';
import '../../../core/widgets/focusora_brand_lockup.dart';
import 'focus_clock_components.dart';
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

  String _modeDisplayName(FocusMode mode) => switch (mode) {
        FocusMode.deepFocus => 'Deep Work',
        FocusMode.stopwatch => 'Stopwatch',
        _ => mode.label,
      };

  Future<void> _togglePlayback(FocusSessionState session) async {
    final controller = ref.read(focusSessionProvider.notifier);
    if (session.isRunning) {
      await controller.pause();
      return;
    }

    if (session.isComplete) {
      await controller.reset();
    }
    if (!mounted) return;
    await startFocusSessionWithNotificationPermission(context, ref);
  }

  Future<void> _skipBreak(FocusSessionState session) async {
    if (!session.mode.isBreak || !session.mode.isCountdown) return;

    final controller = ref.read(focusSessionProvider.notifier);
    if (session.sessionStartedAtUtc != null && !session.isComplete) {
      await controller.finishEarly();
    }
    await controller.selectMode(FocusMode.pomodoro);
    if (!mounted) return;
    await startFocusSessionWithNotificationPermission(context, ref);
  }

  void _showSoundscapeInfo() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Ambient sound playback is not available in this build yet.'),
      ),
    );
  }

  Future<void> _openMoreOptions(
    FocusSessionState session,
    List<FocusTask> tasks,
    List<DropdownMenuItem<int?>> menuTasks,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: FocusOraColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetContext) {
        return Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            12,
            20,
            20 + MediaQuery.viewInsetsOf(sheetContext).bottom,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white.withAlpha(75),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                const Text(
                  'More Options',
                  style: TextStyle(
                    color: FocusOraColors.textPrimary,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 5),
                const Text(
                  'Manage this focus session.',
                  style: TextStyle(
                    color: FocusOraColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 18),
                const Text(
                  'FOCUSING ON',
                  style: TextStyle(
                    color: FocusOraColors.textSecondary,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 7),
                DropdownButtonFormField<int?>(
                  key: const ValueKey<String>('active-focus-task-selector'),
                  initialValue: session.taskId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.task_alt_rounded),
                    hintText: 'Choose a task',
                  ),
                  items: menuTasks,
                  onChanged: session.isComplete
                      ? null
                      : (id) {
                          _assignTask(id, tasks);
                        },
                ),
                const SizedBox(height: 12),
                ListTile(
                  key: const ValueKey<String>('active-focus-add-note'),
                  contentPadding: EdgeInsets.zero,
                  enabled: session.sessionStartedAtUtc != null &&
                      !session.isComplete,
                  leading: const Icon(
                    Icons.sticky_note_2_outlined,
                    color: FocusOraColors.secondary,
                  ),
                  title: const Text('Session note'),
                  subtitle: Text(
                    session.note?.isNotEmpty == true
                        ? 'Edit your saved note'
                        : 'Add a note to this session',
                  ),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted) _showNoteDialog(session);
                    });
                  },
                ),
                ListTile(
                  key: const ValueKey<String>('active-focus-session-alert-settings'),
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    Icons.notifications_active_outlined,
                    color: FocusOraColors.secondary,
                  ),
                  title: const Text('Session alerts'),
                  subtitle: const Text('Sound, vibration and notification style'),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted) _openSessionAlertSettings();
                    });
                  },
                ),
                if (session.persistenceError != null) ...<Widget>[
                  const SizedBox(height: 8),
                  Text(
                    session.persistenceError!,
                    style: const TextStyle(
                      color: FocusOraColors.accent,
                      fontSize: 11,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: () => Navigator.of(sheetContext).pop(),
                  child: const Text('Close'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildDrawer(BuildContext context) {
    void navigate(String route) {
      Navigator.of(context).pop();
      context.go(route);
    }

    return Drawer(
      backgroundColor: FocusOraColors.surface,
      child: SafeArea(
        child: Column(
          children: <Widget>[
            const Padding(
              padding: EdgeInsets.fromLTRB(18, 26, 18, 22),
              child: FocusOraBrandLockup(),
            ),
            const Divider(color: Colors.white12),
            ListTile(
              leading: const Icon(Icons.home_outlined),
              title: const Text('Home'),
              onTap: () => navigate('/home'),
            ),
            ListTile(
              leading: const Icon(Icons.insights_outlined),
              title: const Text('Analytics'),
              onTap: () => navigate('/analytics'),
            ),
            ListTile(
              leading: const Icon(Icons.settings_outlined),
              title: const Text('Settings'),
              onTap: () => navigate('/settings'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildClockHeader(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return Row(
          children: <Widget>[
            Builder(
              builder: (drawerContext) => FocusHeaderIconButton(
                key: const ValueKey<String>('active-focus-open-menu'),
                icon: Icons.menu_rounded,
                tooltip: 'Open navigation',
                onPressed: () => Scaffold.of(drawerContext).openDrawer(),
              ),
            ),
            Expanded(
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Image.asset(
                        'assets/branding/focusora-mark.webp',
                        width: constraints.maxWidth < 350 ? 29 : 34,
                        height: constraints.maxWidth < 350 ? 29 : 34,
                        fit: BoxFit.contain,
                        filterQuality: FilterQuality.high,
                      ),
                      const SizedBox(width: 7),
                      const Text(
                        'FocusOra',
                        textScaler: TextScaler.noScaling,
                        style: TextStyle(
                          color: FocusOraColors.textPrimary,
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        color: FocusOraColors.secondary,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            FocusHeaderIconButton(
              key: const ValueKey<String>('active-focus-open-analytics'),
              icon: Icons.equalizer_rounded,
              tooltip: 'Open Analytics',
              onPressed: () => context.go('/analytics'),
            ),
          ],
        );
      },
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
    final displayedSeconds =
        isStopwatch ? session.elapsedSeconds : session.remainingSeconds;
    final hasSession = session.sessionStartedAtUtc != null;
    final selectedTaskIsListed = tasks.any((task) => task.id == session.taskId);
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
    final durationLabel = isStopwatch
        ? 'Count up'
        : session.durationSeconds >= 3600
            ? '${session.durationSeconds ~/ 3600} hr'
            : '${session.durationSeconds ~/ 60} min';
    final statusText = session.isComplete
        ? 'Session complete.'
        : session.isRunning
            ? 'Stay with one task.'
            : hasSession
                ? 'Your session is paused.'
                : isStopwatch
                    ? 'COUNT-UP SESSION'
                    : 'Begin when you are ready.';

    return Scaffold(
      backgroundColor: FocusOraColors.background,
      drawer: _buildDrawer(context),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxWidth < 370;
            final horizonSpace = (constraints.maxHeight * 0.22)
                .clamp(135.0, 220.0)
                .toDouble();

            return SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Stack(
                  children: <Widget>[
                    const Positioned.fill(child: CosmicFocusBackdrop()),
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        compact ? 15 : 19,
                        11,
                        compact ? 15 : 19,
                        18,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          _buildClockHeader(context),
                          const SizedBox(height: 18),
                          Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 9,
                            runSpacing: 9,
                            children: <Widget>[
                              FocusGlassPill(
                                key: const ValueKey<String>(
                                  'active-focus-mode-selector',
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 13,
                                  vertical: 2,
                                ),
                                child: DropdownButtonHideUnderline(
                                  child: MediaQuery(
                                    data: MediaQuery.of(context).copyWith(
                                      textScaler: TextScaler.noScaling,
                                    ),
                                    child: DropdownButton<FocusMode>(
                                    value: session.mode,
                                    isDense: true,
                                    icon: const Icon(
                                      Icons.keyboard_arrow_down_rounded,
                                      color: FocusOraColors.textSecondary,
                                    ),
                                    dropdownColor: FocusOraColors.surface,
                                    style: const TextStyle(
                                      color: FocusOraColors.textPrimary,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                    items: FocusMode.values.map((mode) {
                                      return DropdownMenuItem<FocusMode>(
                                        value: mode,
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: <Widget>[
                                            Icon(
                                              mode.isBreak
                                                  ? Icons.self_improvement_rounded
                                                  : mode == FocusMode.stopwatch
                                                      ? Icons.timer_outlined
                                                      : Icons.circle,
                                              size: 13,
                                              color: FocusOraColors.secondary,
                                            ),
                                            const SizedBox(width: 8),
                                            Text(_modeDisplayName(mode)),
                                          ],
                                        ),
                                      );
                                    }).toList(growable: false),
                                      onChanged: session.isRunning
                                          ? null
                                          : (mode) {
                                              if (mode != null) {
                                                _selectMode(mode);
                                              }
                                            },
                                    ),
                                  ),
                                ),
                              ),
                              FocusGlassPill(
                                key: const ValueKey<String>(
                                  'active-focus-duration-selector',
                                ),
                                onTap: session.isRunning
                                    ? null
                                    : () => _selectMode(FocusMode.custom),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    const Icon(
                                      Icons.timer_outlined,
                                      color: FocusOraColors.textSecondary,
                                      size: 18,
                                    ),
                                    const SizedBox(width: 7),
                                    Text(
                                      durationLabel,
                                      style: const TextStyle(
                                        color: FocusOraColors.textPrimary,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          SizedBox(height: horizonSpace),
                          Text(
                            'FOCUSING FOR',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: FocusOraColors.secondary.withAlpha(225),
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 2.1,
                            ),
                          ),
                          const SizedBox(height: 9),
                          Semantics(
                            key: const ValueKey<String>(
                              'active-focus-countdown',
                            ),
                            label: 'Focus timer',
                            value: _formatTime(displayedSeconds),
                            child: FlipClock(seconds: displayedSeconds),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            statusText,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: FocusOraColors.textSecondary,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.45,
                            ),
                          ),
                          if (session.taskTitle?.isNotEmpty == true) ...<Widget>[
                            const SizedBox(height: 5),
                            Text(
                              session.taskTitle!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: FocusOraColors.secondary,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                          const SizedBox(height: 17),
                          Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: compact ? 13 : 19,
                              vertical: 14,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xB5282146),
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(
                                color: FocusOraColors.secondary.withAlpha(75),
                              ),
                              boxShadow: <BoxShadow>[
                                BoxShadow(
                                  color: FocusOraColors.primary.withAlpha(23),
                                  blurRadius: 17,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                            ),
                            child: Row(
                              children: <Widget>[
                                const Text(
                                  '“',
                                  style: TextStyle(
                                    color: FocusOraColors.secondary,
                                    fontSize: 32,
                                    height: 0.8,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(width: 9),
                                const Expanded(
                                  child: Text(
                                    'Discipline is choosing between what you want now and what you want most.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: FocusOraColors.textPrimary,
                                      fontSize: 12,
                                      fontStyle: FontStyle.italic,
                                      height: 1.45,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 24),
                          Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: compact ? 12 : 21,
                              vertical: 13,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xA9292646),
                              borderRadius: BorderRadius.circular(34),
                              border: Border.all(
                                color: Colors.white.withAlpha(48),
                              ),
                              boxShadow: <BoxShadow>[
                                BoxShadow(
                                  color: FocusOraColors.primary.withAlpha(22),
                                  blurRadius: 20,
                                  offset: const Offset(0, 8),
                                ),
                              ],
                            ),
                            child: MediaQuery(
                              data: MediaQuery.of(context).copyWith(
                                textScaler: TextScaler.noScaling,
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: <Widget>[
                                  FocusControlButton(
                                  key: const ValueKey<String>(
                                    'active-focus-end-session',
                                  ),
                                  icon: Icons.stop_rounded,
                                  label: 'Stop',
                                  enabled: hasSession && !session.isComplete,
                                  onPressed: () => _endSession(session),
                                ),
                                FocusControlButton(
                                  key: const ValueKey<String>(
                                    'active-focus-pause-resume',
                                  ),
                                  icon: Icons.play_arrow_rounded,
                                  label: session.isComplete
                                      ? 'Restart'
                                      : hasSession
                                          ? 'Resume'
                                          : 'Start',
                                  primary: true,
                                  enabled: !session.isRunning,
                                  onPressed: () => _togglePlayback(session),
                                ),
                                FocusControlButton(
                                  key: const ValueKey<String>(
                                    'active-focus-pause',
                                  ),
                                  icon: Icons.pause_rounded,
                                  label: 'Pause',
                                  enabled: session.isRunning,
                                  onPressed: () => ref
                                      .read(focusSessionProvider.notifier)
                                      .pause(),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xB523203E),
                              borderRadius: BorderRadius.circular(25),
                              border: Border.all(
                                color: FocusOraColors.secondary.withAlpha(53),
                              ),
                            ),
                            child: Row(
                              children: <Widget>[
                                FocusBottomAction(
                                  key: const ValueKey<String>(
                                    'active-focus-skip-break',
                                  ),
                                  icon: Icons.timer_outlined,
                                  label: 'Skip Break',
                                  enabled: session.mode.isBreak &&
                                      hasSession &&
                                      !session.isComplete,
                                  onTap: () => _skipBreak(session),
                                ),
                                Container(
                                  width: 1,
                                  height: 48,
                                  color: Colors.white.withAlpha(25),
                                ),
                                FocusBottomAction(
                                  key: const ValueKey<String>(
                                    'active-focus-soundscape',
                                  ),
                                  icon: Icons.graphic_eq_rounded,
                                  label: 'Soundscape',
                                  enabled: true,
                                  onTap: _showSoundscapeInfo,
                                ),
                                Container(
                                  width: 1,
                                  height: 48,
                                  color: Colors.white.withAlpha(25),
                                ),
                                FocusBottomAction(
                                  key: const ValueKey<String>(
                                    'active-focus-more-options',
                                  ),
                                  icon: Icons.auto_awesome_rounded,
                                  label: 'More Options',
                                  onTap: () => _openMoreOptions(
                                    session,
                                    tasks,
                                    menuTasks,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 13),
                          const FocusSessionNotificationHint(),
                          if (visibleStorageWarning != null) ...<Widget>[
                            const SizedBox(height: 9),
                            Text(
                              visibleStorageWarning,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: FocusOraColors.accent,
                                fontSize: 10,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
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
