import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../data/local/focus_stats_store.dart';

class PomodoroScreen extends StatefulWidget {
  const PomodoroScreen({
    super.key,
    required this.onUseFocusTimer,
  });

  final VoidCallback onUseFocusTimer;

  @override
  State<PomodoroScreen> createState() => _PomodoroScreenState();
}

class _PomodoroScreenState extends State<PomodoroScreen> {
  String _selectedPhase = 'Focus';

  int get _minutes {
    switch (_selectedPhase) {
      case 'Short break':
        return 5;
      case 'Long break':
        return 15;
      default:
        return 25;
    }
  }

  @override
  Widget build(BuildContext context) {
    final display = (_minutes < 10 ? '0' : '') + _minutes.toString() + ':00';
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
            'A work block followed by a short rest can make it easier to keep a steady rhythm.',
            style: TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 13,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 26),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'Focus', label: Text('Focus')),
              ButtonSegment(value: 'Short break', label: Text('Short')),
              ButtonSegment(value: 'Long break', label: Text('Long')),
            ],
            selected: {_selectedPhase},
            onSelectionChanged: (value) {
              setState(() => _selectedPhase = value.first);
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
                  const SizedBox.expand(
                    child: CircularProgressIndicator(
                      value: 1,
                      strokeWidth: 9,
                      color: AppTheme.elevatedSurface,
                      strokeCap: StrokeCap.round,
                    ),
                  ),
                  SizedBox.expand(
                    child: CircularProgressIndicator(
                      value: 1,
                      strokeWidth: 9,
                      color: _selectedPhase == 'Focus'
                          ? AppTheme.brandPurple
                          : AppTheme.success,
                      strokeCap: StrokeCap.round,
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _selectedPhase.toUpperCase(),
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
                        _selectedPhase == 'Focus'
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
          const Row(
            children: [
              Expanded(
                child: _PomodoroInfoCard(label: 'Focus', value: '25 min'),
              ),
              SizedBox(width: 10),
              Expanded(
                child: _PomodoroInfoCard(label: 'Short break', value: '5 min'),
              ),
              SizedBox(width: 10),
              Expanded(
                child: _PomodoroInfoCard(label: 'Long break', value: '15 min'),
              ),
            ],
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _selectedPhase == 'Focus'
                ? widget.onUseFocusTimer
                : null,
            child: Text(
              _selectedPhase == 'Focus'
                  ? 'Open focus workspace'
                  : 'Break timers arrive in Point 3',
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'This is the Pomodoro setup UI. Automatic work/break cycles and skip controls will be activated with the timer engine in Point 3.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppTheme.textMuted,
              fontSize: 10,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 22),
          FutureBuilder<FocusStats>(
            future: FocusStatsStore.load(),
            builder: (context, snapshot) {
              final stats = snapshot.data ?? const FocusStats.empty();
              return _PomodoroInfoCard(
                label: 'Completed focus sessions',
                value: snapshot.connectionState == ConnectionState.done
                    ? stats.completedSessions.toString()
                    : '—',
              );
            },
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
            Text(value, style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
            )),
            const SizedBox(height: 4),
            Text(label, style: const TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 9,
            )),
          ],
        ),
      );
}
