import 'dart:async';

import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;
import 'package:flutter/material.dart';

import '../../../core/branding/focusora_brand.dart';
import '../../../core/theme/app_theme.dart';
import '../data/local/focus_stats_store.dart';
import 'session_completed_screen.dart';
import 'widgets/focus_horizon_painter.dart';

enum FocusMode { timer, stopwatch }

class FocusDashboardScreen extends StatefulWidget {
  const FocusDashboardScreen({
    super.key,
    this.onOpenAnalytics,
    this.onBackHome,
    this.initialDurationMinutes = 25,
    this.initialStopwatch = false,
    this.startImmediately = false,
    this.openCustomTimerOnStart = false,
  });

  final VoidCallback? onOpenAnalytics;
  final VoidCallback? onBackHome;
  final int initialDurationMinutes;
  final bool initialStopwatch;
  final bool startImmediately;
  final bool openCustomTimerOnStart;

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
  bool _isSavingSession = false;
  DateTime? _sessionStartedAt;
  FocusStats _stats = const FocusStats.empty();
  String _selectedSubject = 'Self Study';
  String _sessionNote = '';

  bool _initialLaunchHandled = false;

  @override
  void initState() {
    super.initState();
    _mode = widget.initialStopwatch ? FocusMode.stopwatch : FocusMode.timer;
    _selectedDuration = Duration(minutes: widget.initialDurationMinutes);
    _remaining = _selectedDuration;
    _loadStats();
  }

  void _handleInitialLaunch() {
    if (_initialLaunchHandled) return;
    _initialLaunchHandled = true;
    if (!widget.startImmediately && !widget.openCustomTimerOnStart) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.openCustomTimerOnStart) {
        _chooseCustomTimer();
      } else if (widget.initialStopwatch) {
        _startStopwatch();
      } else {
        _startTimerForMinutes(widget.initialDurationMinutes);
      }
    });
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
      _handleInitialLaunch();
    } catch (error) {
      if (kDebugMode) {
        debugPrint('FocusOra: stats load failed (${error.runtimeType}).');
      }
      if (!mounted) return;
      setState(() => _isLoadingStats = false);
      _handleInitialLaunch();
    }
  }

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning,';
    if (hour < 17) return 'Good afternoon,';
    return 'Good evening,';
  }

  void _startTimerForMinutes(int minutes) {
    if (_isRunning || _isLoadingStats) return;

    setState(() {
      _mode = FocusMode.timer;
      _sessionNote = '';
      _selectedDuration = Duration(minutes: minutes);
      _remaining = _selectedDuration;
      _stopwatch
        ..stop()
        ..reset();
      _stopwatchElapsed = Duration.zero;
      _sessionStartedAt = null;
    });

    _toggleTimer();
  }

  void _startStopwatch() {
    if (_isRunning || _isLoadingStats) return;

    setState(() {
      _mode = FocusMode.stopwatch;
      _sessionNote = '';
      _stopwatch
        ..stop()
        ..reset();
      _stopwatchElapsed = Duration.zero;
      _sessionStartedAt = null;
    });

    _toggleTimer();
  }

  Future<void> _chooseCustomTimer() async {
    if (_isRunning || _isLoadingStats) return;

    final controller = TextEditingController(text: '40');
    final minutes = await showDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppTheme.elevatedSurface,
        title: const Text('Custom focus timer'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Choose a session length between 1 and 180 minutes.',
              style: TextStyle(color: AppTheme.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: controller,
              autofocus: true,
              keyboardType: TextInputType.number,
              maxLength: 3,
              decoration: const InputDecoration(
                labelText: 'Duration',
                suffixText: 'minutes',
                counterText: '',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final value = int.tryParse(controller.text.trim());
              if (value == null || value < 1 || value > 180) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Enter a duration from 1 to 180 minutes.'),
                  ),
                );
                return;
              }
              Navigator.of(dialogContext).pop(value);
            },
            child: const Text('Start session'),
          ),
        ],
      ),
    );
    controller.dispose();

    if (!mounted || minutes == null || _isRunning) return;
    _startTimerForMinutes(minutes);
  }

  void _selectMode(FocusMode mode) {
    if (_isRunning || _mode == mode) return;
    setState(() {
      _mode = mode;
      _remaining = _selectedDuration;
      _stopwatch
        ..stop()
        ..reset();
      _stopwatchElapsed = Duration.zero;
      _sessionStartedAt = null;
    });
  }

  void _selectPreset(int minutes) {
    if (_isRunning) return;
    setState(() {
      _selectedDuration = Duration(minutes: minutes);
      _remaining = _selectedDuration;
      _sessionStartedAt = null;
      _stopwatch
        ..stop()
        ..reset();
      _stopwatchElapsed = Duration.zero;
    });
  }

  void _toggleTimer() {
    if (_isLoadingStats || _isSavingSession) return;

    if (_isRunning) {
      _ticker?.cancel();
      _stopwatch.stop();
      final elapsed = _stopwatch.elapsed;
      setState(() {
        _isRunning = false;
        if (_mode == FocusMode.timer) {
          _remaining = _selectedDuration - elapsed;
          if (_remaining.isNegative) _remaining = Duration.zero;
        } else {
          _stopwatchElapsed = elapsed;
        }
      });
      return;
    }

    if (_mode == FocusMode.timer && _remaining == Duration.zero) {
      _remaining = _selectedDuration;
      _stopwatch
        ..stop()
        ..reset();
      _sessionStartedAt = null;
    }

    _sessionStartedAt ??= DateTime.now();
    _stopwatch.start();
    setState(() => _isRunning = true);

    // A monotonic Stopwatch is the source of truth. The periodic timer only
    // refreshes the UI, so background delays do not accumulate as timer drift.
    _ticker = Timer.periodic(const Duration(milliseconds: 200), (_) {
      if (!mounted || !_isRunning) return;
      final elapsed = _stopwatch.elapsed;

      if (_mode == FocusMode.timer) {
        final remaining = _selectedDuration - elapsed;
        if (remaining <= Duration.zero) {
          _ticker?.cancel();
          _stopwatch.stop();
          setState(() {
            _remaining = Duration.zero;
            _isRunning = false;
          });
          _completeSession(
            minutes: _selectedDuration.inMinutes,
            elapsedSeconds: _selectedDuration.inSeconds,
          );
        } else {
          setState(() => _remaining = remaining);
        }
      } else {
        setState(() => _stopwatchElapsed = elapsed);
      }
    });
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
      _sessionStartedAt = null;
    });
  }

  Future<void> _completeSession({
    required int minutes,
    required int elapsedSeconds,
  }) async {
    if (_isSavingSession || minutes < 1) return;

    setState(() => _isSavingSession = true);
    final completedAt = DateTime.now();
    final startedAt = _sessionStartedAt ??
        completedAt.subtract(Duration(seconds: elapsedSeconds));

    try {
      if (kDebugMode) debugPrint('FocusOra: session save requested.');
      final updated = await FocusStatsStore.recordSession(
        minutes: minutes,
        startedAt: startedAt,
        completedAt: completedAt,
        elapsedSeconds: elapsedSeconds,
        mode: _mode == FocusMode.stopwatch ? 'stopwatch' : 'timer',
        subject: _selectedSubject,
        note: _sessionNote,
      );
      if (kDebugMode) debugPrint('FocusOra: session save completed.');
      if (!mounted) return;
      setState(() => _stats = updated);

      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => SessionCompletedScreen(
            focusMinutes: minutes,
            xpEarned: minutes,
            completedSessions: updated.completedSessions,
            totalFocusMinutes: updated.totalFocusMinutes,
            onViewAnalytics: widget.onOpenAnalytics,
            onBackHome: widget.onBackHome,
          ),
        ),
      );
    } catch (error) {
      if (kDebugMode) {
        debugPrint('FocusOra: session save failed (${error.runtimeType}).');
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Session finished, but stats could not be saved.'),
        ),
      );
    } finally {
      if (mounted) {
        _ticker?.cancel();
        _stopwatch
          ..stop()
          ..reset();
        setState(() {
          _isRunning = false;
          _isSavingSession = false;
          _remaining = _selectedDuration;
          _stopwatchElapsed = Duration.zero;
          _sessionStartedAt = null;
          _sessionNote = '';
        });
      }
    }
  }

  Future<void> _saveStopwatchSession() async {
    final elapsed = _stopwatch.elapsed;
    final minutes = elapsed.inMinutes;
    if (minutes < 1) return;

    _ticker?.cancel();
    _stopwatch.stop();
    setState(() {
      _isRunning = false;
      _stopwatchElapsed = elapsed;
    });

    await _completeSession(
      minutes: minutes,
      elapsedSeconds: elapsed.inSeconds,
    );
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
              const SizedBox(height: 34),
              Text(
                _greeting(),
                style: const TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 7),
              const Text(
                'Ready to focus?',
                style: TextStyle(
                  fontSize: 30,
                  height: 1.12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.9,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Make a little progress. Let it add up.',
                style: TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 25),
              _buildFocusCard(displayedDuration, progress),
              const SizedBox(height: 27),
              _buildQuickStart(),
              const SizedBox(height: 25),
              _buildStatsGrid(),
              const SizedBox(height: 22),
              _buildEncouragementCard(),
              const SizedBox(height: 25),
              const Center(
                child: Text(
                  'SMALL STEPS. DEEP WORK. REAL PROGRESS.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.25,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const FocusOraBrand(markSize: 44),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerRight,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(30),
              border: Border.all(color: AppTheme.borderSubtle),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.bolt_rounded, color: AppTheme.focusAccent, size: 15),
                SizedBox(width: 7),
                Text(
                  'ONE DAY AT A TIME',
                  style: TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.05,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFocusCard(Duration displayedDuration, double progress) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 17),
      decoration: BoxDecoration(
        gradient: AppTheme.focusCardGradient,
        borderRadius: BorderRadius.circular(25),
        border: Border.all(color: AppTheme.brandPurple.withOpacity(0.18)),
        boxShadow: [
          BoxShadow(
            color: AppTheme.brandPurple.withOpacity(0.07),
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
                  color: AppTheme.brandLavender,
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
                  color: _isRunning ? AppTheme.success : AppTheme.brandPurple,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: (_isRunning ? AppTheme.success : AppTheme.brandPurple)
                          .withOpacity(0.55),
                      blurRadius: 8,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Text(
                _isRunning ? 'IN SESSION' : 'READY',
                style: TextStyle(
                  color: AppTheme.textSecondary.withOpacity(0.9),
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                ),
              ),
            ],
          ),
          const SizedBox(height: 13),
          _buildModeSelector(),
          const SizedBox(height: 11),
          Row(
            children: [
              _buildSubjectSelector(),
              const Spacer(),
              if (_mode == FocusMode.timer &&
                  _selectedDuration.inMinutes >= 45)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.brandPurple.withOpacity(0.16),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'DEEP FOCUS',
                    style: TextStyle(
                      color: AppTheme.brandLavender,
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
            ],
          ),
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
                          fontFamily: AppTheme.fontFamily,
                          fontSize: 48,
                          height: 1,
                          fontWeight: FontWeight.w400,
                          letterSpacing: -2.3,
                          fontFeatures: [FontFeature.tabularFigures()],
                          fontVariations: [FontVariation('wght', 400)],
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        _mode == FocusMode.timer
                            ? 'MINUTES OF INTENTION'
                            : 'TIME IN FOCUS',
                        style: TextStyle(
                          color: AppTheme.textSecondary.withOpacity(0.9),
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
                        ? AppTheme.brandLavender
                        : AppTheme.textSecondary,
                    fontWeight: FontWeight.w700,
                  ),
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  side: BorderSide(
                    color: selected
                        ? AppTheme.brandPurple.withOpacity(0.5)
                        : AppTheme.borderSubtle,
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
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _editSessionNote,
              icon: const Icon(Icons.edit_note_rounded, size: 18),
              label: Text(
                _sessionNote.isEmpty ? 'Add session note' : 'Edit session note',
              ),
              style: TextButton.styleFrom(
                foregroundColor: AppTheme.brandLavender,
              ),
            ),
          ),
          if (_isRunning)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: _confirmEndSession,
                icon: const Icon(Icons.stop_circle_outlined, size: 18),
                label: const Text('End session'),
                style: TextButton.styleFrom(
                  foregroundColor: AppTheme.error,
                ),
              ),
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
                  foregroundColor: AppTheme.success,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSubjectSelector() {
    const subjects = [
      'Self Study',
      'Physics',
      'Chemistry',
      'Mathematics',
      'Biology',
      'Reading',
    ];

    return PopupMenuButton<String>(
      enabled: !_isRunning,
      onSelected: (value) => setState(() => _selectedSubject = value),
      itemBuilder: (context) => subjects
          .map((subject) => PopupMenuItem<String>(
                value: subject,
                child: Text(subject),
              ))
          .toList(),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        decoration: BoxDecoration(
          color: AppTheme.background.withOpacity(0.72),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppTheme.borderSubtle),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.menu_book_outlined,
              color: AppTheme.brandLavender,
              size: 15,
            ),
            const SizedBox(width: 7),
            Text(
              _selectedSubject,
              style: const TextStyle(
                color: AppTheme.textPrimary,
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(width: 4),
            const Icon(
              Icons.keyboard_arrow_down_rounded,
              color: AppTheme.textSecondary,
              size: 16,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _editSessionNote() async {
    final controller = TextEditingController(text: _sessionNote);
    final note = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppTheme.elevatedSurface,
        title: const Text('Session note'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: controller,
              autofocus: true,
              maxLines: 3,
              maxLength: 160,
              decoration: const InputDecoration(
                hintText: 'What are you focusing on?',
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'This note will be saved with the completed session in your local history.',
              style: TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 11,
                height: 1.4,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(controller.text),
            child: const Text('Save note'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (!mounted || note == null) return;
    setState(() => _sessionNote = note.trim());
  }

  Future<void> _confirmEndSession() async {
    if (_isSavingSession || !_isRunning) return;
    _ticker?.cancel();
    _stopwatch.stop();
    final elapsedAtPrompt = _stopwatch.elapsed;
    setState(() {
      _isRunning = false;
      if (_mode == FocusMode.timer) {
        _remaining = _selectedDuration - elapsedAtPrompt;
        if (_remaining.isNegative) _remaining = Duration.zero;
      } else {
        _stopwatchElapsed = elapsedAtPrompt;
      }
    });

    final shouldEnd = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppTheme.elevatedSurface,
        title: const Text('End this session?'),
        content: const Text(
          'Completed focus time will be saved. Sessions shorter than one minute are not counted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Keep focusing'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('End session'),
          ),
        ],
      ),
    );

    if (!mounted) return;
    if (shouldEnd != true) {
      _toggleTimer();
      return;
    }

    final elapsed = _stopwatch.elapsed;
    final minutes = elapsed.inMinutes;

    if (minutes < 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Session was too short to add to saved focus time.'),
        ),
      );
      return;
    }

    await _completeSession(
      minutes: minutes,
      elapsedSeconds: elapsed.inSeconds,
    );
  }

  Widget _buildModeSelector() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppTheme.background.withOpacity(0.72),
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
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 13,
                  color: selected ? AppTheme.brandLavender : AppTheme.textSecondary,
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    label == 'Focus timer' ? 'Timer' : label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10,
                      color: selected ? AppTheme.textPrimary : AppTheme.textSecondary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildQuickStart() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Choose your focus mode',
          style: TextStyle(
            fontSize: 21,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.35,
          ),
        ),
        const SizedBox(height: 15),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 1.75,
          children: [
            _quickModeCard(
              icon: Icons.timer_outlined,
              title: 'Pomodoro',
              subtitle: '25-minute session',
              onTap: () => _startTimerForMinutes(25),
            ),
            _quickModeCard(
              icon: Icons.auto_awesome_rounded,
              title: 'Deep Focus',
              subtitle: '50-minute session',
              onTap: () => _startTimerForMinutes(50),
            ),
            _quickModeCard(
              icon: Icons.av_timer_rounded,
              title: 'Stopwatch',
              subtitle: 'Count-up timer',
              onTap: _startStopwatch,
            ),
            _quickModeCard(
              icon: Icons.tune_rounded,
              title: 'Custom timer',
              subtitle: 'Choose 1–180 minutes',
              onTap: _chooseCustomTimer,
            ),
          ],
        ),
      ],
    );
  }

  Widget _quickModeCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: AppTheme.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: _isRunning || _isLoadingStats ? null : onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.fromLTRB(15, 13, 12, 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppTheme.borderSubtle),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: AppTheme.success, size: 21),
              const Spacer(),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppTheme.textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 10,
                ),
              ),
            ],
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
              color: AppTheme.textSecondary,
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
              tint: AppTheme.brandLavender,
            ),
            _statCard(
              icon: Icons.task_alt_rounded,
              label: 'Sessions',
              value: _isLoadingStats
                  ? '—'
                  : _stats.completedSessions.toString(),
              tint: AppTheme.success,
            ),
            _statCard(
              icon: Icons.schedule_rounded,
              label: 'Focus time',
              value: _isLoadingStats
                  ? '—'
                  : _formatTotalMinutes(_stats.totalFocusMinutes),
              tint: AppTheme.focusAccent,
            ),
            _statCard(
              icon: Icons.local_fire_department_rounded,
              label: 'Day streak',
              value: _isLoadingStats
                  ? '—'
                  : _stats.currentStreak.toString(),
              tint: AppTheme.streakAccent,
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
        border: Border.all(color: AppTheme.borderSubtle),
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
                    color: AppTheme.textSecondary,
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
        color: AppTheme.overlaySurface,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: AppTheme.borderSubtle),
      ),
      child: Row(
        children: [
          Container(
            width: 39,
            height: 39,
            decoration: BoxDecoration(
              color: AppTheme.success.withOpacity(0.12),
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Icon(
              Icons.spa_rounded,
              color: AppTheme.success,
              size: 21,
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Start smaller than you think.',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                ),
                SizedBox(height: 3),
                Text(
                  'Choose one task, silence the distractions, and give it your full attention for one focused block.',
                  style: TextStyle(
                    color: AppTheme.textSecondary,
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
