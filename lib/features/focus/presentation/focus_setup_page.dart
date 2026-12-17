import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/focusora_colors.dart';
import '../../../core/widgets/focusora_reference_ui.dart';
import '../../analytics/application/focus_analytics_provider.dart';
import '../../dashboard/application/daily_focus_goal_provider.dart';
import '../application/focus_session_controller.dart';
import '../application/focus_session_notification_service.dart';

class FocusSetupPage extends ConsumerStatefulWidget {
  const FocusSetupPage({super.key});

  @override
  ConsumerState<FocusSetupPage> createState() => _FocusSetupPageState();
}

class _FocusSetupPageState extends ConsumerState<FocusSetupPage> {
  FocusMode _mode = FocusMode.pomodoro;
  int _customMinutes = 45;
  bool _starting = false;

  Future<void> _chooseCustomDuration() async {
    final controller = TextEditingController(text: _customMinutes.toString());
    final minutes = await showDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: FocusOraColors.surface,
        title: const Text('Custom timer'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Duration in minutes',
            helperText: 'Choose between 1 and 180 minutes.',
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final value = int.tryParse(controller.text.trim());
              if (value == null || value < 1 || value > 180) return;
              Navigator.pop(dialogContext, value);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (!mounted || minutes == null) return;
    setState(() {
      _customMinutes = minutes;
      _mode = FocusMode.custom;
    });
    await ref.read(focusSessionProvider.notifier).setCustomDuration(minutes);
  }

  Future<void> _selectMode(FocusMode mode) async {
    if (mode == FocusMode.custom) {
      await _chooseCustomDuration();
      return;
    }
    setState(() => _mode = mode);
    await ref.read(focusSessionProvider.notifier).selectMode(mode);
  }

  Future<void> _startFocus() async {
    if (_starting) return;
    setState(() => _starting = true);
    try {
      final controller = ref.read(focusSessionProvider.notifier);
      if (_mode == FocusMode.custom) {
        await controller.setCustomDuration(_customMinutes);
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

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(focusSessionProvider);
    final goalAsync = ref.watch(dailyFocusGoalMinutesProvider);
    final analytics = ref.watch(focusAnalyticsProvider);
    final xp = analytics.maybeWhen(
      data: (summary) => summary.totalXp,
      orElse: () => 0,
    );
    final goal = goalAsync.maybeWhen(
      data: (minutes) => minutes,
      orElse: () => defaultDailyFocusGoalMinutes,
    );
    final displaySeconds = switch (_mode) {
      FocusMode.stopwatch => 0,
      FocusMode.custom => _customMinutes * 60,
      _ => _mode.defaultDurationSeconds,
    };
    final selectedSeconds = _mode == session.mode
        ? session.remainingSeconds > 0
            ? session.remainingSeconds
            : displaySeconds
        : displaySeconds;

    return Scaffold(
      backgroundColor: FocusOraColors.background,
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          const FocusOraReferenceBackdrop(
            asset: 'assets/images/art_focus.webp',
            bottomShade: false,
          ),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(18, 10, 18, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          IconButton(
                            onPressed: () => context.go('/home'),
                            icon: const Icon(Icons.arrow_back_rounded),
                            color: FocusOraColors.textPrimary,
                          ),
                          const Expanded(
                            child: Text(
                              'Start Focus',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: FocusOraColors.textPrimary,
                                fontFamily: 'Inter',
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () => context.go('/settings'),
                            icon: const Icon(Icons.tune_rounded),
                            color: FocusOraColors.textPrimary,
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: _FocusModeChoice(
                              icon: Icons.center_focus_strong_rounded,
                              label: 'Focus\nTimer',
                              selected: _mode == FocusMode.pomodoro,
                              onTap: () => _selectMode(FocusMode.pomodoro),
                            ),
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: _FocusModeChoice(
                              icon: Icons.timer_outlined,
                              label: 'Custom\nTimer',
                              selected: _mode == FocusMode.custom,
                              onTap: () => _selectMode(FocusMode.custom),
                            ),
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: _FocusModeChoice(
                              icon: Icons.hourglass_bottom_rounded,
                              label: 'Stopwatch',
                              selected: _mode == FocusMode.stopwatch,
                              onTap: () => _selectMode(FocusMode.stopwatch),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 155),
                      FocusOraDigitalTimer(
                        value: _mode == FocusMode.stopwatch
                            ? '00:00'
                            : _formatTime(selectedSeconds),
                        fontSize: 54,
                        label: 'Selected focus duration',
                      ),
                      const SizedBox(height: 9),
                      Text(
                        _mode == FocusMode.stopwatch
                            ? 'Stopwatch Session'
                            : _mode == FocusMode.custom
                                ? 'Custom Focus Session'
                                : 'Pomodoro Session',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: FocusOraColors.textPrimary,
                          fontFamily: 'Inter',
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 17),
                      Center(
                        child: TextButton.icon(
                          onPressed: () => context.go('/settings'),
                          icon: const Icon(Icons.add_rounded, size: 15),
                          label: Text('Set Focus Goal · \${_formatGoal(goal)}'),
                          style: TextButton.styleFrom(
                            foregroundColor: const Color(0xFFD6B8FF),
                            backgroundColor: const Color(0x321C0C3C),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 13,
                              vertical: 8,
                            ),
                            shape: const StadiumBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      FocusOraReferenceButton(
                        key: const ValueKey<String>('focus-setup-start'),
                        label: _starting ? 'Starting…' : 'Start',
                        onPressed: _starting ? null : _startFocus,
                      ),
                      const SizedBox(height: 26),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: _FocusSetupFeature(
                              icon: Icons.bolt_rounded,
                              label: 'XP',
                              value: xp.toString(),
                            ),
                          ),
                          Expanded(
                            child: _FocusSetupFeature(
                              icon: Icons.graphic_eq_rounded,
                              label: 'Ambient\nSound',
                              value: 'Unavailable',
                              muted: true,
                              onTap: () => ScaffoldMessenger.of(context)
                                ..hideCurrentSnackBar()
                                ..showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Ambient sound playback is not available yet.',
                                    ),
                                  ),
                                ),
                            ),
                          ),
                          Expanded(
                            child: _FocusSetupFeature(
                              icon: Icons.center_focus_strong_rounded,
                              label: 'Focus\nMode',
                              value: _mode.label,
                            ),
                          ),
                        ],
                      ),
                      if (session.persistenceError != null) ...<Widget>[
                        const SizedBox(height: 12),
                        Text(
                          session.persistenceError!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: FocusOraColors.accent,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatTime(int seconds) {
    final safe = math.max(0, seconds);
    return '\${(safe ~/ 60).toString().padLeft(2, '0')}:'
        '\${(safe % 60).toString().padLeft(2, '0')}';
  }

  String _formatGoal(int minutes) {
    final hours = minutes ~/ 60;
    final remaining = minutes % 60;
    return remaining == 0 ? '\$hours h' : '\$hours h \$remaining m';
  }
}

class _FocusModeChoice extends StatelessWidget {
  const _FocusModeChoice({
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
          height: 72,
          decoration: BoxDecoration(
            color: selected
                ? const Color(0xEE6720D5)
                : const Color(0xB9140D29),
            borderRadius: BorderRadius.circular(15),
            border: Border.all(
              color: selected
                  ? const Color(0xFFD6B3FF)
                  : const Color(0x398F72B9),
            ),
            boxShadow: selected
                ? const <BoxShadow>[
                    BoxShadow(
                      color: Color(0x665F19D1),
                      blurRadius: 15,
                    ),
                  ]
                : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(icon, color: Colors.white, size: 20),
              const SizedBox(height: 5),
              Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontFamily: 'Inter',
                  fontSize: 10,
                  height: 1.1,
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

class _FocusSetupFeature extends StatelessWidget {
  const _FocusSetupFeature({
    required this.icon,
    required this.label,
    required this.value,
    this.muted = false,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool muted;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = muted ? FocusOraColors.textSecondary : FocusOraColors.textPrimary;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 6),
        child: Column(
          children: <Widget>[
            Icon(icon, color: const Color(0xFFD3A7FF), size: 19),
            const SizedBox(height: 5),
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: color,
                fontFamily: 'Inter',
                fontSize: 10,
                height: 1.15,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              value,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: FocusOraColors.textSecondary,
                fontSize: 9,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
