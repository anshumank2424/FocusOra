import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../data/local/focus_stats_store.dart';
import 'widgets/focus_horizon_painter.dart';

enum FocusMode { timer, stopwatch }

class FocusDashboardScreen extends StatefulWidget {
  const FocusDashboardScreen({super.key});

  @override
  State<FocusDashboardScreen> createState() => _FocusDashboardScreenState();
}

class _FocusDashboardScreenState extends State<FocusDashboardScreen> {
  static const List<int> _presets = [15, 25, 45, 60];

  Timer? _ticker;
  FocusMode _mode = FocusMode.timer;
  Duration _selectedDuration = const Duration(minutes: 25);
  Duration _remaining = const Duration(minutes: 25);
  Duration _stopwatchElapsed = Duration.zero;
  final Stopwatch _stopwatch = Stopwatch();

  bool _isRunning = false;
  bool _isLoadingStats = true;
  FocusStats _stats = const FocusStats.empty();

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _stopwatch.stop();
    super.dispose();
  }

  Future<void> _loadStats() async {
    try {
      final stats = await FocusStatsStore.load();
      if (!mounted) return;
      setState(() {
        _stats = stats;
        _isLoadingStats = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoadingStats = false);
    }
  }

  void _selectMode(FocusMode mode) {
    if (_isRunning || _mode == mode) return;
    setState(() {
      _mode = mode;
      _remaining = _selectedDuration;
      _stopwatch.reset();
      _stopwatchElapsed = Duration.zero;
    });
  }

  void _selectPreset(int minutes) {
    if (_isRunning) return;
    setState(() {
      _selectedDuration = Duration(minutes: minutes);
      _remaining = _selectedDuration;
    });
  }

  void _toggleTimer() {
    if (_isLoadingStats) return;

    if (_isRunning) {
      _ticker?.cancel();
      if (_mode == FocusMode.stopwatch) _stopwatch.stop();
      setState(() => _isRunning = false);
      return;
    }

    if (_mode == FocusMode.timer && _remaining == Duration.zero) {
      _remaining = _selectedDuration;
    }

    if (_mode == FocusMode.stopwatch) _stopwatch.start();

    setState(() => _isRunning = true);
    _ticker = Timer.periodic(
      _mode == FocusMode.timer
          ? const Duration(seconds: 1)
          : const Duration(milliseconds: 200),
      (_) {
        if (!mounted) return;
        if (_mode == FocusMode.timer) {
          if (_remaining.inSeconds <= 1) {
            _ticker?.cancel();
            setState(() {
              _remaining = Duration.zero;
              _isRunning = false;
            });
            _completeSession(_selectedDuration.inMinutes);
          } else {
            setState(() {
              _remaining -= const Duration(seconds: 1);
            });
          }
        } else {
          setState(() {
            _stopwatchElapsed = _stopwatch.elapsed;
          });
        }
      },
    );
  }

  void _resetTimer() {
    _ticker?.cancel();
    _stopwatch
      ..stop()
      ..reset();
    setState(() {
      _isRunning = false;
      _remaining = _selectedDuration;
      _stopwatchElapsed = Duration.zero;
    });
  }

  Future<void> _completeSession(int minutes) async {
    try {
      final updated = await FocusStatsStore.recordSession(
        current: _stats,
        minutes: minutes,
      );
      if (!mounted) return;
      setState(() => _stats = updated);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Session complete. You earned $minutes XP.'),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Session finished, but stats could not be saved.'),
        ),
      );
    }
  }

  Future<void> _saveStopwatchSession() async {
    final minutes = (_stopwatchElapsed.inSeconds / 60).round();
    if (minutes < 1) return;

    _ticker?.cancel();
    _stopwatch
      ..stop()
      ..reset();
    setState(() {
      _isRunning = false;
      _stopwatchElapsed = Duration.zero;
    });

    await _completeSession(minutes);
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

  @override
  Widget build(BuildContext context) {
    final displayedDuration =
        _mode == FocusMode.timer ? _remaining : _stopwatchElapsed;
    final progress = _mode == FocusMode.timer
        ? 1 - (_remaining.inSeconds / _selectedDuration.inSeconds)
        : 0.28;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(),
              const SizedBox(height: 30),
              const Text(
                'Make room for\ndeep work.',
                style: TextStyle(
                  fontSize: 31,
                  height: 1.13,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.9,
                ),
              ),
              const SizedBox(height: 9),
              Text(
                'One focused session at a time.',
                style: TextStyle(
                  color: AppTheme.muted.withOpacity(0.9),
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 25),
              _buildFocusCard(displayedDuration, progress),
              const SizedBox(height: 22),
              _buildStatsGrid(),
              const SizedBox(height: 23),
              _buildEncouragementCard(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        Container(
          width: 43,
          height: 43,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFFBDAAFF), Color(0xFF7C65DB)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(15),
          ),
          child: const Icon(
            Icons.waves_rounded,
            color: Color(0xFF19142B),
            size: 25,
          ),
        ),
        const SizedBox(width: 11),
        const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'FocusOra',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            SizedBox(height: 1),
            Text(
              'YOUR SPACE TO FOCUS',
              style: TextStyle(
                color: AppTheme.muted,
                fontSize: 9,
                letterSpacing: 1.45,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const Spacer(),
        _buildHeaderPill(
          icon: Icons.local_fire_department_rounded,
          value: _isLoadingStats ? '—' : '${_stats.currentStreak} day',
          tint: const Color(0xFFFFB86B),
        ),
      ],
    );
  }

  Widget _buildHeaderPill({
    required IconData icon,
    required String value,
    required Color tint,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: Colors.white.withOpacity(0.07)),
      ),
      child: Row(
        children: [
          Icon(icon, color: tint, size: 16),
          const SizedBox(width: 5),
          Text(
            value,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }

  Widget _buildFocusCard(Duration displayedDuration, double progress) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 17),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF242039), Color(0xFF171625), Color(0xFF171A28)],
        ),
        borderRadius: BorderRadius.circular(25),
        border: Border.all(color: AppTheme.primary.withOpacity(0.18)),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primary.withOpacity(0.07),
            blurRadius: 28,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Text(
                'FOCUS HORIZON',
                style: TextStyle(
                  color: AppTheme.primarySoft,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.6,
                ),
              ),
              const Spacer(),
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: _isRunning ? AppTheme.mint : AppTheme.primary,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: (_isRunning ? AppTheme.mint : AppTheme.primary)
                          .withOpacity(0.55),
                      blurRadius: 8,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Text(
                _isRunning ? 'IN SESSION' : 'READY WHEN YOU ARE',
                style: TextStyle(
                  color: AppTheme.muted.withOpacity(0.9),
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                ),
              ),
            ],
          ),
          const SizedBox(height: 13),
          _buildModeSelector(),
          const SizedBox(height: 12),
          SizedBox(
            height: 126,
            width: double.infinity,
            child: Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: FocusHorizonPainter(progress: progress),
                  ),
                ),
                Align(
                  alignment: const Alignment(0, -0.05),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _formatDuration(displayedDuration),
                        style: const TextStyle(
                          fontSize: 48,
                          height: 1,
                          fontWeight: FontWeight.w300,
                          letterSpacing: -2.3,
                          fontFeatures: [],
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        _mode == FocusMode.timer
                            ? 'MINUTES OF INTENTION'
                            : 'TIME IN FOCUS',
                        style: TextStyle(
                          color: AppTheme.muted.withOpacity(0.9),
                          fontSize: 9,
                          letterSpacing: 1.35,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (_mode == FocusMode.timer) ...[
            const SizedBox(height: 7),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              children: _presets.map((minutes) {
                final selected = _selectedDuration.inMinutes == minutes;
                return ChoiceChip(
                  label: Text('$minutes min'),
                  selected: selected,
                  onSelected: _isRunning ? null : (_) => _selectPreset(minutes),
                  labelStyle: TextStyle(
                    fontSize: 11,
                    color: selected
                        ? AppTheme.primarySoft
                        : AppTheme.muted,
                    fontWeight: FontWeight.w700,
                  ),
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  side: BorderSide(
                    color: selected
                        ? AppTheme.primary.withOpacity(0.5)
                        : Colors.white.withOpacity(0.07),
                  ),
                );
              }).toList(),
            ),
          ],
          const SizedBox(height: 17),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: FilledButton.icon(
                  onPressed: _toggleTimer,
                  icon: Icon(
                    _isRunning ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    size: 21,
                  ),
                  label: Text(
                    _isRunning
                        ? 'Pause session'
                        : _mode == FocusMode.timer
                            ? 'Start focusing'
                            : 'Start stopwatch',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: OutlinedButton.icon(
                  onPressed: _resetTimer,
                  icon: const Icon(Icons.refresh_rounded, size: 19),
                  label: const Text('Reset'),
                ),
              ),
            ],
          ),
          if (_mode == FocusMode.stopwatch &&
              _stopwatchElapsed.inSeconds >= 60) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: TextButton.icon(
                onPressed: _saveStopwatchSession,
                icon: const Icon(Icons.check_circle_outline_rounded),
                label: const Text('Save this focus session'),
                style: TextButton.styleFrom(
                  foregroundColor: AppTheme.mint,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildModeSelector() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.18),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          _modeButton(
            label: 'Focus timer',
            icon: Icons.hourglass_bottom_rounded,
            mode: FocusMode.timer,
          ),
          _modeButton(
            label: 'Stopwatch',
            icon: Icons.timer_outlined,
            mode: FocusMode.stopwatch,
          ),
        ],
      ),
    );
  }

  Widget _modeButton({
    required String label,
    required IconData icon,
    required FocusMode mode,
  }) {
    final selected = _mode == mode;
    return Expanded(
      child: Material(
        color: selected ? AppTheme.elevatedSurface : Colors.transparent,
        borderRadius: BorderRadius.circular(11),
        child: InkWell(
          borderRadius: BorderRadius.circular(11),
          onTap: _isRunning ? null : () => _selectMode(mode),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 5),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 15,
                  color: selected ? AppTheme.primarySoft : AppTheme.muted,
                ),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    color: selected ? Colors.white : AppTheme.muted,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatsGrid() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(bottom: 12, left: 2),
          child: Text(
            'YOUR PROGRESS',
            style: TextStyle(
              color: AppTheme.muted,
              fontSize: 10,
              letterSpacing: 1.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 11,
          mainAxisSpacing: 11,
          childAspectRatio: 2.05,
          children: [
            _statCard(
              icon: Icons.bolt_rounded,
              label: 'Total XP',
              value: _isLoadingStats ? '—' : _stats.xpPoints.toString(),
              tint: AppTheme.primarySoft,
            ),
            _statCard(
              icon: Icons.task_alt_rounded,
              label: 'Sessions',
              value: _isLoadingStats
                  ? '—'
                  : _stats.completedSessions.toString(),
              tint: AppTheme.mint,
            ),
            _statCard(
              icon: Icons.schedule_rounded,
              label: 'Focus time',
              value: _formatTotalMinutes(_stats.totalFocusMinutes),
              tint: const Color(0xFFFFC28A),
            ),
            _statCard(
              icon: Icons.local_fire_department_rounded,
              label: 'Day streak',
              value: _isLoadingStats
                  ? '—'
                  : _stats.currentStreak.toString(),
              tint: const Color(0xFFFFA47D),
            ),
          ],
        ),
      ],
    );
  }

  Widget _statCard({
    required IconData icon,
    required String label,
    required String value,
    required Color tint,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withOpacity(0.055)),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: tint.withOpacity(0.12),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, size: 18, color: tint),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppTheme.muted,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEncouragementCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: AppTheme.elevatedSurface.withOpacity(0.7),
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: Colors.white.withOpacity(0.055)),
      ),
      child: Row(
        children: [
          Container(
            width: 39,
            height: 39,
            decoration: BoxDecoration(
              color: AppTheme.mint.withOpacity(0.12),
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Icon(
              Icons.spa_rounded,
              color: AppTheme.mint,
              size: 21,
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Small steps count.',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                ),
                SizedBox(height: 3),
                Text(
                  'Build consistency, not pressure. Your next session is a fresh start.',
                  style: TextStyle(
                    color: AppTheme.muted,
                    height: 1.35,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatTotalMinutes(int totalMinutes) {
    if (totalMinutes < 60) return '$totalMinutes min';
    final hours = totalMinutes ~/ 60;
    final minutes = totalMinutes % 60;
    return minutes == 0 ? '$hours hr' : '$hours hr $minutes m';
  }
}
