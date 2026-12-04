import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

class SessionCompletedScreen extends StatelessWidget {
  const SessionCompletedScreen({
    super.key,
    required this.focusMinutes,
    required this.xpEarned,
    required this.completedSessions,
    required this.totalFocusMinutes,
    this.onViewAnalytics,
    this.onBackHome,
  });

  final int focusMinutes;
  final int xpEarned;
  final int completedSessions;
  final int totalFocusMinutes;
  final VoidCallback? onViewAnalytics;
  final VoidCallback? onBackHome;

  String _formatMinutes(int minutes) {
    if (minutes < 60) return '$minutes min';
    final hours = minutes ~/ 60;
    final remaining = minutes % 60;
    return remaining == 0 ? '$hours hr' : '$hours hr $remaining min';
  }

  void _finish(BuildContext context, VoidCallback? callback) {
    Navigator.of(context).pop();
    callback?.call();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 24, 22, 24),
          child: Column(
            children: [
              const Spacer(),
              Container(
                width: 92,
                height: 92,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppTheme.success.withOpacity(0.14),
                  boxShadow: [
                    BoxShadow(
                      color: AppTheme.success.withOpacity(0.12),
                      blurRadius: 30,
                      spreadRadius: 6,
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.check_rounded,
                  color: AppTheme.success,
                  size: 49,
                ),
              ),
              const SizedBox(height: 23),
              const Text(
                'Session complete.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 29,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.65,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'You made time for what matters. That counts.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 13,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 27),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: AppTheme.focusCardGradient,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: AppTheme.borderStrong),
                ),
                child: Column(
                  children: [
                    Text(
                      _formatMinutes(focusMinutes),
                      style: const TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const Text(
                      'FOCUS TIME',
                      style: TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.4,
                      ),
                    ),
                    const SizedBox(height: 17),
                    Row(
                      children: [
                        Expanded(
                          child: _ResultMetric(
                            label: 'XP earned',
                            value: '+$xpEarned',
                            tint: AppTheme.brandLavender,
                          ),
                        ),
                        Expanded(
                          child: _ResultMetric(
                            label: 'Sessions',
                            value: completedSessions.toString(),
                            tint: AppTheme.success,
                          ),
                        ),
                        Expanded(
                          child: _ResultMetric(
                            label: 'Total focus',
                            value: _formatMinutes(totalFocusMinutes),
                            tint: AppTheme.focusAccent,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(17),
                  border: Border.all(color: AppTheme.borderSubtle),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.info_outline_rounded, color: AppTheme.info),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Task completion and focus-score metrics are not tracked yet, so they are intentionally not shown as numbers.',
                        style: TextStyle(
                          color: AppTheme.textSecondary,
                          fontSize: 11,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              SizedBox(
                width: double.infinity,
                height: 54,
                child: FilledButton(
                  onPressed: () => _finish(context, onViewAnalytics),
                  child: const Text('View analytics'),
                ),
              ),
              const SizedBox(height: 9),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: OutlinedButton(
                  onPressed: () => _finish(context, onBackHome),
                  child: const Text('Back to home'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ResultMetric extends StatelessWidget {
  const _ResultMetric({
    required this.label,
    required this.value,
    required this.tint,
  });

  final String label;
  final String value;
  final Color tint;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Text(
            value,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: tint,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 9,
            ),
          ),
        ],
      );
}
