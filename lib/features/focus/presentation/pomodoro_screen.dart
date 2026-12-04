import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../data/local/focus_stats_store.dart';
import 'session_completed_screen.dart';

enum PomodoroPhase { focus, shortBreak, longBreak }

class PomodoroScreen extends StatefulWidget {
  const PomodoroScreen({
    super.key,
    required this.onUseFocusTimer,
    this.onOpenAnalytics,
    this.focusDuration = const Duration(minutes: 25),
    this.shortBreakDuration = const Duration(minutes: 5),
    this.longBreakDuration = const Duration(minutes: 15),
  })  : assert(focusDuration > Duration.zero),
        assert(shortBreakDuration > Duration.zero),
        assert(longBreakDuration > Duration.zero);

  final VoidCallback onUseFocusTimer;
  final VoidCallback? onOpenAnalytics;
  final Duration focusDuration;
  final Duration shortBreakDuration;
  final Duration longBreakDuration;

  @override
  State<PomodoroScreen> createState() => _PomodoroScreenState();
}

class _PomodoroScreenState extends State<PomodoroScreen> {
  final Stopwatch _clock = Stopwatch();
  Timer? _ticker;

  PomodoroPhase _phase = PomodoroPhase.focus;
  Duration _remaining = const Duration(minutes: 25);
  DateTime? _phaseStartedAt;

  bool _isRunning = false;
  bool _isSaving = false;
  bool _completionNeedsSave = false;
  int _completedFocusIntervals = 0;
  FocusStats _stats = const FocusStats.empty();

  Duration get _phaseDuration {
    switch (_phase) {
      case PomodoroPhase.focus:
        return widget.focusDuration;
      case PomodoroPhase.shortBreak:
        return widget.shortBreakDuration;
      case PomodoroPhase.longBreak:
        return widget.longBreakDuration;
    }
  }

  String get _phaseLabel {
    switch (_phase) {
      case PomodoroPhase.focus:
        return 'Focus';
      case PomodoroPhase.shortBreak:
        return 'Short break';
      case PomodoroPhase.longBreak:
        return 'Long break';
    }
  }

  String get _startLabel {
    switch (_phase) {
      case PomodoroPhase.focus:
        return 'Start focus block';
      case PomodoroPhase.shortBreak:
        return 'Start short break';
      case PomodoroPhase.longBreak:
        return 'Start long break';
    }
  }

  @override
  void initState() {
    super.initState();
    _remaining = widget.focusDuration;
    _loadStats();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _clock.stop();
    super.dispose();
  }

  Future<void> _loadStats() async {
    try {
      final stats = await FocusStatsStore.load();
      if (!mounted) return;
      setState(() => _stats = stats);
    } catch (_) {
      // Timer operation remains available even if reading saved totals fails.
    }
  }

  String _formatDuration(Duration duration) {
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    final seconds = duration.inSeconds.remainder(60);
    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:'
          '${minutes.toString().padLeft(2, '0')}:'
          '${seconds.toString().padLeft(2, '0')}';
    }
    return '${duration.inMinutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }

  double get _progress {
    final totalMilliseconds = _phaseDuration.inMilliseconds;
    if (totalMilliseconds <= 0) return 0;
    final elapsed = totalMilliseconds - _remaining.inMilliseconds;
    return (elapsed / totalMilliseconds).clamp(0.0, 1.0);
  }

  void _selectPhase(PomodoroPhase phase) {
    if (_isRunning || _isSaving) return;
    _ticker?.cancel();
    _clock
      ..stop()
      ..reset();
    setState(() {
      _phase = phase;
      _remaining = _phaseDurationFor(phase);
      _phaseStartedAt = null;
      _completionNeedsSave = false;
    });
  }

  Duration _phaseDurationFor(PomodoroPhase phase) {
    switch (phase) {
      case PomodoroPhase.focus:
        return widget.focusDuration;
      case PomodoroPhase.shortBreak:
        return widget.shortBreakDuration;
      case PomodoroPhase.longBreak:
        return widget.longBreakDuration;
    }
  }

  void _toggleTimer() {
    if (_isSaving) return;

    if (_completionNeedsSave) {
      _saveCompletedFocusBlock();
      return;
    }

    if (_isRunning) {
      _ticker?.cancel();
      _clock.stop();
      final remaining = _phaseDuration - _clock.elapsed;
      setState(() {
        _isRunning = false;
        _remaining = remaining.isNegative ? Duration.zero : remaining;
      });
      return;
    }

    if (_remaining <= Duration.zero) {
      _resetPhase();
    }

    _phaseStartedAt ??= DateTime.now();
    _clock.start();
    setState(() => _isRunning = true);
    _ticker = Timer.periodic(const Duration(milliseconds: 200), (_) {
      if (!mounted || !_isRunning) return;
      final remaining = _phaseDuration - _clock.elapsed;
      if (remaining <= Duration.zero) {
        _ticker?.cancel();
        _clock.stop();
        setState(() {
          _isRunning = false;
          _remaining = Duration.zero;
        });
        if (_phase == PomodoroPhase.focus) {
          _saveCompletedFocusBlock();
        } else {
          _finishBreak();
        }
      } else {
        setState(() => _remaining = remaining);
      }
    });
  }

  void _resetPhase() {
    _ticker?.cancel();
    _clock
      ..stop()
      ..reset();
    setState(() {
      _isRunning = false;
      _remaining = _phaseDuration;
      _phaseStartedAt = null;
      _completionNeedsSave = false;
    });
  }

  void _skipPhase() {
    if (_isRunning || _isSaving || _completionNeedsSave) return;
    _ticker?.cancel();
    _clock
      ..stop()
      ..reset();

    final nextPhase = _phase == PomodoroPhase.focus
        ? (_completedFocusIntervals > 0 && _completedFocusIntervals % 4 == 0
            ? PomodoroPhase.longBreak
            : PomodoroPhase.shortBreak)
        : PomodoroPhase.focus;

    setState(() {
      _phase = nextPhase;
      _remaining = _phaseDurationFor(nextPhase);
      _phaseStartedAt = null;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Phase skipped. No focus time or XP was added.'),
      ),
    );
  }

  void _finishBreak() {
    _clock.reset();
    setState(() {
      _phase = PomodoroPhase.focus;
      _remaining = widget.focusDuration;
      _phaseStartedAt = null;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Break complete. Your next focus block is ready.'),
      ),
    );
  }

  Future<void> _saveCompletedFocusBlock() async {
    if (_isSaving || _phase != PomodoroPhase.focus) return;
    setState(() {
      _isSaving = true;
      _isRunning = false;
      _completionNeedsSave = false;
    });

    final completedAt = DateTime.now();
    final startedAt = _phaseStartedAt ??
        completedAt.subtract(widget.focusDuration);

    try {
      final current = await FocusStatsStore.load();
      final updated = await FocusStatsStore.recordSession(
        current: current,
        minutes: widget.focusDuration.inMinutes,
        startedAt: startedAt,
        completedAt: completedAt,
        elapsedSeconds: widget.focusDuration.inSeconds,
        mode: 'pomodoro',
        subject: 'Self Study',
      );

      if (!mounted) return;
      final nextCount = _completedFocusIntervals + 1;
      final nextPhase = nextCount % 4 == 0
          ? PomodoroPhase.longBreak
          : PomodoroPhase.shortBreak;

      _clock.reset();
      setState(() {
        _stats = updated;
        _completedFocusIntervals = nextCount;
        _phase = nextPhase;
        _remaining = _phaseDurationFor(nextPhase);
        _phaseStartedAt = null;
        _isSaving = false;
      });

      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => SessionCompletedScreen(
            focusMinutes: widget.focusDuration.inMinutes,
            xpEarned: widget.focusDuration.inMinutes,
            completedSessions: updated.completedSessions,
            totalFocusMinutes: updated.totalFocusMinutes,
            onViewAnalytics: () {
              Navigator.of(context).pop();
              widget.onOpenAnalytics?.call();
            },
            onBackHome: () {
              Navigator.of(context).pop();
            },
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _completionNeedsSave = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Focus block finished, but could not be saved. Tap the save button to retry.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final display = _formatDuration(_remaining);
    final phaseColor = _phase == PomodoroPhase.focus
        ? AppTheme.brandPurple
        : AppTheme.success;

    return Scaffold(
      appBar: AppBar(title: const Text('Pomodoro')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        children: [
          const Text(
            'Work in focused intervals.',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.45,
            ),
          ),
          const SizedBox(height: 7),
          const Text(
            'Focus for 25 minutes, rest for 5, and take a longer break after four completed focus blocks.',
            style: TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 13,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 22),
          SegmentedButton<PomodoroPhase>(
            segments: const [
              ButtonSegment(
                value: PomodoroPhase.focus,
                label: Text('Focus'),
              ),
              ButtonSegment(
                value: PomodoroPhase.shortBreak,
                label: Text('Short'),
              ),
              ButtonSegment(
                value: PomodoroPhase.longBreak,
                label: Text('Long'),
              ),
            ],
            selected: {_phase},
            onSelectionChanged: (selection) {
              if (selection.isNotEmpty) _selectPhase(selection.first);
            },
            showSelectedIcon: false,
          ),
          const SizedBox(height: 25),
          Center(
            child: SizedBox(
              width: 244,
              height: 244,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox.expand(
                    child: CircularProgressIndicator(
                      value: 1,
                      strokeWidth: 9,
                      color: AppTheme.elevatedSurface,
                      strokeCap: StrokeCap.round,
                    ),
                  ),
                  SizedBox.expand(
                    child: CircularProgressIndicator(
                      value: _progress,
                      strokeWidth: 9,
                      color: phaseColor,
                      strokeCap: StrokeCap.round,
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _phaseLabel.toUpperCase(),
                        style: const TextStyle(
                          color: AppTheme.textSecondary,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.4,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        display,
                        style: const TextStyle(
                          fontSize: 43,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -1.6,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        _phase == PomodoroPhase.focus
                            ? 'Focus interval'
                            : 'Break interval',
                        style: const TextStyle(
                          color: AppTheme.textSecondary,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 23),
          Row(
            children: [
              Expanded(
                child: _PomodoroInfoCard(
                  label: 'Focus',
                  value: '${widget.focusDuration.inMinutes} min',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _PomodoroInfoCard(
                  label: 'Short break',
                  value: '${widget.shortBreakDuration.inMinutes} min',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _PomodoroInfoCard(
                  label: 'Long break',
                  value: '${widget.longBreakDuration.inMinutes} min',
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 54,
            child: FilledButton.icon(
              onPressed: _isSaving ? null : _toggleTimer,
              icon: Icon(
                _isSaving
                    ? Icons.sync_rounded
                    : _completionNeedsSave
                        ? Icons.save_rounded
                        : _isRunning
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
              ),
              label: Text(
                _isSaving
                    ? 'Saving focus block…'
                    : _completionNeedsSave
                        ? 'Retry saving focus block'
                        : _isRunning
                            ? 'Pause ${_phaseLabel.toLowerCase()}'
                            : _remaining == _phaseDuration
                                ? _startLabel
                                : 'Resume ${_phaseLabel.toLowerCase()}',
              ),
            ),
          ),
          const SizedBox(height: 9),
          OutlinedButton.icon(
            onPressed: _isRunning || _isSaving || _completionNeedsSave
                ? null
                : _resetPhase,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Reset phase'),
          ),
          const SizedBox(height: 9),
          TextButton.icon(
            onPressed: _isRunning || _isSaving || _completionNeedsSave
                ? null
                : _skipPhase,
            icon: const Icon(Icons.skip_next_rounded, size: 18),
            label: const Text('Skip this phase'),
          ),
          const SizedBox(height: 9),
          Text(
            'Completed focus blocks in this run: $_completedFocusIntervals · Long break follows every fourth completed focus block.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 10,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 17),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(17),
              border: Border.all(color: AppTheme.borderSubtle),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.bolt_rounded,
                  color: AppTheme.brandLavender,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Lifetime focus sessions: ${_stats.completedSessions}',
                    style: const TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 19),
          OutlinedButton(
            onPressed: _isRunning || _isSaving || _completionNeedsSave
                ? null
                : widget.onUseFocusTimer,
            child: const Text('Use Focus Horizon timer instead'),
          ),
        ],
      ),
    );
  }
}

class _PomodoroInfoCard extends StatelessWidget {
  const _PomodoroInfoCard({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 13),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: AppTheme.borderSubtle),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: const TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 9,
              ),
            ),
          ],
        ),
      );
}
