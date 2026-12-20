import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/focusora_colors.dart';
import '../../../core/widgets/focusora_reference_ui.dart';
import 'focus_clock_components.dart' show CosmicFocusBackdrop;
import '../application/focus_session_controller.dart';
import '../application/focus_session_durations.dart';
import '../application/focus_session_repeat_all.dart';
import '../application/focus_session_notification_service.dart';

class FocusSetupPage extends ConsumerStatefulWidget {
  const FocusSetupPage({super.key});

  @override
  ConsumerState<FocusSetupPage> createState() => _FocusSetupPageState();
}

class _FocusSetupPageState extends ConsumerState<FocusSetupPage> {
  FocusMode _mode = FocusMode.pomodoro;
  int _customMinutes = 45;
  int _selectedMinutes = 25;
  bool _starting = false;

  Future<void> _selectMode(FocusMode mode) async {
    final configuredDurations =
        await ref.read(focusSessionDurationsProvider.future);
    if (!mounted) return;
    final minutes = switch (mode) {
      FocusMode.pomodoro => configuredDurations.pomodoroMinutes,
      FocusMode.custom => _customMinutes,
      FocusMode.stopwatch => 0,
      _ => mode.defaultDurationSeconds ~/ 60,
    };
    setState(() {
      _mode = mode;
      _selectedMinutes = minutes;
    });
    final controller = ref.read(focusSessionProvider.notifier);
    if (mode == FocusMode.custom) {
      await controller.setCustomDuration(minutes);
    } else {
      await controller.selectMode(mode);
    }
  }

  Future<void> _setPreset(int minutes) async {
    setState(() {
      _mode = FocusMode.custom;
      _customMinutes = minutes;
      _selectedMinutes = minutes;
    });
    await ref.read(focusSessionProvider.notifier).setCustomDuration(minutes);
  }

  Future<void> _chooseCustomDuration() async {
    final minutes = await showDialog<int>(
      context: context,
      builder: (dialogContext) => _FocusSetupCustomDurationDialog(
        initialMinutes: _selectedMinutes > 0 ? _selectedMinutes : _customMinutes,
      ),
    );
    if (!mounted || minutes == null) return;
    await _setPreset(minutes);
  }

  Future<void> _startFocus() async {
    if (_starting) return;
    setState(() => _starting = true);
    try {
      final controller = ref.read(focusSessionProvider.notifier);
      if (_mode == FocusMode.custom) {
        await controller.setCustomDuration(_selectedMinutes);
      } else {
        await controller.selectMode(_mode);
      }
      if (!mounted) return;
      await startFocusSessionWithNotificationPermission(context, ref);
      if (!mounted) return;
      if (ref.read(focusSessionProvider).isRunning) {
        context.go('/focus');
      }
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  String _formatTime(int minutes) =>
      '${minutes.toString().padLeft(2, '0')}:00';

  String _modeTitle(FocusMode mode) => switch (mode) {
        FocusMode.pomodoro => 'Pomodoro Session',
        FocusMode.custom => 'Custom Timer',
        FocusMode.stopwatch => 'Stopwatch',
        FocusMode.deepFocus => 'Deep Focus Session',
        FocusMode.shortBreak => 'Short Break',
        FocusMode.longBreak => 'Long Break',
      };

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
        const SnackBar(
          content: Text('Could not save the Repeat All preference.'),
        ),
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
      debugPrint('FocusOra could not update session chime preference: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not save the sound preference.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(focusSessionProvider);
    final endAlertStyle = ref.watch(focusSessionEndAlertStyleProvider);
    final repeatAllEnabled = ref.watch(focusSessionRepeatAllProvider).maybeWhen(
          data: (enabled) => enabled,
          orElse: () => false,
        );
    final configuredDurations = ref.watch(focusSessionDurationsProvider)
        .maybeWhen(
      data: (value) => value,
      orElse: () => defaultFocusSessionDurations,
    );
    final selectedMode = session.isRunning ? session.mode : _mode;
    final isStopwatch = selectedMode == FocusMode.stopwatch;
    final selectedMinutes = selectedMode == FocusMode.pomodoro
        ? configuredDurations.pomodoroMinutes
        : _selectedMinutes;
    final timerValue =
        isStopwatch ? '00:00' : _formatTime(selectedMinutes);

    return Scaffold(
      backgroundColor: FocusOraColors.background,
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          const FocusOraReferenceBackdrop(
            asset: 'assets/images/art_focus.webp',
            alignment: Alignment.topCenter,
            bottomShade: false,
          ),
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: <double>[0, .42, .76, 1],
                  colors: <Color>[
                    Color(0x18080518),
                    Color(0x26080518),
                    Color(0xB9080711),
                    Color(0xFF080711),
                  ],
                ),
              ),
            ),
          ),
          const Positioned.fill(
            child: IgnorePointer(
              child: CosmicFocusBackdrop(
                progress: .92,
                horizonFactor: .53,
              ),
            ),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final scale = (constraints.maxWidth / 390)
                    .clamp(.82, 1.06)
                    .toDouble();
                final verticalGap = math.max(
                  54.0 * scale,
                  constraints.maxHeight * .145,
                );

                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: SingleChildScrollView(
                      padding: EdgeInsets.fromLTRB(
                        18 * scale,
                        6 * scale,
                        18 * scale,
                        16 * scale,
                      ),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: constraints.maxHeight - 22 * scale,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            SizedBox(
                              height: 46 * scale,
                              child: Row(
                                children: <Widget>[
                                  IconButton(
                                    key: const ValueKey<String>(
                                      'focus-setup-back',
                                    ),
                                    tooltip: 'Back to Home',
                                    onPressed: () => context.go('/home'),
                                    icon: const Icon(
                                      Icons.arrow_back_rounded,
                                    ),
                                    color: FocusOraColors.textPrimary,
                                  ),
                                  Expanded(
                                    child: Text(
                                      'Start Focus',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: FocusOraColors.textPrimary,
                                        fontFamily: 'Inter',
                                        fontSize: 16 * scale,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Settings',
                                    onPressed: () => context.go('/settings'),
                                    icon: const Icon(Icons.more_vert_rounded),
                                    color: FocusOraColors.textPrimary,
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(height: 14 * scale),
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: _FocusModeChoice(
                                    key: const ValueKey<String>(
                                      'focus-setup-mode-pomodoro',
                                    ),
                                    icon: Icons.timer_outlined,
                                    label: 'Pomodoro',
                                    selected:
                                        selectedMode == FocusMode.pomodoro,
                                    onTap: () =>
                                        _selectMode(FocusMode.pomodoro),
                                  ),
                                ),
                                SizedBox(width: 7 * scale),
                                Expanded(
                                  child: _FocusModeChoice(
                                    key: const ValueKey<String>(
                                      'focus-setup-mode-timer',
                                    ),
                                    icon: Icons.hourglass_bottom_rounded,
                                    label: 'Timer',
                                    selected: selectedMode == FocusMode.custom,
                                    onTap: () =>
                                        _selectMode(FocusMode.custom),
                                  ),
                                ),
                                SizedBox(width: 7 * scale),
                                Expanded(
                                  child: _FocusModeChoice(
                                    key: const ValueKey<String>(
                                      'focus-setup-mode-stopwatch',
                                    ),
                                    icon: Icons.timer_outlined,
                                    label: 'Stopwatch',
                                    selected:
                                        selectedMode == FocusMode.stopwatch,
                                    onTap: () =>
                                        _selectMode(FocusMode.stopwatch),
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(height: verticalGap),
                            Center(
                              child: InkWell(
                                key: const ValueKey<String>(
                                  'focus-setup-custom-timer',
                                ),
                                borderRadius: BorderRadius.circular(18),
                                onTap: selectedMode == FocusMode.custom
                                    ? _chooseCustomDuration
                                    : null,
                                child: Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 12 * scale,
                                    vertical: 6 * scale,
                                  ),
                                  child: FocusOraDigitalTimer(
                                    value: timerValue,
                                    fontSize: 54 * scale,
                                    label: 'Selected focus duration',
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(height: 7 * scale),
                            Text(
                              _modeTitle(selectedMode),
                              key: const ValueKey<String>(
                                'focus-setup-session-label',
                              ),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: FocusOraColors.textPrimary,
                                fontFamily: 'Inter',
                                fontSize: 13 * scale,
                                fontWeight: FontWeight.w600,
                                letterSpacing: .1,
                              ),
                            ),
                            SizedBox(height: 17 * scale),
                            Center(
                              child: FocusOraReferencePanel(
                                radius: 22 * scale,
                                padding: EdgeInsets.symmetric(
                                  horizontal: 17 * scale,
                                  vertical: 10 * scale,
                                ),
                                fill: const Color(0xB916102A),
                                borderColor: const Color(0x45C89BFF),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    Icon(
                                      Icons.auto_awesome_rounded,
                                      color: const Color(0xFFE9D5FF),
                                      size: 14 * scale,
                                    ),
                                    SizedBox(width: 7 * scale),
                                    Text(
                                      'Stay focused!',
                                      style: TextStyle(
                                        color: const Color(0xFFE6D9FF),
                                        fontFamily: 'Inter',
                                        fontSize: 11 * scale,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            SizedBox(height: 17 * scale),
                            FocusOraReferenceButton(
                              key: const ValueKey<String>('focus-setup-start'),
                              label: _starting ? 'Starting…' : 'Start',
                              onPressed: _starting ? null : _startFocus,
                              height: 48 * scale,
                            ),
                            SizedBox(height: constraints.maxHeight * .075),
                            FocusOraReferencePanel(
                              radius: 20 * scale,
                              padding: EdgeInsets.symmetric(
                                horizontal: 6 * scale,
                                vertical: 10 * scale,
                              ),
                              fill: const Color(0xB916102A),
                              borderColor: const Color(0x38C89BFF),
                              child: Row(
                                children: <Widget>[
                                  Expanded(
                                    child: _FocusSetupShortcut(
                                      key: const ValueKey<String>(
                                        'focus-setup-repeat-all',
                                      ),
                                      icon: Icons.repeat_rounded,
                                      label: 'Repeat All',
                                      isActive: repeatAllEnabled,
                                      onTap: _toggleRepeatAll,
                                    ),
                                  ),
                                  Container(
                                    width: 1,
                                    height: 36 * scale,
                                    color: Colors.white.withAlpha(28),
                                  ),
                                  Expanded(
                                    child: _FocusSetupShortcut(
                                      icon: Icons.notifications_active_outlined,
                                      label: 'Reminder',
                                      onTap: () => context.go('/settings'),
                                    ),
                                  ),
                                  Container(
                                    width: 1,
                                    height: 36 * scale,
                                    color: Colors.white.withAlpha(28),
                                  ),
                                  Expanded(
                                    child: _FocusSetupShortcut(
                                      key: const ValueKey<String>(
                                        'focus-setup-sound-chimes',
                                      ),
                                      icon: Icons.volume_up_rounded,
                                      label: 'Sound Chimes',
                                      isActive: endAlertStyle.hasSound,
                                      onTap: _toggleSoundChimes,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (session.persistenceError != null) ...<Widget>[
                              SizedBox(height: 12 * scale),
                              Text(
                                session.persistenceError!,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: FocusOraColors.accent,
                                  fontSize: 11 * scale,
                                ),
                              ),
                            ],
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
      ),
    );
  }
}

class _FocusModeChoice extends StatelessWidget {
  const _FocusModeChoice({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(15),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          height: 58,
          decoration: BoxDecoration(
            color: selected
                ? const Color(0xE96B21D7)
                : const Color(0xB9140D29),
            borderRadius: BorderRadius.circular(15),
            border: Border.all(
              color: selected
                  ? const Color(0xFFD6B3FF)
                  : const Color(0x398F72B9),
            ),
            boxShadow: selected
                ? const <BoxShadow>[
                    BoxShadow(color: Color(0x665F19D1), blurRadius: 14),
                  ]
                : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(icon, color: Colors.white, size: 18),
              const SizedBox(height: 5),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontFamily: 'Inter',
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FocusSetupShortcut extends StatelessWidget {
  const _FocusSetupShortcut({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.isActive = true,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(15),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              icon,
              color: isActive
                  ? const Color(0xFFE9D5FF)
                  : FocusOraColors.textSecondary,
              size: 19,
            ),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: isActive
                    ? FocusOraColors.textPrimary
                    : FocusOraColors.textSecondary,
                fontFamily: 'Inter',
                fontSize: 9,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FocusSetupCustomDurationDialog extends StatefulWidget {
  const _FocusSetupCustomDurationDialog({required this.initialMinutes});

  final int initialMinutes;

  @override
  State<_FocusSetupCustomDurationDialog> createState() =>
      _FocusSetupCustomDurationDialogState();
}

class _FocusSetupCustomDurationDialogState
    extends State<_FocusSetupCustomDurationDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: widget.initialMinutes.toString(),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: FocusOraColors.surface,
      title: const Text('Custom focus timer'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: TextInputType.number,
        decoration: const InputDecoration(
          labelText: 'Duration in minutes',
          helperText: 'Choose between 5 and 180 minutes.',
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final value = int.tryParse(_controller.text.trim());
            if (value == null || value < 5 || value > 180) return;
            Navigator.pop(context, value);
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}
