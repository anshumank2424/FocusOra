import 'package:flutter/material.dart';

import '../../../core/branding/focusora_brand.dart';
import '../../../core/theme/app_theme.dart';
import '../../focus/data/local/focus_stats_store.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.onOpenPomodoro,
    required this.onOpenDeepFocus,
    required this.onOpenStopwatch,
    required this.onOpenCustomTimer,
    required this.onOpenAnalytics,
    required this.onOpenHistory,
  });

  final VoidCallback onOpenPomodoro;
  final VoidCallback onOpenDeepFocus;
  final VoidCallback onOpenStopwatch;
  final VoidCallback onOpenCustomTimer;
  final VoidCallback onOpenAnalytics;
  final VoidCallback onOpenHistory;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late Future<FocusStats> _statsFuture;

  @override
  void initState() {
    super.initState();
    _statsFuture = FocusStatsStore.load();
  }

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning,';
    if (hour < 17) return 'Good afternoon,';
    return 'Good evening,';
  }

  String _formatMinutes(int minutes) {
    if (minutes < 60) return '$minutes min';
    final hours = minutes ~/ 60;
    final remainder = minutes % 60;
    return remainder == 0 ? '$hours hr' : '$hours hr $remainder min';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          color: AppTheme.brandLavender,
          onRefresh: () async {
            setState(() => _statsFuture = FocusStatsStore.load());
            await _statsFuture;
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
            children: [
              _header(),
              const SizedBox(height: 30),
              Text(
                _greeting(),
                style: const TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 15,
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
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 24),
              FutureBuilder<FocusStats>(
                future: _statsFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const _FocusSummaryCard(
                      focusTime: '—',
                      sessions: '—',
                      streak: '—',
                    );
                  }
                  final stats = snapshot.data ?? const FocusStats.empty();
                  return _FocusSummaryCard(
                    focusTime: _formatMinutes(stats.totalFocusMinutes),
                    sessions: stats.completedSessions.toString(),
                    streak: stats.currentStreak.toString(),
                  );
                },
              ),
              const SizedBox(height: 27),
              const _SectionTitle(
                title: 'Choose your focus mode',
                subtitle: 'Pick a starting point for your next session',
              ),
              const SizedBox(height: 14),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.55,
                children: [
                  _QuickStartCard(
                    icon: Icons.timer_outlined,
                    title: 'Pomodoro',
                    subtitle: '25 min focus blocks',
                    onTap: widget.onOpenPomodoro,
                  ),
                  _QuickStartCard(
                    icon: Icons.auto_awesome_rounded,
                    title: 'Deep Focus',
                    subtitle: 'Longer focus sessions',
                    onTap: widget.onOpenDeepFocus,
                  ),
                  _QuickStartCard(
                    icon: Icons.av_timer_rounded,
                    title: 'Stopwatch',
                    subtitle: 'Open-ended focus',
                    onTap: widget.onOpenStopwatch,
                  ),
                  _QuickStartCard(
                    icon: Icons.tune_rounded,
                    title: 'Custom timer',
                    subtitle: 'Set your own duration',
                    onTap: widget.onOpenCustomTimer,
                  ),
                ],
              ),
              const SizedBox(height: 27),
              _SectionTitle(
                title: 'Your progress',
                subtitle: 'A quick look at your saved focus totals',
                action: TextButton(
                  onPressed: widget.onOpenAnalytics,
                  child: const Text('View all'),
                ),
              ),
              const SizedBox(height: 12),
              FutureBuilder<FocusStats>(
                future: _statsFuture,
                builder: (context, snapshot) {
                  final stats = snapshot.data ?? const FocusStats.empty();
                  final ready = snapshot.connectionState == ConnectionState.done;
                  return Row(
                    children: [
                      Expanded(
                        child: _MiniMetricCard(
                          icon: Icons.bolt_rounded,
                          title: 'Total XP',
                          value: ready ? stats.xpPoints.toString() : '—',
                          tint: AppTheme.brandLavender,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _MiniMetricCard(
                          icon: Icons.local_fire_department_rounded,
                          title: 'Day streak',
                          value: ready ? stats.currentStreak.toString() + ' days' : '—',
                          tint: AppTheme.streakAccent,
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 23),
              _buildTaskEmptyState(),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: widget.onOpenAnalytics,
                      icon: const Icon(Icons.insights_rounded, size: 18),
                      label: const Text('Analytics'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: widget.onOpenHistory,
                      icon: const Icon(Icons.history_rounded, size: 18),
                      label: const Text('Session history'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              const Center(
                child: Text(
                  'SMALL STEPS. DEEP WORK. REAL PROGRESS.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const FocusOraBrand(markSize: 44),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerRight,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(30),
              border: Border.all(color: AppTheme.borderSubtle),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.bolt_rounded, color: AppTheme.focusAccent, size: 15),
                SizedBox(width: 6),
                Text(
                  'ONE DAY AT A TIME',
                  style: TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.9,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTaskEmptyState() {
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.borderSubtle),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionTitle(
            title: "Today's tasks",
            subtitle: 'A place for your next small step',
          ),
          SizedBox(height: 17),
          Row(
            children: [
              Icon(Icons.checklist_rounded,
                  color: AppTheme.textMuted, size: 22),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Task planning is not connected yet. Your focus timer and progress tracking are ready to use.',
                  style: TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 12,
                    height: 1.45,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FocusSummaryCard extends StatelessWidget {
  const _FocusSummaryCard({
    required this.focusTime,
    required this.sessions,
    required this.streak,
  });

  final String focusTime;
  final String sessions;
  final String streak;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: AppTheme.focusCardGradient,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.brandPurple.withOpacity(0.28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.waves_rounded, color: AppTheme.brandLavender, size: 18),
              SizedBox(width: 8),
              Text(
                'YOUR FOCUS JOURNEY',
                style: TextStyle(
                  color: AppTheme.brandLavender,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.3,
                ),
              ),
            ],
          ),
          const SizedBox(height: 17),
          Text(
            focusTime,
            style: const TextStyle(
              fontSize: 32,
              height: 1,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.8,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Total saved focus time',
            style: TextStyle(color: AppTheme.textSecondary, fontSize: 12),
          ),
          const SizedBox(height: 19),
          Row(
            children: [
              _SummaryMetric(label: 'Sessions', value: sessions),
              const SizedBox(width: 22),
              _SummaryMetric(label: 'Current streak', value: '$streak days'),
            ],
          ),
        ],
      ),
    );
  }
}

class _SummaryMetric extends StatelessWidget {
  const _SummaryMetric({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
          )),
          const SizedBox(height: 3),
          Text(label, style: const TextStyle(
            color: AppTheme.textSecondary,
            fontSize: 10,
          )),
        ],
      );
}

class _QuickStartCard extends StatelessWidget {
  const _QuickStartCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Container(
            padding: const EdgeInsets.fromLTRB(13, 10, 12, 10),
            decoration: BoxDecoration(
              border: Border.all(color: AppTheme.borderSubtle),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, color: AppTheme.success, size: 21),
                const Spacer(),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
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

class _MiniMetricCard extends StatelessWidget {
  const _MiniMetricCard({
    required this.icon,
    required this.title,
    required this.value,
    required this.tint,
  });

  final IconData icon;
  final String title;
  final String value;
  final Color tint;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppTheme.borderSubtle),
        ),
        child: Row(
          children: [
            Icon(icon, color: tint, size: 21),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(value, style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  )),
                  Text(title, style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 10,
                  )),
                ],
              ),
            ),
          ],
        ),
      );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({
    required this.title,
    required this.subtitle,
    this.action,
  });

  final String title;
  final String subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                )),
                const SizedBox(height: 3),
                Text(subtitle, style: const TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 11,
                )),
              ],
            ),
          ),
          if (action != null) action!,
        ],
      );
}
