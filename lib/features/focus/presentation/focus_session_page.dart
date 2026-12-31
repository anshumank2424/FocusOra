import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/focusora_colors.dart';
import '../../../core/widgets/focusora_reference_ui.dart'
    show FocusOraDigitalTimer, FocusOraReferenceButton, FocusOraReferencePanel;
import 'focus_clock_components.dart';
import '../../../ui/widgets/scene_layout.dart';
import '../../tasks/domain/focus_task.dart';
import '../../tasks/domain/focus_task_repository.dart';
import '../application/focus_session_controller.dart';
import '../application/focus_journey_controller.dart';
import '../domain/focus_journey_models.dart';
import '../presentation/focus_mountain_session_page.dart';
import '../application/focus_session_durations.dart';
import '../application/focus_session_repeat_all.dart';
import '../application/focus_session_notification_service.dart';
import '../domain/focus_session_repository.dart';

class FocusSessionPage extends ConsumerStatefulWidget {
  const FocusSessionPage({super.key, this.initialMode});

  final FocusMode? initialMode;

  @override
  ConsumerState<FocusSessionPage> createState() => _FocusSessionPageState();
}

class _FocusSessionPageState extends ConsumerState<FocusSessionPage> {
  int _customFocusMinutes = 45;
  int _customBreakMinutes = 5;
  int _customRounds = 4;
  int _deepFocusRounds = 1;

  @override
  void initState() {
    super.initState();
    final initialMode = widget.initialMode ?? FocusMode.pomodoro;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final current = ref.read(focusSessionProvider);
      final canSelectNewMode = !current.isRunning &&
          (current.sessionStartedAtUtc == null || current.isComplete);
      if (canSelectNewMode) {
        unawaited(
          ref.read(focusSessionProvider.notifier).selectMode(initialMode),
        );
      }
    });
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

  Future<void> _toggleRepeatAll() async {
    try {
      final current = await ref.read(focusSessionRepeatAllProvider.future);
      await saveFocusSessionRepeatAllEnabled(!current);
      ref.invalidate(focusSessionRepeatAllProvider);
    } catch (error, stackTrace) {
      debugPrint('FocusOra could not save the Repeat All preference: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save the Repeat All preference.')),
      );
    }
  }

  Future<void> _toggleSoundChimes() async {
    final current = ref.read(focusSessionEndAlertStyleProvider);
    final next = current.hasSound
        ? current.hasVibration
            ? FocusSessionEndAlertStyle.vibrationOnly
            : FocusSessionEndAlertStyle.silent
        : current.hasVibration
            ? FocusSessionEndAlertStyle.soundAndVibration
            : FocusSessionEndAlertStyle.soundOnly;
    try {
      await ref.read(focusSessionEndAlertStyleProvider.notifier).select(next);
    } catch (error, stackTrace) {
      debugPrint('FocusOra could not save the sound preference: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save the sound preference.')),
      );
    }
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

  Future<void> _togglePlayback(FocusSessionState session) async {
    if (session.isRunning) {
      _showConfigurationLockedMessage();
      return;
    }

    final savedDurations =
        await ref.read(focusSessionDurationsProvider.future);
    final config = switch (session.mode) {
      FocusMode.pomodoro => FocusJourneyConfig.pomodoro(
          focusMinutes: session.durationSeconds ~/ 60,
          breakMinutes: savedDurations.shortBreakMinutes,
        ),
      FocusMode.deepFocus =>
        FocusJourneyConfig.deepFocus(rounds: _deepFocusRounds),
      FocusMode.custom => FocusJourneyConfig.custom(
          focusMinutes: session.durationSeconds > 0
              ? session.durationSeconds ~/ 60
              : _customFocusMinutes,
          breakMinutes: _customBreakMinutes,
          rounds: _customRounds,
        ),
      FocusMode.stopwatch => FocusJourneyConfig.stopwatch(),
      FocusMode.shortBreak || FocusMode.longBreak =>
        FocusJourneyConfig.pomodoro(),
    };
    final legacyMode = session.mode.isBreak ? FocusMode.pomodoro : session.mode;
    final durationSeconds = config.focusSeconds;

    try {
      await ref.read(focusJourneyProvider.notifier).configure(config);
      await ref.read(focusSessionProvider.notifier).configureJourneyPhase(
            mode: legacyMode,
            durationSeconds: durationSeconds,
          );
      if (!mounted) return;
      await startFocusSessionWithNotificationPermission(context, ref);
      if (!mounted) return;
      await ref.read(focusJourneyProvider.notifier).start();
    } catch (error, stackTrace) {
      debugPrint('FocusOra could not begin the mountain journey: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not start this focus session.')),
      );
    }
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

  bool _canChangeSessionConfiguration(FocusSessionState session) {
    return session.sessionStartedAtUtc == null || session.isComplete;
  }

  void _showConfigurationLockedMessage() {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text(
            'Finish the current session before changing its mode or duration.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  Future<void> _openModePicker(FocusSessionState session) async {
    if (!_canChangeSessionConfiguration(session)) {
      _showConfigurationLockedMessage();
      return;
    }

    final selected = await showModalBottomSheet<FocusMode>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: FocusOraColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetContext) {
        final options = <({FocusMode mode, String title, String subtitle, IconData icon})>[
          (
            mode: FocusMode.pomodoro,
            title: 'Pomodoro',
            subtitle: 'Focused work with regular breaks',
            icon: Icons.timer_rounded,
          ),
          (
            mode: FocusMode.deepFocus,
            title: 'Deep Focus',
            subtitle: 'A longer uninterrupted session',
            icon: Icons.water_drop_rounded,
          ),
          (
            mode: FocusMode.custom,
            title: 'Custom Timer',
            subtitle: 'Choose your own duration',
            icon: Icons.tune_rounded,
          ),
          (
            mode: FocusMode.stopwatch,
            title: 'Stopwatch',
            subtitle: 'Track time without a countdown',
            icon: Icons.av_timer_rounded,
          ),
        ];

        return SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(sheetContext).height * .85,
            ),
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 20),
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
                  'Choose focus mode',
                  style: TextStyle(
                    color: FocusOraColors.textPrimary,
                    fontFamily: 'Inter',
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                ...options.map((option) {
                  final isSelected = session.mode == option.mode;
                  return ListTile(
                    key: ValueKey<String>(
                      'focus-mode-option-${option.mode.name}',
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                    leading: Icon(
                      option.icon,
                      color: isSelected
                          ? FocusOraColors.secondary
                          : FocusOraColors.textSecondary,
                    ),
                    title: Text(option.title),
                    subtitle: Text(option.subtitle),
                    trailing: isSelected
                        ? const Icon(
                            Icons.check_circle_rounded,
                            color: FocusOraColors.secondary,
                          )
                        : const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.of(sheetContext).pop(option.mode),
                  );
                }),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );

    if (!mounted || selected == null) return;
    if (selected == FocusMode.custom) {
      final configSaved = await _openCustomJourneySetup();
      if (!mounted || !configSaved) return;
      await ref.read(focusSessionProvider.notifier).selectMode(FocusMode.custom);
      await ref.read(focusSessionProvider.notifier)
          .setCustomDuration(_customFocusMinutes);
      return;
    }
    if (selected == FocusMode.deepFocus) {
      final rounds = await _chooseDeepFocusRounds();
      if (!mounted || rounds == null) return;
      _deepFocusRounds = rounds;
    }
    await ref.read(focusSessionProvider.notifier).selectMode(selected);
  }

  Future<bool> _openCustomJourneySetup() async {
    var focus = _customFocusMinutes;
    var rest = _customBreakMinutes;
    var rounds = _customRounds;
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Custom Focus'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                _JourneySetupDropdown(
                  key: const ValueKey<String>('custom-focus-minutes'),
                  label: 'Focus duration',
                  value: focus,
                  values: const <int>[15, 20, 25, 30, 45, 60, 90, 120, 180],
                  suffix: 'min',
                  onChanged: (value) => setDialogState(() => focus = value),
                ),
                const SizedBox(height: 12),
                _JourneySetupDropdown(
                  key: const ValueKey<String>('custom-break-minutes'),
                  label: 'Break duration',
                  value: rest,
                  values: const <int>[0, 3, 5, 10, 15, 20, 30, 45, 60],
                  suffix: 'min',
                  onChanged: (value) => setDialogState(() => rest = value),
                ),
                const SizedBox(height: 12),
                _JourneySetupDropdown(
                  key: const ValueKey<String>('custom-round-count'),
                  label: 'Focus rounds',
                  value: rounds,
                  values: List<int>.generate(8, (index) => index + 1),
                  suffix: '',
                  onChanged: (value) => setDialogState(() => rounds = value),
                ),
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Save setup'),
            ),
          ],
        ),
      ),
    );
    if (result != true) return false;
    _customFocusMinutes = focus;
    _customBreakMinutes = rest;
    _customRounds = rounds;
    return true;
  }

  Future<int?> _chooseDeepFocusRounds() {
    var rounds = _deepFocusRounds;
    return showDialog<int>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Deep Focus rounds'),
          content: _JourneySetupDropdown(
            key: const ValueKey<String>('deep-focus-round-count'),
            label: 'Focus rounds',
            value: rounds,
            values: const <int>[1, 2, 3, 4],
            suffix: '',
            onChanged: (value) => setDialogState(() => rounds = value),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(rounds),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  Future<int?> _showCustomDurationDialog(int initialMinutes) {
    return showDialog<int>(
      context: context,
      builder: (_) => _CustomDurationDialog(initialMinutes: initialMinutes),
    );
  }

  Future<void> _openDurationPicker(FocusSessionState session) async {
    if (!_canChangeSessionConfiguration(session)) {
      _showConfigurationLockedMessage();
      return;
    }
    if (session.mode == FocusMode.custom) {
      final saved = await _openCustomJourneySetup();
      if (!mounted || !saved) return;
      await ref.read(focusSessionProvider.notifier)
          .setCustomDuration(_customFocusMinutes);
      return;
    }

    // Deep Focus is deliberately fixed at 50 minutes. Its round count is
    // selected during setup; the duration pill is not an editable picker.
    if (session.mode != FocusMode.pomodoro) return;

    const presets = <int>[15, 20, 25, 30, 45, 50, 60, 90];
    final selected = await showModalBottomSheet<int>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: FocusOraColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(sheetContext).height * .85,
            ),
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 22),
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
                  'Choose duration',
                  style: TextStyle(
                    color: FocusOraColors.textPrimary,
                    fontFamily: 'Inter',
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 9,
                  runSpacing: 9,
                  children: presets.map((minutes) {
                    final isSelected = session.durationSeconds ~/ 60 == minutes;
                    return ChoiceChip(
                      key: ValueKey<String>(
                        'focus-duration-preset-$minutes',
                      ),
                      label: Text('$minutes min'),
                      selected: isSelected,
                      onSelected: (_) => Navigator.of(sheetContext).pop(minutes),
                      selectedColor: FocusOraColors.primary,
                      backgroundColor: FocusOraColors.surfaceRaised,
                      labelStyle: TextStyle(
                        color: isSelected
                            ? Colors.white
                            : FocusOraColors.textSecondary,
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w700,
                      ),
                    );
                  }).toList(growable: false),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  key: const ValueKey<String>('focus-duration-custom'),
                  onPressed: () => Navigator.of(sheetContext).pop(-1),
                  icon: const Icon(Icons.tune_rounded),
                  label: const Text('Custom duration'),
                ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );

    if (!mounted || selected == null) return;
    if (selected == -1) {
      final minutes =
          await _showCustomDurationDialog(session.durationSeconds ~/ 60);
      if (!mounted || minutes == null) return;
      _customFocusMinutes = minutes;
      await ref.read(focusSessionProvider.notifier).setCustomDuration(minutes);
      return;
    }

    await ref.read(focusSessionProvider.notifier).setPomodoroDuration(selected);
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
                const SizedBox(height: 8),
                Consumer(
                  builder: (context, optionsRef, _) {
                    final repeatAllEnabled =
                        optionsRef.watch(focusSessionRepeatAllProvider).maybeWhen(
                              data: (enabled) => enabled,
                              orElse: () => false,
                            );
                    return SwitchListTile.adaptive(
                      key: const ValueKey<String>('active-focus-repeat-all'),
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      value: repeatAllEnabled,
                      title: const Text('Repeat All'),
                      subtitle: const Text('Cycle through focus and break sessions'),
                      onChanged: (_) => _toggleRepeatAll(),
                    );
                  },
                ),
                Consumer(
                  builder: (context, optionsRef, _) {
                    final alertStyle =
                        optionsRef.watch(focusSessionEndAlertStyleProvider);
                    return SwitchListTile.adaptive(
                      key: const ValueKey<String>('active-focus-sound-chimes'),
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      value: alertStyle.hasSound,
                      title: const Text('Sound Chimes'),
                      subtitle: const Text('Play a sound when a session ends'),
                      onChanged: (_) => _toggleSoundChimes(),
                    );
                  },
                ),
                const SizedBox(height: 8),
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

  Widget _buildPortraitFocusLayout({
    required BuildContext context,
    required FocusSessionState session,
    required int displayedSeconds,
    required double progress,
    required int shortBreakMinutes,
    required bool hasSession,
    required String? visibleStorageWarning,
    required List<FocusTask> tasks,
    required List<DropdownMenuItem<int?>> menuTasks,
  }) {
    final pad = MediaQuery.paddingOf(context);

    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        const Positioned.fill(child: FocusSessionWallpaper()),
        Positioned.fill(
          child: CosmicFocusBackdrop(
            progress: progress,
            horizonFactor: 0.475,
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
                shortBreakMinutes: shortBreakMinutes,
                hasSession: hasSession,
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
    required int shortBreakMinutes,
    required bool hasSession,
    required String? visibleStorageWarning,
    required List<FocusTask> tasks,
    required List<DropdownMenuItem<int?>> menuTasks,
  }) {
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
    final modeLabel = switch (session.mode) {
      FocusMode.pomodoro => 'Pomodoro',
      FocusMode.deepFocus => 'Deep Focus',
      FocusMode.custom => 'Custom Focus',
      FocusMode.stopwatch => 'Stopwatch',
      FocusMode.shortBreak => 'Short Break',
      FocusMode.longBreak => 'Long Break',
    };
    final durationMinutes = session.durationSeconds ~/ 60;
    final durationLabel =
        session.mode.isCountdown ? '$durationMinutes min' : 'No limit';
    final statusLabel = session.isComplete
        ? 'Session complete'
        : session.isRunning
            ? 'Breathe'
            : 'Take your time';

    return Stack(
      fit: StackFit.expand,
      clipBehavior: Clip.none,
      children: <Widget>[
        // Header: navigation, brand and analytics shortcut.
        Positioned(
          top: 8,
          left: 16,
          right: 16,
          height: 48,
          child: Row(
            children: <Widget>[
              FocusHeaderIconButton(
                key: const ValueKey<String>('active-focus-back'),
                icon: hasSession ? Icons.menu_rounded : Icons.arrow_back_rounded,
                tooltip: hasSession ? 'Focus session options' : 'Back to Home',
                onPressed: () {
                  if (hasSession) {
                    _openMoreOptions(session, tasks, menuTasks);
                  } else {
                    context.go('/home');
                  }
                },
              ),
              const Spacer(),
              InkWell(
                key: const ValueKey<String>('active-focus-brand'),
                borderRadius: BorderRadius.circular(18),
                onTap: () => _openMoreOptions(session, tasks, menuTasks),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Image.asset(
                        'assets/branding/focusora-mark.webp',
                        width: 25,
                        height: 25,
                        fit: BoxFit.contain,
                        filterQuality: FilterQuality.high,
                      ),
                      const SizedBox(width: 7),
                      const Text(
                        'FocusOra',
                        style: TextStyle(
                          color: FocusOraColors.textPrimary,
                          fontFamily: 'Inter',
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -.3,
                        ),
                      ),
                      const SizedBox(width: 3),
                      const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 18,
                        color: Color(0xFFD7B8FF),
                      ),
                    ],
                  ),
                ),
              ),
              const Spacer(),
              FocusHeaderIconButton(
                key: const ValueKey<String>('active-focus-analytics'),
                icon: Icons.bar_chart_rounded,
                tooltip: 'Open analytics',
                onPressed: () => context.go('/analytics'),
              ),
            ],
          ),
        ),

        // Mode and duration shortcuts stay glassy and readable over the sky.
        Positioned(
          top: 65,
          left: 20,
          right: 20,
          height: 40,
          child: Row(
            children: <Widget>[
              Expanded(
                child: FocusGlassPill(
                  key: const ValueKey<String>('active-focus-mode-pill'),
                  onTap: () => _openModePicker(session),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  radius: 20,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Container(
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(
                          color: Color(0xFFE9D5FF),
                          shape: BoxShape.circle,
                          boxShadow: <BoxShadow>[
                            BoxShadow(color: Color(0xAA9D5BFF), blurRadius: 8),
                          ],
                        ),
                      ),
                      const SizedBox(width: 7),
                      Flexible(
                        child: Text(
                          modeLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: FocusOraColors.textPrimary,
                            fontFamily: 'Inter',
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 2),
                      const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 15,
                        color: Color(0xFFD7B8FF),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: FocusGlassPill(
                  key: const ValueKey<String>('active-focus-duration-pill'),
                  onTap: () => _openDurationPicker(session),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  radius: 20,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      const Icon(
                        Icons.timer_outlined,
                        size: 14,
                        color: Color(0xFFD7B8FF),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        durationLabel,
                        maxLines: 1,
                        style: const TextStyle(
                          color: FocusOraColors.textPrimary,
                          fontFamily: 'Inter',
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),

        // Permission and storage notices remain available without dominating
        // the reference composition.
        Positioned(
          top: 113,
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

        // The horizon arc is painted by CosmicFocusBackdrop in the parent
        // layout. This section begins just below the lake horizon.
        Positioned(
          top: 365,
          left: 0,
          right: 0,
          child: Center(
            child: Text(
              session.isComplete
                  ? 'SESSION COMPLETE'
                  : hasSession
                      ? 'FOCUSING FOR'
                      : 'READY TO FOCUS',
              textScaler: TextScaler.noScaling,
              style: const TextStyle(
                color: Color(0xCCDDC5FF),
                fontFamily: 'Inter',
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 3,
              ),
            ),
          ),
        ),
        Positioned(
          top: 385,
          left: 0,
          right: 0,
          height: 34,
          child: Center(
            child: FocusGlassPill(
              key: const ValueKey<String>('active-focus-breathe'),
              radius: 18,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              child: Text(
                statusLabel,
                textScaler: TextScaler.noScaling,
                style: const TextStyle(
                  color: Color(0xFFE9D5FF),
                  fontFamily: 'Inter',
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
        Positioned(
          top: 420,
          left: 8,
          right: 8,
          height: 78,
          child: Semantics(
            key: const ValueKey<String>('active-focus-countdown'),
            label: session.mode == FocusMode.stopwatch
                ? 'Stopwatch'
                : 'Focus timer',
            value: _formatTime(displayedSeconds),
            child: ExcludeSemantics(
              child: Center(
                child: FocusOraDigitalTimer(
                  value: _formatTime(displayedSeconds),
                  fontSize: 66,
                  label: 'Focus timer',
                ),
              ),
            ),
          ),
        ),

        // Quote card from the approved Focus screen layout.
        Positioned(
          top: 510,
          left: 24,
          right: 24,
          height: 78,
          child: FocusGlass(
            radius: 28,
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
            fill: const Color(0xB916102A),
            child: Row(
              children: <Widget>[
                const Text(
                  '“',
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                    color: Color(0xFFC99BFF),
                    fontFamily: 'Inter',
                    fontSize: 38,
                    height: 1,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Discipline is choosing between what you want now and what you want most.',
                    textAlign: TextAlign.center,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Color(0xFFF0E8FF),
                      fontFamily: 'Inter',
                      fontSize: 12,
                      height: 1.3,
                      fontWeight: FontWeight.w500,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        // Wide glass capsule with a central orb and two secondary controls.
        Positioned(
          top: 610,
          left: 20,
          right: 20,
          height: 116,
          child: FocusGlass(
            radius: 40,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
            fill: const Color(0xC5120D29),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                KeyedSubtree(
                  key: const ValueKey<String>('active-focus-end-session'),
                  child: FocusControlButton(
                    icon: Icons.stop_rounded,
                    label: 'Stop',
                    scale: .94,
                    enabled: hasSession && !session.isComplete,
                    onPressed: () => _endSession(session),
                  ),
                ),
                KeyedSubtree(
                  key: const ValueKey<String>('active-focus-pause'),
                  child: FocusControlButton(
                    key: const ValueKey<String>('active-focus-pause-resume'),
                    icon: primaryIcon,
                    label: primaryLabel,
                    primary: true,
                    scale: .94,
                    enabled: true,
                    onPressed: () => _togglePlayback(session),
                  ),
                ),
                FocusControlButton(
                  key: const ValueKey<String>('active-focus-pause-secondary'),
                  icon: Icons.pause_rounded,
                  label: 'Pause',
                  scale: .94,
                  enabled: session.isRunning,
                  onPressed: session.isRunning
                      ? () => unawaited(ref.read(focusSessionProvider.notifier).pause())
                      : null,
                ),
              ],
            ),
          ),
        ),

        // Three-part bottom action strip. Soundscape routes to its settings
        // surface; playback remains explicitly unavailable until implemented.
        Positioned(
          top: 744,
          left: 20,
          right: 20,
          height: 66,
          child: FocusGlass(
            radius: 28,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            fill: const Color(0xC5120D29),
            child: Row(
              children: <Widget>[
                FocusBottomAction(
                  key: const ValueKey<String>('active-focus-skip-break'),
                  icon: Icons.timer_outlined,
                  label: 'Skip Break',
                  enabled: false,
                  onTap: null,
                ),
                Container(
                  width: 1,
                  height: 34,
                  color: Colors.white.withAlpha(30),
                ),
                FocusBottomAction(
                  key: const ValueKey<String>('active-focus-soundscape'),
                  icon: Icons.graphic_eq_rounded,
                  label: 'Soundscape',
                  enabled: true,
                  showChevron: true,
                  onTap: () => context.go('/settings'),
                ),
                Container(
                  width: 1,
                  height: 34,
                  color: Colors.white.withAlpha(30),
                ),
                FocusBottomAction(
                  key: const ValueKey<String>('active-focus-more-options'),
                  icon: Icons.auto_awesome_rounded,
                  label: 'More Options',
                  enabled: true,
                  onTap: () => _openMoreOptions(session, tasks, menuTasks),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLandscapeFocusLayout({
    required BuildContext context,
    required FocusSessionState session,
    required int displayedSeconds,
    required double progress,
    required int shortBreakMinutes,
    required bool hasSession,
    required String? visibleStorageWarning,
    required List<FocusTask> tasks,
    required List<DropdownMenuItem<int?>> menuTasks,
  }) {
    final primaryLabel = session.isRunning
        ? 'Pause'
        : session.isComplete
            ? 'Restart'
            : hasSession
                ? 'Resume'
                : 'Start';
    final primaryIcon =
        session.isRunning ? Icons.pause_rounded : Icons.play_arrow_rounded;
    final modeLabel = switch (session.mode) {
      FocusMode.pomodoro => 'Pomodoro',
      FocusMode.deepFocus => 'Deep Focus',
      FocusMode.custom => 'Custom Focus',
      FocusMode.stopwatch => 'Stopwatch',
      FocusMode.shortBreak => 'Short Break',
      FocusMode.longBreak => 'Long Break',
    };
    final durationLabel =
        session.mode.isCountdown ? '${session.durationSeconds ~/ 60} min' : 'No limit';
    final stateLabel = session.isComplete
        ? 'SESSION COMPLETE'
        : hasSession
            ? 'FOCUSING FOR'
            : 'READY TO FOCUS';

    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        const Positioned.fill(child: FocusSessionWallpaper()),
        Positioned.fill(
          child: CosmicFocusBackdrop(
            progress: progress,
            horizonFactor: .475,
          ),
        ),
        SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final scale = math
                  .min(
                    constraints.maxWidth / 800,
                    constraints.maxHeight / 390,
                  )
                  .clamp(.76, 1.08)
                  .toDouble();

              return Padding(
                padding: EdgeInsets.fromLTRB(
                  18 * scale,
                  5 * scale,
                  18 * scale,
                  7 * scale,
                ),
                child: Column(
                  children: <Widget>[
                    SizedBox(
                      height: 42 * scale,
                      child: Row(
                        children: <Widget>[
                          FocusHeaderIconButton(
                            key: const ValueKey<String>('active-focus-back'),
                            size: 42 * scale,
                            radius: 14 * scale,
                            icon: Icons.arrow_back_rounded,
                            tooltip: 'Back to Home',
                            onPressed: () => context.go('/home'),
                          ),
                          const Spacer(),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Image.asset(
                                'assets/branding/focusora-mark.webp',
                                width: 25 * scale,
                                height: 25 * scale,
                                fit: BoxFit.contain,
                                filterQuality: FilterQuality.high,
                              ),
                              SizedBox(width: 7 * scale),
                              Text(
                                'FocusOra',
                                style: TextStyle(
                                  color: FocusOraColors.textPrimary,
                                  fontFamily: 'Inter',
                                  fontSize: 17 * scale,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -.3,
                                ),
                              ),
                            ],
                          ),
                          const Spacer(),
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
                    SizedBox(height: 5 * scale),
                    Expanded(
                      child: SingleChildScrollView(
                        physics: const ClampingScrollPhysics(),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Row(
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: <Widget>[
                                Row(
                                  children: <Widget>[
                                    Expanded(
                                      child: FocusGlassPill(
                                        key: const ValueKey<String>('active-focus-mode-pill'),
                                        onTap: () => _openModePicker(session),
                                        radius: 16 * scale,
                                        padding: EdgeInsets.symmetric(
                                          horizontal: 9 * scale,
                                          vertical: 5 * scale,
                                        ),
                                        child: Row(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: <Widget>[
                                            Icon(
                                              Icons.tune_rounded,
                                              size: 12 * scale,
                                              color: const Color(0xFFD7B8FF),
                                            ),
                                            SizedBox(width: 5 * scale),
                                            Flexible(
                                              child: Text(
                                                modeLabel,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  color: FocusOraColors.textPrimary,
                                                  fontFamily: 'Inter',
                                                  fontSize: 10 * scale,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    SizedBox(width: 7 * scale),
                                    Expanded(
                                      child: FocusGlassPill(
                                        key: const ValueKey<String>('active-focus-duration-pill'),
                                        onTap: () => _openDurationPicker(session),
                                        radius: 16 * scale,
                                        padding: EdgeInsets.symmetric(
                                          horizontal: 9 * scale,
                                          vertical: 5 * scale,
                                        ),
                                        child: Row(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: <Widget>[
                                            Icon(
                                              Icons.timer_outlined,
                                              size: 12 * scale,
                                              color: const Color(0xFFD7B8FF),
                                            ),
                                            SizedBox(width: 5 * scale),
                                            Text(
                                              durationLabel,
                                              maxLines: 1,
                                              style: TextStyle(
                                                color: FocusOraColors.textPrimary,
                                                fontFamily: 'Inter',
                                                fontSize: 10 * scale,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                SizedBox(height: 7 * scale),
                                Text(
                                  stateLabel,
                                  style: TextStyle(
                                    color: const Color(0xFFD7B8FF),
                                    fontFamily: 'Inter',
                                    fontSize: 9 * scale,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: .8,
                                  ),
                                ),
                                SizedBox(height: 5 * scale),
                                Semantics(
                                  key: const ValueKey<String>(
                                    'active-focus-countdown',
                                  ),
                                  label: 'Focus timer',
                                  value: _formatTime(displayedSeconds),
                                  child: ExcludeSemantics(
                                    child: FocusOraDigitalTimer(
                                      value: _formatTime(displayedSeconds),
                                      fontSize: 58 * scale,
                                      label: 'Focus timer',
                                    ),
                                  ),
                                ),
                                SizedBox(height: 6 * scale),
                                FocusGlassPill(
                                  key: const ValueKey<String>(
                                    'active-focus-breathe',
                                  ),
                                  radius: 17 * scale,
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 12 * scale,
                                    vertical: 5 * scale,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      Icon(
                                        Icons.spa_outlined,
                                        color: const Color(0xFFE9D5FF),
                                        size: 13 * scale,
                                      ),
                                      SizedBox(width: 5 * scale),
                                      Text(
                                        session.isComplete
                                            ? 'Session complete'
                                            : session.isRunning
                                                ? 'Breathe'
                                                : 'Take your time',
                                        style: TextStyle(
                                          color: const Color(0xFFE9D5FF),
                                          fontFamily: 'Inter',
                                          fontSize: 10 * scale,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                SizedBox(height: 8 * scale),
                                ConstrainedBox(
                                  constraints: BoxConstraints(
                                    maxWidth: 330 * scale,
                                  ),
                                  child: FocusOraReferencePanel(
                                    radius: 16 * scale,
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 12 * scale,
                                      vertical: 8 * scale,
                                    ),
                                    fill: const Color(0xB916102A),
                                    child: Text(
                                      "Take a deep breath. You're doing great! 💜",
                                      textAlign: TextAlign.center,
                                      maxLines: 2,
                                      style: TextStyle(
                                        color: FocusOraColors.textPrimary,
                                        fontFamily: 'Inter',
                                        fontSize: 10.5 * scale,
                                        height: 1.25,
                                      ),
                                    ),
                                  ),
                                ),
                                if (visibleStorageWarning != null) ...<Widget>[
                                  SizedBox(height: 5 * scale),
                                  Text(
                                    visibleStorageWarning,
                                    textAlign: TextAlign.center,
                                    maxLines: 2,
                                    style: TextStyle(
                                      color: FocusOraColors.accent,
                                      fontSize: 9 * scale,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          SizedBox(width: 12 * scale),
                          SizedBox(
                            width: 160 * scale,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: <Widget>[
                                KeyedSubtree(
                                  key: const ValueKey<String>(
                                    'active-focus-pause',
                                  ),
                                  child: FocusControlButton(
                                    key: const ValueKey<String>(
                                      'active-focus-pause-resume',
                                    ),
                                    icon: primaryIcon,
                                    label: primaryLabel,
                                    primary: true,
                                    scale: scale,
                                    onPressed: () => _togglePlayback(session),
                                  ),
                                ),
                                FocusControlButton(
                                  key: const ValueKey<String>(
                                    'active-focus-end-session',
                                  ),
                                  icon: Icons.stop_rounded,
                                  label: 'Stop',
                                  enabled:
                                      hasSession && !session.isComplete,
                                  scale: scale,
                                  onPressed: () => _endSession(session),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),

                    const FocusSessionNotificationHint(),
                    SizedBox(height: 6 * scale),
                    FocusGlass(
                      radius: 17 * scale,
                      padding: EdgeInsets.symmetric(
                        horizontal: 13 * scale,
                        vertical: 8 * scale,
                      ),
                      fill: const Color(0xB916102A),
                      child: Row(
                        children: <Widget>[
                          Icon(
                            Icons.autorenew_rounded,
                            color: const Color(0xFFD7B8FF),
                            size: 19 * scale,
                          ),
                          SizedBox(width: 9 * scale),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Text(
                                  'Next:',
                                  style: TextStyle(
                                    color: FocusOraColors.textSecondary,
                                    fontSize: 9 * scale,
                                  ),
                                ),
                                SizedBox(height: 2 * scale),
                                Text(
                                  'Short Break · $shortBreakMinutes min',
                                  style: TextStyle(
                                    color: FocusOraColors.textPrimary,
                                    fontSize: 11 * scale,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.coffee_rounded,
                            color: const Color(0xFFD7B8FF),
                            size: 18 * scale,
                          ),
                        ],
                      ),
                    ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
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
    required int pomodoroMinutes,
    required bool hasSession,
    required String? visibleStorageWarning,
    required List<FocusTask> tasks,
    required List<DropdownMenuItem<int?>> menuTasks,
  }) {
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        const Positioned.fill(child: FocusSessionWallpaper()),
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
            horizonFactor: 0.475,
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
                                        'Pomodoro · $pomodoroMinutes min',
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
    final journey = ref.watch(focusJourneyProvider);
    if (journey.sessionStartedAtUtc != null) {
      return const FocusMountainSessionPage();
    }
    final session = ref.watch(focusSessionProvider);
    final durations = ref.watch(focusSessionDurationsProvider).maybeWhen(
          data: (value) => value,
          orElse: () => defaultFocusSessionDurations,
        );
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
      body: session.mode.isBreak
          ? _buildBreakSessionLayout(
              context: context,
              session: session,
              displayedSeconds: displayedSeconds,
              progress: progress,
              pomodoroMinutes: durations.pomodoroMinutes,
              hasSession: hasSession,
              visibleStorageWarning: visibleStorageWarning,
              tasks: tasks,
              menuTasks: menuTasks,
            )
          : LayoutBuilder(
              builder: (context, constraints) {
                final builder = constraints.maxHeight >= constraints.maxWidth
                    ? _buildPortraitFocusLayout
                    : _buildLandscapeFocusLayout;
                return builder(
                  context: context,
                  session: session,
                  displayedSeconds: displayedSeconds,
                  progress: progress,
                  shortBreakMinutes: durations.shortBreakMinutes,
                  hasSession: hasSession,
                  visibleStorageWarning: visibleStorageWarning,
                  tasks: tasks,
                  menuTasks: menuTasks,
                );
              },
            ),
    );
  }
}


class _JourneySetupDropdown extends StatelessWidget {
  const _JourneySetupDropdown({
    super.key,
    required this.label,
    required this.value,
    required this.values,
    required this.suffix,
    required this.onChanged,
  });

  final String label;
  final int value;
  final List<int> values;
  final String suffix;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<int>(
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
      items: values.map((item) => DropdownMenuItem<int>(
        value: item,
        child: Text(suffix.isEmpty ? '$item' : '$item $suffix'),
      )).toList(growable: false),
      onChanged: (next) {
        if (next != null) onChanged(next);
      },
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
  const _CustomDurationDialog({required this.initialMinutes});

  final int initialMinutes;

  @override
  State<_CustomDurationDialog> createState() => _CustomDurationDialogState();
}

class _CustomDurationDialogState extends State<_CustomDurationDialog> {
  late final TextEditingController _inputController;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _inputController = TextEditingController(
      text: widget.initialMinutes.clamp(1, 180).toString(),
    );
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
      scrollable: true,
      title: const Text('Custom duration'),
      content: TextField(
        key: const ValueKey<String>('focus-duration-custom-input'),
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
          key: const ValueKey<String>('focus-duration-custom-apply'),
          onPressed: _submit,
          child: const Text('Apply'),
        ),
      ],
    );
  }
}
