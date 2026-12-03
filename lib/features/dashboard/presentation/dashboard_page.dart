import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/app_features.dart';
import '../../../core/theme/focusora_colors.dart';
import '../../../core/widgets/focus_horizon_art.dart';
import '../../focus/application/focus_session_controller.dart';
import '../../focus/domain/focus_session_repository.dart';

class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});

  String get _greeting {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  String _formatSessionTime(FocusSessionState session) {
    final seconds = session.mode.isCountdown
        ? session.remainingSeconds
        : session.elapsedSeconds;
    final minutes = seconds ~/ 60;
    final remainder = seconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${remainder.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(focusSessionProvider);
    final storageWarning = ref.watch(storageWarningProvider);

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 18, 22, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    _buildHeader(),
                    const SizedBox(height: 32),
                    Text(
                      '$_greeting,',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            color: FocusOraColors.textSecondary,
                            fontWeight: FontWeight.w500,
                          ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'Ready to focus?',
                      style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.8,
                          ),
                    ),
                    const SizedBox(height: 9),
                    Text(
                      'Make a little progress. Let it add up.',
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                            color: FocusOraColors.textSecondary,
                          ),
                    ),
                    if (storageWarning != null) ...<Widget>[
                      const SizedBox(height: 14),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(13),
                        decoration: BoxDecoration(
                          color: FocusOraColors.accent.withAlpha(18),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: FocusOraColors.accent.withAlpha(55),
                          ),
                        ),
                        child: Text(
                          storageWarning,
                          style: const TextStyle(
                            color: FocusOraColors.accent,
                            fontSize: 12,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 26),
                    _buildFocusCard(context, session),
                    const SizedBox(height: 26),
                    Text(
                      'Choose your focus mode',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const SizedBox(height: 12),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final cardWidth = (constraints.maxWidth - 12) / 2;
                        return Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: <Widget>[
                            _QuickModeCard(
                              width: cardWidth,
                              icon: Icons.timer_outlined,
                              title: 'Pomodoro',
                              subtitle: '25-minute session',
                              onTap: () => context.push('/focus?mode=pomodoro'),
                            ),
                            _QuickModeCard(
                              width: cardWidth,
                              icon: Icons.auto_awesome_outlined,
                              title: 'Deep Focus',
                              subtitle: '50-minute session',
                              onTap: () => context.push('/focus?mode=deepFocus'),
                            ),
                            _QuickModeCard(
                              width: cardWidth,
                              icon: Icons.av_timer_rounded,
                              title: 'Stopwatch',
                              subtitle: 'Count-up timer',
                              onTap: () => context.push('/focus?mode=stopwatch'),
                            ),
                            _QuickModeCard(
                              width: cardWidth,
                              icon: Icons.tune_rounded,
                              title: 'Custom timer',
                              subtitle: 'Choose 1–180 minutes',
                              onTap: () => context.push('/focus?mode=custom'),
                            ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () => context.push('/analytics'),
                        icon: const Icon(Icons.insights_rounded),
                        label: const Text('View progress & analytics'),
                      ),
                    ),
                    const SizedBox(height: 9),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () => context.push('/history'),
                        icon: const Icon(Icons.history_rounded),
                        label: const Text('View session history'),
                      ),
                    ),
                    if (appBlockingEnabled) ...<Widget>[
                      const SizedBox(height: 9),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () => context.push('/blockers'),
                          icon: const Icon(Icons.shield_moon_outlined),
                          label: const Text('Set up app blocklist'),
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
                    const _TipCard(),
                    const SizedBox(height: 22),
                    Center(
                      child: Text(
                        'SMALL STEPS. DEEP WORK. REAL PROGRESS.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: FocusOraColors.textSecondary,
                              letterSpacing: 1.1,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 350;
        return Row(
          children: <Widget>[
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(15),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: <Color>[Color(0xFF8588FF), FocusOraColors.primary],
                ),
              ),
              child: const Icon(
                Icons.wb_twilight_rounded,
                color: Colors.white,
                size: 27,
              ),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'FocusOra',
                    style: TextStyle(
                      color: FocusOraColors.textPrimary,
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'YOUR FOCUS SPACE',
                    style: TextStyle(
                      color: FocusOraColors.textSecondary,
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.25,
                    ),
                  ),
                ],
              ),
            ),
            if (!compact)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: FocusOraColors.surface,
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(color: Colors.white.withAlpha(22)),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(Icons.bolt_rounded,
                        color: FocusOraColors.accent, size: 16),
                    SizedBox(width: 5),
                    Text(
                      'ONE DAY AT A TIME',
                      style: TextStyle(
                        color: FocusOraColors.textSecondary,
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.7,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildFocusCard(BuildContext context, FocusSessionState session) {
    final time = _formatSessionTime(session);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(21, 21, 21, 20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(27),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            Color(0xFF292C58),
            Color(0xFF191D31),
            Color(0xFF181C23),
          ],
        ),
        border: Border.all(color: const Color(0xFF8588FF).withAlpha(58)),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: FocusOraColors.primary.withAlpha(35),
            blurRadius: 28,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(Icons.waves_rounded,
                  color: Color(0xFFB9B8FF), size: 18),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'FOCUS HORIZON',
                  style: TextStyle(
                    color: Color(0xFFE0E0FF),
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.45,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withAlpha(18),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  session.mode.label.toUpperCase(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            time,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 48,
              height: 1,
              fontWeight: FontWeight.w800,
              letterSpacing: -1.8,
              fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 7),
          Text(
            session.isRunning
                ? 'Your focus session is in progress.'
                : session.isComplete
                    ? 'Session complete. Take a short reset.'
                    : 'One focused block. One step forward.',
            style: TextStyle(color: Colors.white.withAlpha(190), fontSize: 13),
          ),
          FocusHorizonArt(
            height: 105,
            progress: session.durationSeconds == 0
                ? 0.45
                : session.elapsedSeconds / session.durationSeconds,
          ),
          const SizedBox(height: 5),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () => context.push('/focus'),
              icon: const Icon(Icons.open_in_full_rounded, size: 18),
              label: Text(session.isRunning ? 'Return to session' : 'Open focus session'),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickModeCard extends StatelessWidget {
  const _QuickModeCard({
    required this.width,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final double width;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Material(
        color: FocusOraColors.surface,
        borderRadius: BorderRadius.circular(19),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(19),
          child: Container(
            constraints: const BoxConstraints(minHeight: 100),
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(19),
              border: Border.all(color: Colors.white.withAlpha(20)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Icon(icon, color: FocusOraColors.secondary, size: 22),
                const SizedBox(height: 11),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: FocusOraColors.textSecondary,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TipCard extends StatelessWidget {
  const _TipCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: FocusOraColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withAlpha(20)),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(Icons.spa_outlined, color: FocusOraColors.secondary, size: 23),
          SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Start smaller than you think.',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                ),
                SizedBox(height: 5),
                Text(
                  'Choose one task, silence the distractions, and give it your full attention for one focused block.',
                  style: TextStyle(
                    color: FocusOraColors.textSecondary,
                    fontSize: 12,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
