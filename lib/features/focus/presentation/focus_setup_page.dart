import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/focusora_colors.dart';
import '../../../core/widgets/focusora_reference_ui.dart';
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
  int _selectedMinutes = 25;
  bool _starting = false;

  Future<void> _selectMode(FocusMode mode) async {
    final minutes = switch (mode) {
      FocusMode.pomodoro => FocusMode.pomodoro.defaultDurationSeconds ~/ 60,
      FocusMode.deepFocus => FocusMode.deepFocus.defaultDurationSeconds ~/ 60,
      _ => _customMinutes,
    };
    setState(() {
      _mode = mode;
      _selectedMinutes = minutes;
    });
    final controller = ref.read(focusSessionProvider.notifier);
    if (mode == FocusMode.custom) {
      await controller.setCustomDuration(minutes);
    } else {
      await controller.selectMode(mode);
    }
  }

  Future<void> _setPreset(int minutes) async {
    setState(() {
      _mode = FocusMode.custom;
      _customMinutes = minutes;
      _selectedMinutes = minutes;
    });
    await ref.read(focusSessionProvider.notifier).setCustomDuration(minutes);
  }

  Future<void> _adjustDuration(int delta) async {
    final updated = (_selectedMinutes + delta).clamp(5, 180).toInt();
    await _setPreset(updated);
  }

  Future<void> _chooseCustomDuration() async {
    final minutes = await showDialog<int>(
      context: context,
      builder: (dialogContext) => _FocusSetupCustomDurationDialog(
        initialMinutes: _selectedMinutes,
      ),
    );
    if (!mounted || minutes == null) return;
    await _setPreset(minutes);
  }

  Future<void> _startFocus() async {
    if (_starting) return;
    setState(() => _starting = true);
    try {
      final controller = ref.read(focusSessionProvider.notifier);
      if (_mode == FocusMode.custom) {
        await controller.setCustomDuration(_selectedMinutes);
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

  String _formatTime(int minutes) =>
      '${minutes.toString().padLeft(2, '0')}:00';

  String _modeTitle(FocusMode mode) => switch (mode) {
        FocusMode.pomodoro => 'Focus',
        FocusMode.deepFocus => 'Study',
        _ => 'Productivity',
      };

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(focusSessionProvider);
    final selectedMode = session.isRunning ? session.mode : _mode;
    final selectedMinutes = _selectedMinutes;

    return Scaffold(
      backgroundColor: FocusOraColors.background,
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          const FocusOraReferenceBackdrop(
            asset: 'assets/images/art_focus.webp',
            bottomShade: false,
          ),
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: <double>[0, .40, .75, 1],
                  colors: <Color>[
                    Color(0x18080518),
                    Color(0x38080518),
                    Color(0xB9080711),
                    Color(0xFF080711),
                  ],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(18, 9, 18, 22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          IconButton(
                            key: const ValueKey<String>('focus-setup-back'),
                            tooltip: 'Back to Home',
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
                            tooltip: 'Settings',
                            onPressed: () => context.go('/settings'),
                            icon: const Icon(Icons.more_vert_rounded),
                            color: FocusOraColors.textPrimary,
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: _FocusModeChoice(
                              icon: Icons.timer_outlined,
                              label: 'Focus',
                              selected: selectedMode == FocusMode.pomodoro,
                              onTap: () => _selectMode(FocusMode.pomodoro),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _FocusModeChoice(
                              icon: Icons.menu_book_rounded,
                              label: 'Study',
                              selected: selectedMode == FocusMode.deepFocus,
                              onTap: () => _selectMode(FocusMode.deepFocus),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _FocusModeChoice(
                              icon: Icons.auto_awesome_rounded,
                              label: 'Productivity',
                              selected: selectedMode == FocusMode.custom,
                              onTap: () => _selectMode(FocusMode.custom),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 38),
                      FocusOraReferencePanel(
                        radius: 28,
                        padding: const EdgeInsets.fromLTRB(8, 18, 8, 17),
                        fill: const Color(0x50130A2C),
                        borderColor: const Color(0x16C5A2FF),
                        child: Column(
                          children: <Widget>[
                            const Icon(
                              Icons.auto_awesome_rounded,
                              color: Color(0xFFD7B8FF),
                              size: 21,
                            ),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: <Widget>[
                                _DurationAdjustButton(
                                  key: const ValueKey<String>(
                                    'focus-setup-decrease',
                                  ),
                                  icon: Icons.remove_rounded,
                                  tooltip: 'Decrease by 5 minutes',
                                  onTap: () => _adjustDuration(-5),
                                ),
                                const SizedBox(width: 9),
                                Expanded(
                                  child: FocusOraDigitalTimer(
                                    value: _formatTime(selectedMinutes),
                                    fontSize: 51,
                                    label: 'Selected focus duration',
                                  ),
                                ),
                                const SizedBox(width: 9),
                                _DurationAdjustButton(
                                  key: const ValueKey<String>(
                                    'focus-setup-increase',
                                  ),
                                  icon: Icons.add_rounded,
                                  tooltip: 'Increase by 5 minutes',
                                  onTap: () => _adjustDuration(5),
                                ),
                              ],
                            ),
                            const SizedBox(height: 5),
                            Text(
                              '${_modeTitle(selectedMode)} Session',
                              key: const ValueKey<String>(
                                'focus-setup-session-label',
                              ),
                              style: const TextStyle(
                                color: FocusOraColors.textSecondary,
                                fontFamily: 'Inter',
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 17),
                      FocusOraReferencePanel(
                        radius: 17,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 15,
                          vertical: 13,
                        ),
                        fill: const Color(0xC8110B26),
                        child: Row(
                          children: <Widget>[
                            const Icon(
                              Icons.tune_rounded,
                              color: Color(0xFFD6B3FF),
                              size: 18,
                            ),
                            const SizedBox(width: 10),
                            const Expanded(
                              child: Text(
                                'Custom Timer',
                                style: TextStyle(
                                  color: FocusOraColors.textPrimary,
                                  fontFamily: 'Inter',
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            TextButton(
                              key: const ValueKey<String>(
                                'focus-setup-custom-timer',
                              ),
                              onPressed: _chooseCustomDuration,
                              style: TextButton.styleFrom(
                                foregroundColor: const Color(0xFFD6B3FF),
                              ),
                              child: const Text('Set'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 19),
                      FocusOraReferenceButton(
                        key: const ValueKey<String>('focus-setup-start'),
                        label: _starting ? 'Starting…' : 'Start',
                        onPressed: _starting ? null : _startFocus,
                        height: 51,
                      ),
                      const SizedBox(height: 21),
                      const Text(
                        'QUICK PRESETS',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: FocusOraColors.textSecondary,
                          fontFamily: 'Inter',
                          fontSize: 9,
                          letterSpacing: 1.2,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 9),
                      Row(
                        children: <Widget>[
                          for (final minutes in <int>[15, 30, 45]) ...<Widget>[
                            if (minutes != 15) const SizedBox(width: 9),
                            Expanded(
                              child: _DurationPreset(
                                minutes: minutes,
                                selected: selectedMode == FocusMode.custom &&
                                    selectedMinutes == minutes,
                                onTap: () => _setPreset(minutes),
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (session.persistenceError != null) ...<Widget>[
                        const SizedBox(height: 14),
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
          height: 67,
          decoration: BoxDecoration(
            color: selected
                ? const Color(0xE96B21D7)
                : const Color(0xB9140D29),
            borderRadius: BorderRadius.circular(15),
            border: Border.all(
              color: selected
                  ? const Color(0xFFD6B3FF)
                  : const Color(0x398F72B9),
            ),
            boxShadow: selected
                ? const <BoxShadow>[
                    BoxShadow(color: Color(0x665F19D1), blurRadius: 14),
                  ]
                : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(icon, color: Colors.white, size: 18),
              const SizedBox(height: 5),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontFamily: 'Inter',
                  fontSize: 10,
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

class _DurationAdjustButton extends StatelessWidget {
  const _DurationAdjustButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return IconButton.filledTonal(
      onPressed: onTap,
      tooltip: tooltip,
      style: IconButton.styleFrom(
        backgroundColor: const Color(0xB92A164A),
        foregroundColor: Colors.white,
        minimumSize: const Size(38, 38),
        maximumSize: const Size(38, 38),
      ),
      icon: Icon(icon, size: 19),
    );
  }
}

class _DurationPreset extends StatelessWidget {
  const _DurationPreset({
    required this.minutes,
    required this.selected,
    required this.onTap,
  });

  final int minutes;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return FocusOraReferencePanel(
      radius: 14,
      padding: EdgeInsets.zero,
      fill: selected ? const Color(0xD25D1AB9) : const Color(0xB9140D29),
      borderColor: selected
          ? const Color(0xFFD6B3FF)
          : const Color(0x398F72B9),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          height: 48,
          child: Center(
            child: Text(
              '$minutes min',
              style: const TextStyle(
                color: Colors.white,
                fontFamily: 'Inter',
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}


class _FocusSetupCustomDurationDialog extends StatefulWidget {
  const _FocusSetupCustomDurationDialog({required this.initialMinutes});

  final int initialMinutes;

  @override
  State<_FocusSetupCustomDurationDialog> createState() =>
      _FocusSetupCustomDurationDialogState();
}

class _FocusSetupCustomDurationDialogState
    extends State<_FocusSetupCustomDurationDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: widget.initialMinutes.toString(),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: FocusOraColors.surface,
      title: const Text('Custom focus timer'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: TextInputType.number,
        decoration: const InputDecoration(
          labelText: 'Duration in minutes',
          helperText: 'Choose between 5 and 180 minutes.',
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final value = int.tryParse(_controller.text.trim());
            if (value == null || value < 5 || value > 180) return;
            Navigator.pop(context, value);
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}
