import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/focusora_colors.dart';
import '../../../core/widgets/focus_horizon_art.dart';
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
        if (mounted) {
          unawaited(ref.read(focusSessionProvider.notifier).selectMode(initialMode));
        }
      });
    }
  }

  String _formatTime(int seconds) {
    final minutes = seconds ~/ 60;
    final remainder = seconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${remainder.toString().padLeft(2, '0')}';
  }

  Future<void> _chooseCustomDuration() async {
    final minutes = await showDialog<int>(
      context: context,
      builder: (_) => const _CustomDurationDialog(),
    );

    if (!mounted || minutes == null) return;
    await ref.read(focusSessionProvider.notifier).setCustomDuration(minutes);
  }

  void _selectMode(FocusMode mode) {
    if (mode == FocusMode.custom) {
      _chooseCustomDuration();
      return;
    }
    unawaited(ref.read(focusSessionProvider.notifier).selectMode(mode));
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(focusSessionProvider);
    final storageWarning = ref.watch(storageWarningProvider);
    final visibleStorageWarning = session.persistenceError ?? storageWarning;
    final isStopwatch = !session.mode.isCountdown;
    final displayedSeconds = isStopwatch
        ? session.elapsedSeconds
        : session.remainingSeconds;
    final progress = session.durationSeconds == 0
        ? 0.45
        : session.elapsedSeconds / session.durationSeconds;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Focus session',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 16, 22, 28),
              child: Column(
                children: <Widget>[
                  const Text(
                    'CHOOSE YOUR MODE',
                    style: TextStyle(
                      color: FocusOraColors.textSecondary,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.5,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      _modeChip(FocusMode.pomodoro, session),
                      _modeChip(FocusMode.deepFocus, session),
                      _modeChip(FocusMode.custom, session),
                      _modeChip(FocusMode.stopwatch, session),
                    ],
                  ),
                  const SizedBox(height: 38),
                  Text(
                    'FOCUS HORIZON',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: FocusOraColors.textSecondary,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.8,
                        ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _formatTime(displayedSeconds),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 72,
                      height: 1,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -2.5,
                      fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    session.isComplete
                        ? 'Session complete. Take a short reset.'
                        : session.isRunning
                            ? 'Stay with one task.'
                            : isStopwatch
                                ? 'Start the stopwatch when you begin studying.'
                                : 'Take a breath. Begin when ready.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: FocusOraColors.textSecondary,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 20),
                  FocusHorizonArt(height: 150, progress: progress),
                  const SizedBox(height: 26),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () {
                        final controller = ref.read(focusSessionProvider.notifier);
                        if (session.isRunning) {
                          unawaited(controller.pause());
                        } else {
                          unawaited(controller.start());
                        }
                      },
                      icon: Icon(
                        session.isRunning
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                      ),
                      label: Text(
                        session.isComplete
                            ? 'Start again'
                            : session.isRunning
                                ? 'Pause session'
                                : 'Start session',
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => unawaited(
                        ref.read(focusSessionProvider.notifier).reset(),
                      ),
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Reset timer'),
                    ),
                  ),
                  if (session.mode == FocusMode.stopwatch &&
                      session.elapsedSeconds > 0 &&
                      !session.isComplete) ...<Widget>[
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () => unawaited(
                          ref.read(focusSessionProvider.notifier).finishStopwatch(),
                        ),
                        icon: const Icon(Icons.check_circle_outline_rounded),
                        label: const Text('Finish session'),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Text(
                    session.mode == FocusMode.stopwatch
                        ? 'COUNT-UP SESSION'
                        : '${session.mode.label.toUpperCase()} · ${session.durationSeconds ~/ 60} MINUTES',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: FocusOraColors.textSecondary,
                          letterSpacing: 1.1,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Completed sessions are saved on this device. A running timer can be restored after reopening FocusOra. Notifications are not enabled yet.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: FocusOraColors.textSecondary,
                      fontSize: 11,
                      height: 1.45,
                    ),
                  ),
                  if (visibleStorageWarning != null) ...<Widget>[
                    const SizedBox(height: 12),
                    Text(
                      visibleStorageWarning,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: FocusOraColors.accent,
                        fontSize: 11,
                        height: 1.4,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _modeChip(FocusMode mode, FocusSessionState session) {
    return ChoiceChip(
      label: Text(mode.label),
      selected: session.mode == mode,
      onSelected: session.isRunning ? null : (_) => _selectMode(mode),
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
      setState(() {
        _errorText = 'Enter a whole number from 1 to 180.';
      });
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
          if (_errorText != null) {
            setState(() => _errorText = null);
          }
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
