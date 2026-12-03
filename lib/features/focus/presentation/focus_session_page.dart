import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/focusora_colors.dart';
import '../../../core/widgets/focus_horizon_art.dart';
import '../application/focus_session_controller.dart';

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
          ref.read(focusSessionProvider.notifier).selectMode(initialMode);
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
    final inputController = TextEditingController(text: '45');
    final minutes = await showDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Custom focus duration'),
        content: TextField(
          controller: inputController,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Minutes',
            helperText: 'Choose between 1 and 180 minutes.',
          ),
          onSubmitted: (value) {
            final parsed = int.tryParse(value);
            if (parsed != null && parsed >= 1 && parsed <= 180) {
              Navigator.of(dialogContext).pop(parsed);
            }
          },
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final parsed = int.tryParse(inputController.text.trim());
              if (parsed != null && parsed >= 1 && parsed <= 180) {
                Navigator.of(dialogContext).pop(parsed);
              }
            },
            child: const Text('Set timer'),
          ),
        ],
      ),
    );
    inputController.dispose();

    if (!mounted || minutes == null) return;
    ref.read(focusSessionProvider.notifier).setCustomDuration(minutes);
  }

  void _selectMode(FocusMode mode) {
    if (mode == FocusMode.custom) {
      _chooseCustomDuration();
      return;
    }
    ref.read(focusSessionProvider.notifier).selectMode(mode);
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(focusSessionProvider);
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
                          controller.pause();
                        } else {
                          controller.start();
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
                      onPressed: () =>
                          ref.read(focusSessionProvider.notifier).reset(),
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Reset timer'),
                    ),
                  ),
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
                    'Keep FocusOra open while you use this first timer build. Session recovery, notifications and saved history are planned for a later milestone.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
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
