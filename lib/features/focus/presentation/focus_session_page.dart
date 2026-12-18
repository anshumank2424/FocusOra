import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/focusora_colors.dart';
import '../../../core/widgets/focusora_brand_lockup.dart';
import '../../../core/widgets/focusora_reference_ui.dart'
    show FocusOraDigitalTimer, FocusOraReferenceButton;
import 'focus_clock_components.dart';
import '../../../ui/widgets/scene_layout.dart';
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

  Widget _buildClockHeader(BuildContext context, double scale) {
    return Row(
      children: <Widget>[
        Builder(
          builder: (drawerContext) => FocusHeaderIconButton(
            key: const ValueKey<String>('active-focus-open-menu'),
            size: 48 * scale,
            radius: 16 * scale,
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
                    width: 32 * scale,
                    height: 32 * scale,
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.high,
                  ),
                  SizedBox(width: 7 * scale),
                  Text(
                    'FocusOra',
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                      color: FocusOraColors.textPrimary,
                      fontFamily: 'Inter',
                      fontSize: 19 * scale,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.45,
                    ),
                  ),
                  SizedBox(width: 3 * scale),
                  Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: const Color(0xFFE9D5FF),
                    size: 21 * scale,
                  ),
                ],
              ),
            ),
          ),
        ),
        FocusHeaderIconButton(
          key: const ValueKey<String>('active-focus-open-analytics'),
          size: 46 * scale,
          radius: 14 * scale,
          icon: Icons.bar_chart_rounded,
          tooltip: 'Open Analytics',
          onPressed: () => context.go('/analytics'),
        ),
      ],
    );
  }

  Widget _buildPortraitSideControl({
    required Key key,
    required IconData icon,
    required String label,
    required bool enabled,
    required VoidCallback onPressed,
  }) {
    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: KeyedSubtree(
        key: key,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            FocusGlass(
              radius: 23.35,
              padding: EdgeInsets.zero,
              child: SizedBox(
                width: 46.7,
                height: 46.7,
                child: IconButton(
                  onPressed: enabled ? onPressed : null,
                  tooltip: label,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: 46.7,
                    height: 46.7,
                  ),
                  splashRadius: 23.35,
                  icon: Icon(
                    icon,
                    color: Colors.white,
                    size: 18,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              textScaler: TextScaler.noScaling,
              style: const TextStyle(
                color: Colors.white,
                fontFamily: 'Inter',
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPortraitFocusLayout({
    required BuildContext context,
    required FocusSessionState session,
    required int displayedSeconds,
    required double progress,
    required bool hasSession,
    required String durationLabel,
    required String? visibleStorageWarning,
    required List<FocusTask> tasks,
    required List<DropdownMenuItem<int?>> menuTasks,
  }) {
    final pad = MediaQuery.paddingOf(context);

    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        Positioned.fill(
          child: Image.asset(
            'assets/images/bg_focus.webp',
            fit: BoxFit.cover,
            alignment: Alignment.topCenter,
            filterQuality: FilterQuality.high,
            gaplessPlayback: true,
          ),
        ),
        Positioned.fill(
          child: CosmicFocusBackdrop(
            progress: progress,
            horizonFactor: 0.40,
          ),
        ),
        Positioned.fill(
          child: Padding(
            padding: EdgeInsets.only(top: pad.top, bottom: pad.bottom),
            child: DesignCanvas(
              designWidth: 390,
              designHeight: 844,
              maxTextScale: 1.15,
              child: _buildPortraitFocusCanvas(
                context: context,
                session: session,
                displayedSeconds: displayedSeconds,
                hasSession: hasSession,
                durationLabel: durationLabel,
                visibleStorageWarning: visibleStorageWarning,
                tasks: tasks,
                menuTasks: menuTasks,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPortraitFocusCanvas({
    required BuildContext context,
    required FocusSessionState session,
    required int displayedSeconds,
    required bool hasSession,
    required String durationLabel,
    required String? visibleStorageWarning,
    required List<FocusTask> tasks,
    required List<DropdownMenuItem<int?>> menuTasks,
  }) {
    final caption = session.isComplete
        ? 'SESSION COMPLETE'
        : session.mode == FocusMode.stopwatch
            ? 'COUNT-UP SESSION'
            : hasSession && !session.isRunning
                ? 'SESSION PAUSED'
                : 'FOCUSING FOR';
    final primaryLabel = session.isRunning
        ? 'Pause'
        : session.isComplete
            ? 'Restart'
            : hasSession
                ? 'Resume'
                : 'Start';
    final primaryIcon = session.isRunning
        ? Icons.pause_rounded
        : Icons.play_arrow_rounded;

    return Stack(
      fit: StackFit.expand,
      clipBehavior: Clip.none,
      children: <Widget>[
        Positioned(
          top: 8,
          left: 16,
          right: 16,
          height: 48,
          child: _buildClockHeader(context, 1),
        ),
        Positioned(
          top: 63,
          left: 48,
          width: 178,
          height: 42,
          child: FocusGlassPill(
            key: const ValueKey<String>('active-focus-mode-selector'),
            radius: 21,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<FocusMode>(
                value: session.mode,
                isDense: true,
                isExpanded: true,
                icon: const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: Color(0xFFE9D5FF),
                  size: 14,
                ),
                dropdownColor: FocusOraColors.surface,
                borderRadius: BorderRadius.circular(14),
                style: const TextStyle(
                  color: FocusOraColors.textPrimary,
                  fontFamily: 'Inter',
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
                items: FocusMode.values.map((mode) {
                  return DropdownMenuItem<FocusMode>(
                    value: mode,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Container(
                          width: 9,
                          height: 9,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: Color(0xFFE9D5FF),
                            boxShadow: <BoxShadow>[
                              BoxShadow(
                                color: Color(0xAAE9D5FF),
                                blurRadius: 7,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        Flexible(child: Text(_modeDisplayName(mode))),
                      ],
                    ),
                  );
                }).toList(growable: false),
                onChanged: session.isRunning
                    ? null
                    : (mode) {
                        if (mode != null) _selectMode(mode);
                      },
              ),
            ),
          ),
        ),
        Positioned(
          top: 63,
          left: 230,
          width: 112,
          height: 42,
          child: FocusGlassPill(
            key: const ValueKey<String>('active-focus-duration-selector'),
            radius: 21,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            onTap: session.isRunning
                ? null
                : () => _selectMode(FocusMode.custom),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const Icon(
                    Icons.timer_outlined,
                    color: Color(0xFFE9D5FF),
                    size: 16,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    durationLabel,
                    textScaler: TextScaler.noScaling,
                    style: const TextStyle(
                      color: FocusOraColors.textPrimary,
                      fontFamily: 'Inter',
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Positioned(
          top: 354,
          left: 0,
          right: 0,
          height: 16,
          child: Text(
            caption,
            textAlign: TextAlign.center,
            textScaler: TextScaler.noScaling,
            style: TextStyle(
              color: const Color(0xE6A78BFA),
              fontFamily: 'Inter',
              fontSize: 12,
              fontWeight: FontWeight.w600,
              letterSpacing: caption == 'FOCUSING FOR' ? 3.2 : 0.2,
            ),
          ),
        ),
        Positioned(
          top: 372,
          left: 0,
          right: 0,
          height: 102,
          child: Semantics(
            key: const ValueKey<String>('active-focus-countdown'),
            label: 'Focus timer',
            value: _formatTime(displayedSeconds),
            child: ExcludeSemantics(
              child: Center(
                child: FocusOraDigitalTimer(
                  value: _formatTime(displayedSeconds),
                  fontSize: 64,
                  label: 'Focus timer',
                ),
              ),
            ),
          ),
        ),
        Positioned(
          top: 480,
          left: 36,
          width: 318,
          height: 62,
          child: FocusGlass(
            radius: 28,
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                const Text(
                  '“',
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                    color: Color(0xFFE9D5FF),
                    fontFamily: 'Inter',
                    fontSize: 28,
                    height: 0.9,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(width: 6),
                const Expanded(
                  child: Text(
                    'Discipline is choosing between what you want now and what you want most.',
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                      color: Color(0xFFD8CCF5),
                      fontFamily: 'Inter',
                      fontSize: 14,
                      fontStyle: FontStyle.italic,
                      fontWeight: FontWeight.w400,
                      height: 1.18,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Positioned(
          top: 555,
          left: 20,
          width: 350,
          height: 112,
          child: FocusGlass(
            radius: 56,
            padding: EdgeInsets.zero,
            child: const SizedBox.expand(),
          ),
        ),
        Positioned(
          left: 60,
          top: 588,
          child: _buildPortraitSideControl(
            key: const ValueKey<String>('active-focus-end-session'),
            icon: Icons.stop_rounded,
            label: 'Stop',
            enabled: hasSession && !session.isComplete,
            onPressed: () => _endSession(session),
          ),
        ),
        Positioned(
          left: 144,
          top: 560,
          width: 102,
          height: 102,
          child: Semantics(
            label: primaryLabel,
            button: true,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                key: const ValueKey<String>('active-focus-pause-resume'),
                onTap: () => _togglePlayback(session),
                borderRadius: BorderRadius.circular(51),
                child: Container(
                  width: 102,
                  height: 102,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: const Color(0x40FFFFFF),
                      width: 1.5,
                    ),
                    boxShadow: const <BoxShadow>[
                      BoxShadow(
                        color: Color(0x557C3AED),
                        blurRadius: 18,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                  child: Center(
                    child: Container(
                      width: 84,
                      height: 84,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const RadialGradient(
                          center: Alignment(-0.25, -0.32),
                          radius: 0.95,
                          colors: <Color>[
                            Color(0xFFA78BFA),
                            Color(0xFF6D28D9),
                            Color(0xFF4C1D95),
                          ],
                          stops: <double>[0, 0.55, 1],
                        ),
                        boxShadow: const <BoxShadow>[
                          BoxShadow(
                            color: Color(0x997C3AED),
                            blurRadius: 18,
                            spreadRadius: 1,
                          ),
                        ],
                      ),
                      child: Icon(
                        primaryIcon,
                        color: Colors.white,
                        size: 38,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: 280,
          top: 588,
          child: _buildPortraitSideControl(
            key: const ValueKey<String>('active-focus-pause'),
            icon: Icons.pause_rounded,
            label: 'Pause',
            enabled: session.isRunning,
            onPressed: () => ref
                .read(focusSessionProvider.notifier)
                .pause(),
          ),
        ),
        Positioned(
          top: 710,
          left: 13.5,
          width: 363.5,
          height: 72,
          child: FocusGlass(
            radius: 28,
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
            child: Row(
              children: <Widget>[
                FocusBottomAction(
                  key: const ValueKey<String>('active-focus-skip-break'),
                  icon: Icons.timer_outlined,
                  label: 'Skip Break',
                  enabled: session.mode.isBreak &&
                      hasSession &&
                      !session.isComplete,
                  scale: 1.05,
                  onTap: () => _skipBreak(session),
                  bottomPadding: 4,
                ),
                Container(
                  width: 1,
                  height: 28,
                  color: Colors.white.withAlpha(30),
                ),
                FocusBottomAction(
                  key: const ValueKey<String>('active-focus-soundscape'),
                  icon: Icons.graphic_eq_rounded,
                  label: 'Soundscape',
                  showChevron: true,
                  enabled: true,
                  scale: 1.05,
                  onTap: _showSoundscapeInfo,
                  bottomPadding: 4,
                ),
                Container(
                  width: 1,
                  height: 28,
                  color: Colors.white.withAlpha(30),
                ),
                FocusBottomAction(
                  key: const ValueKey<String>('active-focus-more-options'),
                  icon: Icons.auto_awesome_rounded,
                  label: 'More Options',
                  enabled: true,
                  scale: 1.05,
                  onTap: () => _openMoreOptions(
                    session,
                    tasks,
                    menuTasks,
                  ),
                  bottomPadding: 4,
                ),
              ],
            ),
          ),
        ),
        Positioned(
          top: 112,
          left: 15,
          right: 15,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const FocusSessionNotificationHint(),
              if (visibleStorageWarning != null) ...<Widget>[
                const SizedBox(height: 4),
                Text(
                  visibleStorageWarning,
                  textAlign: TextAlign.center,
                  textScaler: TextScaler.noScaling,
                  style: const TextStyle(
                    color: FocusOraColors.accent,
                    fontFamily: 'Inter',
                    fontSize: 10,
                    height: 1.25,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBreakSessionLayout({
    required BuildContext context,
    required FocusSessionState session,
    required int displayedSeconds,
    required double progress,
    required bool hasSession,
    required String? visibleStorageWarning,
    required List<FocusTask> tasks,
    required List<DropdownMenuItem<int?>> menuTasks,
  }) {
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        Positioned.fill(
          child: Image.asset(
            'assets/images/bg_focus.webp',
            fit: BoxFit.cover,
            alignment: Alignment.topCenter,
            filterQuality: FilterQuality.high,
            gaplessPlayback: true,
          ),
        ),
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: <double>[0, .42, .78, 1],
                colors: <Color>[
                  Color(0x16080518),
                  Color(0x36080518),
                  Color(0xC9080711),
                  Color(0xFF080711),
                ],
              ),
            ),
          ),
        ),
        Positioned.fill(
          child: CosmicFocusBackdrop(
            progress: progress,
            horizonFactor: 0.41,
            progressColors: const <Color>[
              Color(0xFFE77ACD),
              Color(0xFFFFC5EA),
            ],
          ),
        ),
        SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final scale = math
                  .min(
                    constraints.maxWidth / 390,
                    constraints.maxHeight / 844,
                  )
                  .clamp(0.78, 1.08)
                  .toDouble();
              final width = math.min(constraints.maxWidth, 430.0);

              return Center(
                child: SizedBox(
                  width: width,
                  child: SingleChildScrollView(
                    padding: EdgeInsets.symmetric(
                      horizontal: 18 * scale,
                      vertical: 8 * scale,
                    ),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: constraints.maxHeight - 16 * scale,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          SizedBox(
                            height: 46 * scale,
                            child: Row(
                              children: <Widget>[
                                FocusHeaderIconButton(
                                  key: const ValueKey<String>(
                                    'active-break-back',
                                  ),
                                  size: 42 * scale,
                                  radius: 14 * scale,
                                  icon: Icons.arrow_back_rounded,
                                  tooltip: 'Back to Home',
                                  onPressed: () => context.go('/home'),
                                ),
                                Expanded(
                                  child: Text(
                                    'Short Break',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: FocusOraColors.textPrimary,
                                      fontFamily: 'Inter',
                                      fontSize: 16 * scale,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                FocusHeaderIconButton(
                                  key: const ValueKey<String>(
                                    'active-focus-more-options',
                                  ),
                                  size: 42 * scale,
                                  radius: 14 * scale,
                                  icon: Icons.more_vert_rounded,
                                  tooltip: 'More session options',
                                  onPressed: () => _openMoreOptions(
                                    session,
                                    tasks,
                                    menuTasks,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          SizedBox(height: constraints.maxHeight * .105),
                          Text(
                            '☕',
                            textScaler: TextScaler.noScaling,
                            style: TextStyle(fontSize: 34 * scale, height: 1),
                          ),
                          SizedBox(height: 7 * scale),
                          Semantics(
                            key: const ValueKey<String>(
                              'active-focus-countdown',
                            ),
                            label: 'Break timer',
                            value: _formatTime(displayedSeconds),
                            child: ExcludeSemantics(
                              child: FocusOraDigitalTimer(
                                value: _formatTime(displayedSeconds),
                                fontSize: 66 * scale,
                                label: 'Break timer',
                              ),
                            ),
                          ),
                          SizedBox(height: 10 * scale),
                          Text(
                            session.isComplete
                                ? 'Break complete · Ready when you are'
                                : 'Rest your eyes · Hydrate · Stretch',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white.withAlpha(220),
                              fontFamily: 'Inter',
                              fontSize: 12 * scale,
                              fontWeight: FontWeight.w500,
                              letterSpacing: .15,
                            ),
                          ),
                          SizedBox(height: constraints.maxHeight * .095),
                          FocusGlass(
                            radius: 20 * scale,
                            padding: EdgeInsets.symmetric(
                              horizontal: 14 * scale,
                              vertical: 13 * scale,
                            ),
                            fill: const Color(0xB916102A),
                            borderColor: const Color(0x42DDA5E8),
                            child: Row(
                              children: <Widget>[
                                Text(
                                  '👋',
                                  textScaler: TextScaler.noScaling,
                                  style: TextStyle(fontSize: 19 * scale),
                                ),
                                SizedBox(width: 9 * scale),
                                Expanded(
                                  child: Text(
                                    session.isComplete
                                        ? 'Well rested? Let’s return to focus.'
                                        : 'Enjoy your break!\nAlmost ready for Session 2',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: FocusOraColors.textPrimary,
                                      fontFamily: 'Inter',
                                      fontSize: 11.5 * scale,
                                      height: 1.35,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          SizedBox(height: 14 * scale),
                          if (session.isRunning)
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: OutlinedButton(
                                    key: const ValueKey<String>(
                                      'active-break-skip',
                                    ),
                                    onPressed: () => _skipBreak(session),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor:
                                          FocusOraColors.textPrimary,
                                      minimumSize: Size.fromHeight(45 * scale),
                                      side: const BorderSide(
                                        color: Color(0x66FFFFFF),
                                      ),
                                      shape: const StadiumBorder(),
                                    ),
                                    child: const Text('Skip Break'),
                                  ),
                                ),
                                SizedBox(width: 10 * scale),
                                Expanded(
                                  child: FocusOraReferenceButton(
                                    key: const ValueKey<String>(
                                      'active-break-extend',
                                    ),
                                    label: 'Extend +2m',
                                    icon: Icons.add_rounded,
                                    height: 45 * scale,
                                    onPressed: () => ref
                                        .read(focusSessionProvider.notifier)
                                        .extendBreakByTwoMinutes(),
                                  ),
                                ),
                              ],
                            )
                          else if (hasSession && !session.isComplete)
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: () => _skipBreak(session),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor:
                                          FocusOraColors.textPrimary,
                                      minimumSize: Size.fromHeight(45 * scale),
                                      side: const BorderSide(
                                        color: Color(0x66FFFFFF),
                                      ),
                                      shape: const StadiumBorder(),
                                    ),
                                    child: const Text('Skip Break'),
                                  ),
                                ),
                                SizedBox(width: 10 * scale),
                                Expanded(
                                  child: FocusOraReferenceButton(
                                    label: 'Resume',
                                    icon: Icons.play_arrow_rounded,
                                    height: 45 * scale,
                                    onPressed: () => _togglePlayback(session),
                                  ),
                                ),
                              ],
                            )
                          else
                            FocusOraReferenceButton(
                              key: const ValueKey<String>(
                                'active-break-start',
                              ),
                              label: session.isComplete
                                  ? 'Start Focus'
                                  : 'Start Break',
                              icon: Icons.play_arrow_rounded,
                              height: 46 * scale,
                              onPressed: () => _skipBreak(session),
                            ),
                          if (visibleStorageWarning != null) ...<Widget>[
                            SizedBox(height: 9 * scale),
                            Text(
                              visibleStorageWarning,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: FocusOraColors.accent,
                                fontSize: 10 * scale,
                              ),
                            ),
                          ],
                          SizedBox(
                            height: constraints.maxHeight * .075,
                          ),
                          FocusGlass(
                            radius: 19 * scale,
                            padding: EdgeInsets.symmetric(
                              horizontal: 14 * scale,
                              vertical: 12 * scale,
                            ),
                            fill: const Color(0xB916102A),
                            borderColor: const Color(0x32DDA5E8),
                            child: Row(
                              children: <Widget>[
                                Icon(
                                  Icons.autorenew_rounded,
                                  color: const Color(0xFFFFBDEB),
                                  size: 19 * scale,
                                ),
                                SizedBox(width: 10 * scale),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        'Next:',
                                        style: TextStyle(
                                          color:
                                              FocusOraColors.textSecondary,
                                          fontSize: 10 * scale,
                                        ),
                                      ),
                                      SizedBox(height: 2 * scale),
                                      Text(
                                        'Pomodoro · 25 min',
                                        style: TextStyle(
                                          color:
                                              FocusOraColors.textPrimary,
                                          fontSize: 12 * scale,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Icon(
                                  Icons.spa_rounded,
                                  color: const Color(0xFFFFBDEB),
                                  size: 19 * scale,
                                ),
                              ],
                            ),
                          ),
                          SizedBox(height: 12 * scale),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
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
    final progress = isStopwatch
        ? (session.elapsedSeconds % 3600) / 3600
        : session.durationSeconds <= 0
            ? 0.0
            : ((session.durationSeconds - session.remainingSeconds) /
                    session.durationSeconds)
                .clamp(0.0, 1.0)
                .toDouble();

    return Scaffold(
      backgroundColor: FocusOraColors.background,
      drawer: _buildDrawer(context),
      body: session.mode.isBreak
          ? _buildBreakSessionLayout(
              context: context,
              session: session,
              displayedSeconds: displayedSeconds,
              progress: progress,
              hasSession: hasSession,
              visibleStorageWarning: visibleStorageWarning,
              tasks: tasks,
              menuTasks: menuTasks,
            )
          : LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxHeight >= constraints.maxWidth) {
            return _buildPortraitFocusLayout(
              context: context,
              session: session,
              displayedSeconds: displayedSeconds,
              progress: progress,
              hasSession: hasSession,
              durationLabel: durationLabel,
              visibleStorageWarning: visibleStorageWarning,
              tasks: tasks,
              menuTasks: menuTasks,
            );
          }

          // The supplied background is 709 x 1536 and is displayed with
          // BoxFit.cover + topCenter. The arc's baseline is kept at the
          // specified ~40% screen horizon used by the reference layout.
          const horizonFactor = 0.40;

          return Stack(
            fit: StackFit.expand,
            children: <Widget>[
              Positioned.fill(
                child: Image.asset(
                  'assets/images/bg_focus.webp',
                  fit: BoxFit.cover,
                  alignment: Alignment.topCenter,
                  filterQuality: FilterQuality.high,
                  gaplessPlayback: true,
                ),
              ),
              Positioned.fill(
                child: CosmicFocusBackdrop(
                  progress: progress,
                  horizonFactor: horizonFactor,
                ),
              ),
              SafeArea(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final width = constraints.maxWidth;
                    final height = constraints.maxHeight;
                    final scale = math
                        .min(
                          width / 390,
                          MediaQuery.sizeOf(context).height / 844,
                        )
                        .toDouble();
                    final sideInset = 16 * scale;
                    final quoteInset = 14 * scale;
                    final clockTop = height * 0.435;

                    return Stack(
                      fit: StackFit.expand,
                      children: <Widget>[
                        Positioned(
                          top: 4 * scale,
                          left: sideInset,
                          right: sideInset,
                          height: 48 * scale,
                          child: _buildClockHeader(context, scale),
                        ),
                        Positioned(
                          top: height * 0.080,
                          left: 8 * scale,
                          right: 8 * scale,
                          child: Center(
                            child: Wrap(
                              alignment: WrapAlignment.center,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 8 * scale,
                              runSpacing: 7 * scale,
                              children: <Widget>[
                                FocusGlassPill(
                                  key: const ValueKey<String>(
                                    'active-focus-mode-selector',
                                  ),
                                  radius: 22 * scale,
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 11 * scale,
                                    vertical: 6 * scale,
                                  ),
                                  child: DropdownButtonHideUnderline(
                                    child: DropdownButton<FocusMode>(
                                      value: session.mode,
                                      isDense: true,
                                      icon: Icon(
                                        Icons.keyboard_arrow_down_rounded,
                                        color: const Color(0xFFE9D5FF),
                                        size: 19 * scale,
                                      ),
                                      dropdownColor: FocusOraColors.surface,
                                      borderRadius: BorderRadius.circular(
                                        14 * scale,
                                      ),
                                      style: TextStyle(
                                        color: FocusOraColors.textPrimary,
                                        fontFamily: 'Inter',
                                        fontSize: 12.5 * scale,
                                        fontWeight: FontWeight.w600,
                                      ),
                                      items: FocusMode.values.map((mode) {
                                        return DropdownMenuItem<FocusMode>(
                                          value: mode,
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: <Widget>[
                                              Container(
                                                width: 8 * scale,
                                                height: 8 * scale,
                                                decoration: const BoxDecoration(
                                                  shape: BoxShape.circle,
                                                  color: Color(0xFFE9D5FF),
                                                  boxShadow: <BoxShadow>[
                                                    BoxShadow(
                                                      color: Color(0xAAE9D5FF),
                                                      blurRadius: 7,
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              SizedBox(width: 8 * scale),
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
                                FocusGlassPill(
                                  key: const ValueKey<String>(
                                    'active-focus-duration-selector',
                                  ),
                                  radius: 22 * scale,
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 13 * scale,
                                    vertical: 9 * scale,
                                  ),
                                  onTap: session.isRunning
                                      ? null
                                      : () => _selectMode(FocusMode.custom),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      Icon(
                                        Icons.timer_outlined,
                                        color: const Color(0xFFE9D5FF),
                                        size: 17 * scale,
                                      ),
                                      SizedBox(width: 7 * scale),
                                      Text(
                                        durationLabel,
                                        textScaler: TextScaler.noScaling,
                                        style: TextStyle(
                                          color: FocusOraColors.textPrimary,
                                          fontFamily: 'Inter',
                                          fontSize: 12 * scale,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        Positioned(
                          top: height * 0.405,
                          left: 0,
                          right: 0,
                          child: Text(
                            'FOCUSING FOR',
                            textAlign: TextAlign.center,
                            textScaler: TextScaler.noScaling,
                            style: TextStyle(
                              color: const Color(0xFFE9D5FF).withAlpha(205),
                              fontFamily: 'Inter',
                              fontSize: 12 * scale,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 3 * scale,
                            ),
                          ),
                        ),
                        Positioned(
                          top: clockTop,
                          left: 0,
                          right: 0,
                          height: 100 * scale,
                          child: Semantics(
                            key: const ValueKey<String>(
                              'active-focus-countdown',
                            ),
                            label: 'Focus timer',
                            value: _formatTime(displayedSeconds),
                            child: ExcludeSemantics(
                              child: Center(
                                child: FocusOraDigitalTimer(
                                  value: _formatTime(displayedSeconds),
                                  fontSize: 62 * scale,
                                  label: 'Focus timer',
                                ),
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          top: height * 0.565,
                          left: 12 * scale,
                          right: 12 * scale,
                          child: Text(
                            statusText,
                            textAlign: TextAlign.center,
                            textScaler: TextScaler.noScaling,
                            style: TextStyle(
                              color: Colors.white.withAlpha(185),
                              fontFamily: 'Inter',
                              fontSize: 11 * scale,
                              fontWeight: FontWeight.w500,
                              letterSpacing: 0.35 * scale,
                            ),
                          ),
                        ),
                        Positioned(
                          top: height * 0.60,
                          left: quoteInset,
                          right: quoteInset,
                          child: FocusGlass(
                            radius: 28 * scale,
                            padding: EdgeInsets.symmetric(
                              horizontal: 15 * scale,
                              vertical: 11 * scale,
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: <Widget>[
                                Text(
                                  '“',
                                  textScaler: TextScaler.noScaling,
                                  style: TextStyle(
                                    color: const Color(0xFFE9D5FF),
                                    fontFamily: 'Inter',
                                    fontSize: 30 * scale,
                                    height: 0.9,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                SizedBox(width: 7 * scale),
                                Expanded(
                                  child: Text(
                                    'Discipline is choosing between what you want now and what you want most.',
                                    textAlign: TextAlign.center,
                                    textScaler: TextScaler.noScaling,
                                    style: TextStyle(
                                      color: Colors.white.withAlpha(225),
                                      fontFamily: 'Inter',
                                      fontSize: 15 * scale,
                                      fontStyle: FontStyle.italic,
                                      fontWeight: FontWeight.w400,
                                      height: 1.35,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        Positioned(
                          top: height * 0.70,
                          left: sideInset,
                          right: sideInset,
                          child: FocusGlass(
                            radius: 40 * scale,
                            padding: EdgeInsets.symmetric(
                              horizontal: 12 * scale,
                              vertical: 7 * scale,
                            ),
                            child: MediaQuery(
                              data: MediaQuery.of(context).copyWith(
                                textScaler: TextScaler.noScaling,
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: <Widget>[
                                  FocusControlButton(
                                    key: const ValueKey<String>(
                                      'active-focus-end-session',
                                    ),
                                    icon: Icons.stop_rounded,
                                    label: 'Stop',
                                    enabled: hasSession && !session.isComplete,
                                    scale: scale,
                                    onPressed: () => _endSession(session),
                                  ),
                                  FocusControlButton(
                                    key: const ValueKey<String>(
                                      'active-focus-pause-resume',
                                    ),
                                    icon: session.isRunning
                                        ? Icons.pause_rounded
                                        : Icons.play_arrow_rounded,
                                    label: session.isRunning
                                        ? 'Pause'
                                        : session.isComplete
                                            ? 'Restart'
                                            : hasSession
                                                ? 'Resume'
                                                : 'Start',
                                    primary: true,
                                    enabled: true,
                                    scale: scale,
                                    onPressed: () => _togglePlayback(session),
                                  ),
                                  FocusControlButton(
                                    key: const ValueKey<String>(
                                      'active-focus-pause',
                                    ),
                                    icon: Icons.pause_rounded,
                                    label: 'Pause',
                                    enabled: session.isRunning,
                                    scale: scale,
                                    onPressed: () => ref
                                        .read(focusSessionProvider.notifier)
                                        .pause(),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          left: sideInset,
                          right: sideInset,
                          bottom: 28 * scale,
                          child: FocusGlass(
                            radius: 28 * scale,
                            padding: EdgeInsets.symmetric(
                              horizontal: 5 * scale,
                              vertical: 3 * scale,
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
                                  scale: scale,
                                  onTap: () => _skipBreak(session),
                                ),
                                Container(
                                  width: 1,
                                  height: 47 * scale,
                                  color: Colors.white.withAlpha(30),
                                ),
                                FocusBottomAction(
                                  key: const ValueKey<String>(
                                    'active-focus-soundscape',
                                  ),
                                  icon: Icons.graphic_eq_rounded,
                                  label: 'Soundscape',
                                  showChevron: true,
                                  enabled: true,
                                  scale: scale,
                                  onTap: _showSoundscapeInfo,
                                ),
                                Container(
                                  width: 1,
                                  height: 47 * scale,
                                  color: Colors.white.withAlpha(30),
                                ),
                                FocusBottomAction(
                                  key: const ValueKey<String>(
                                    'active-focus-more-options',
                                  ),
                                  icon: Icons.auto_awesome_rounded,
                                  label: 'More Options',
                                  enabled: true,
                                  scale: scale,
                                  onTap: () => _openMoreOptions(
                                    session,
                                    tasks,
                                    menuTasks,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        Positioned(
                          left: sideInset,
                          right: sideInset,
                          bottom: 108 * scale,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              const FocusSessionNotificationHint(),
                              if (visibleStorageWarning != null) ...<Widget>[
                                SizedBox(height: 6 * scale),
                                Text(
                                  visibleStorageWarning,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: FocusOraColors.accent,
                                    fontFamily: 'Inter',
                                    fontSize: 10 * scale,
                                    height: 1.35,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          );
        },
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
