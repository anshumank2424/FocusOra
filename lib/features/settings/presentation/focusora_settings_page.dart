import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/focusora_colors.dart';
import '../../../core/widgets/focusora_bottom_navigation.dart';
import '../../dashboard/application/daily_focus_goal_provider.dart';
import '../../focus/application/focus_session_durations.dart';
import '../../focus/application/focus_session_notification_service.dart';
import '../../focus/domain/focus_session_models.dart';

class FocusOraSettingsPage extends ConsumerStatefulWidget {
  const FocusOraSettingsPage({super.key});

  @override
  ConsumerState<FocusOraSettingsPage> createState() =>
      _FocusOraSettingsPageState();
}

class _FocusOraSettingsPageState extends ConsumerState<FocusOraSettingsPage> {
  int _pomodoroMinutes = 25;
  int _shortBreakMinutes = 5;
  int _longBreakMinutes = 15;
  bool _durationsLoaded = false;

  @override
  void initState() {
    super.initState();
    _loadDurations();
  }

  Future<void> _loadDurations() async {
    try {
      final durations = await ref.read(focusSessionDurationsProvider.future);
      if (!mounted) return;
      setState(() {
        _pomodoroMinutes = durations.pomodoroMinutes;
        _shortBreakMinutes = durations.shortBreakMinutes;
        _longBreakMinutes = durations.longBreakMinutes;
        _durationsLoaded = true;
      });
    } catch (error, stackTrace) {
      debugPrint('FocusOra could not load session durations: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (mounted) setState(() => _durationsLoaded = true);
    }
  }

  Future<void> _saveDuration(FocusMode mode, int minutes) async {
    try {
      await saveFocusSessionDuration(ref, mode: mode, minutes: minutes);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${_durationName(mode)} set to $minutes min.')),
      );
    } catch (error, stackTrace) {
      debugPrint('FocusOra could not save the session duration: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!mounted) return;
      _showMessage('Could not save this session duration.');
    }
  }

  String _durationName(FocusMode mode) => switch (mode) {
        FocusMode.pomodoro => 'Pomodoro',
        FocusMode.shortBreak => 'Short Break',
        FocusMode.longBreak => 'Long Break',
        _ => mode.label,
      };

  Future<void> _editDailyGoal(int currentMinutes) async {
    final selectedMinutes = await showDialog<int>(
      context: context,
      builder: (dialogContext) {
        var selected = currentMinutes.clamp(60, 720).toInt();
        return StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            backgroundColor: FocusOraColors.surface,
            title: const Text('Daily focus goal'),
            content: SizedBox(
              width: 360,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    _formatGoal(selected),
                    key: const ValueKey<String>('settings-daily-goal-preview'),
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          color: FocusOraColors.secondary,
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Choose a realistic daily target. You can change it later.',
                    style: TextStyle(
                      color: FocusOraColors.textSecondary,
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Slider(
                    key: const ValueKey<String>('settings-daily-goal-slider'),
                    min: 60,
                    max: 720,
                    divisions: 22,
                    value: selected.toDouble(),
                    label: _formatGoal(selected),
                    onChanged: (value) {
                      setDialogState(() => selected = value.round());
                    },
                  ),
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Text(
                        '1 hour',
                        style: TextStyle(
                          color: FocusOraColors.textSecondary,
                          fontSize: 11,
                        ),
                      ),
                      Text(
                        '12 hours',
                        style: TextStyle(
                          color: FocusOraColors.textSecondary,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('Cancel'),
              ),
              FilledButton(
                key: const ValueKey<String>('settings-daily-goal-save'),
                onPressed: () => Navigator.of(dialogContext).pop(selected),
                child: const Text('Save goal'),
              ),
            ],
          ),
        );
      },
    );

    if (selectedMinutes == null || !mounted) return;
    try {
      await saveDailyFocusGoalMinutes(context, ref, selectedMinutes);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Daily goal updated to ${_formatGoal(selectedMinutes)}.',
          ),
        ),
      );
    } catch (error, stackTrace) {
      debugPrint('FocusOra could not save the daily goal: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!mounted) return;
      _showMessage('Could not save the daily focus goal.');
    }
  }

  Future<void> _selectNotificationStyle(
    FocusSessionNotificationStyle style,
  ) async {
    try {
      await ref
          .read(focusSessionNotificationStyleProvider.notifier)
          .select(style);
    } catch (error, stackTrace) {
      debugPrint('FocusOra could not save the notification style: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!mounted) return;
      _showMessage('Could not save the notification style.');
    }
  }

  Future<void> _selectEndAlertStyle(FocusSessionEndAlertStyle style) async {
    try {
      await ref
          .read(focusSessionEndAlertStyleProvider.notifier)
          .select(style);
    } catch (error, stackTrace) {
      debugPrint('FocusOra could not save the session alert style: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!mounted) return;
      _showMessage('Could not save the session alert style.');
    }
  }

  Future<void> _setAlertChannels({
    required bool sound,
    required bool vibration,
  }) async {
    final style = sound
        ? vibration
            ? FocusSessionEndAlertStyle.soundAndVibration
            : FocusSessionEndAlertStyle.soundOnly
        : vibration
            ? FocusSessionEndAlertStyle.vibrationOnly
            : FocusSessionEndAlertStyle.silent;
    await _selectEndAlertStyle(style);
  }

  Future<void> _openNotificationSettings() async {
    try {
      await ref
          .read(focusSessionNotificationServiceProvider)
          .openNotificationSettings();
    } catch (error, stackTrace) {
      debugPrint('FocusOra could not open notification settings: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!mounted) return;
      _showMessage('Could not open Android notification settings.');
    }
  }

  Future<void> _openEndAlertChannelSettings(
    FocusSessionEndAlertStyle style,
  ) async {
    try {
      await ref
          .read(focusSessionNotificationServiceProvider)
          .openEndAlertChannelSettings(style: style);
    } catch (error, stackTrace) {
      debugPrint('FocusOra could not open session alert settings: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!mounted) return;
      _showMessage('Could not open Android alert settings.');
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 2, bottom: 9),
      child: Text(
        title,
        style: const TextStyle(
          color: FocusOraColors.textSecondary,
          fontFamily: 'Inter',
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.15,
        ),
      ),
    );
  }

  Widget _panel({
    required Widget child,
    EdgeInsets padding = const EdgeInsets.all(13),
  }) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: const Color(0xD9141027),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: Colors.white.withAlpha(18)),
      ),
      child: child,
    );
  }

  Widget _durationSlider({
    required String keyName,
    required String title,
    required int value,
    required double minimum,
    required double maximum,
    required int divisions,
    required ValueChanged<double> onChanged,
    required ValueChanged<double> onChangeEnd,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  color: FocusOraColors.textPrimary,
                  fontFamily: 'Inter',
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Text(
              '$value min',
              key: ValueKey<String>('$keyName-value'),
              style: const TextStyle(
                color: FocusOraColors.textPrimary,
                fontFamily: 'Inter',
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        Slider(
          key: ValueKey<String>(keyName),
          min: minimum,
          max: maximum,
          divisions: divisions,
          value: value.toDouble().clamp(minimum, maximum).toDouble(),
          onChanged: _durationsLoaded ? onChanged : null,
          onChangeEnd: _durationsLoaded ? onChangeEnd : null,
        ),
      ],
    );
  }

  Widget _soundChoice({
    required String keyName,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return ChoiceChip(
      key: ValueKey<String>(keyName),
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      showCheckmark: false,
      selectedColor: const Color(0xFF6D27C9),
      backgroundColor: const Color(0xD91B172D),
      side: BorderSide(
        color: selected
            ? const Color(0xFFC59BFF)
            : Colors.white.withAlpha(22),
      ),
      labelStyle: TextStyle(
        color: selected ? Colors.white : FocusOraColors.textSecondary,
        fontFamily: 'Inter',
        fontSize: 10,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
      ),
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
  }

  Widget _toggleRow({
    required String keyName,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: const TextStyle(
                    color: FocusOraColors.textPrimary,
                    fontFamily: 'Inter',
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: FocusOraColors.textSecondary,
                    fontFamily: 'Inter',
                    fontSize: 9,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            key: ValueKey<String>(keyName),
            value: value,
            onChanged: onChanged,
            activeThumbColor: const Color(0xFFC78AFF),
            activeTrackColor: const Color(0xFF6D27C9),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dailyGoal = ref.watch(dailyFocusGoalMinutesProvider).maybeWhen(
          data: (minutes) => minutes,
          orElse: () => defaultDailyFocusGoalMinutes,
        );
    final notificationStyle = ref.watch(focusSessionNotificationStyleProvider);
    final endAlertStyle = ref.watch(focusSessionEndAlertStyleProvider);

    return Scaffold(
      backgroundColor: FocusOraColors.background,
      appBar: AppBar(
        centerTitle: true,
        title: const Text(
          'Settings',
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: ListView(
              key: const ValueKey<String>('focusora-settings-page'),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: <Widget>[
                InkWell(
                  key: const ValueKey<String>('settings-premium-card'),
                  onTap: () => _showMessage(
                    'Premium purchases are not enabled in this build yet.',
                  ),
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: <Color>[
                          Color(0xFF49321B),
                          Color(0xFF241B20),
                          Color(0xFF171322),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xA5D7AB55)),
                    ),
                    child: Row(
                      children: <Widget>[
                        const Icon(
                          Icons.star_rounded,
                          color: Color(0xFFFFD36D),
                          size: 24,
                        ),
                        const SizedBox(width: 11),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'Go Premium',
                                style: TextStyle(
                                  color: Color(0xFFFFD98C),
                                  fontFamily: 'Inter',
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              SizedBox(height: 3),
                              Text(
                                'Unlock premium themes and more ways to stay focused.',
                                style: TextStyle(
                                  color: Color(0xFFE0D3BD),
                                  fontFamily: 'Inter',
                                  fontSize: 9,
                                  height: 1.3,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right_rounded,
                          color: Color(0xFFFFD98C),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                _sectionTitle('SESSION LENGTH'),
                _panel(
                  child: Column(
                    children: <Widget>[
                      _durationSlider(
                        keyName: 'settings-pomodoro-duration-slider',
                        title: 'Pomodoro',
                        value: _pomodoroMinutes,
                        minimum: 5,
                        maximum: 60,
                        divisions: 11,
                        onChanged: (value) =>
                            setState(() => _pomodoroMinutes = value.round()),
                        onChangeEnd: (value) =>
                            _saveDuration(FocusMode.pomodoro, value.round()),
                      ),
                      const SizedBox(height: 5),
                      _durationSlider(
                        keyName: 'settings-short-break-duration-slider',
                        title: 'Short Break',
                        value: _shortBreakMinutes,
                        minimum: 1,
                        maximum: 15,
                        divisions: 14,
                        onChanged: (value) =>
                            setState(() => _shortBreakMinutes = value.round()),
                        onChangeEnd: (value) =>
                            _saveDuration(FocusMode.shortBreak, value.round()),
                      ),
                      const SizedBox(height: 5),
                      _durationSlider(
                        keyName: 'settings-long-break-duration-slider',
                        title: 'Long Break',
                        value: _longBreakMinutes,
                        minimum: 5,
                        maximum: 30,
                        divisions: 5,
                        onChanged: (value) =>
                            setState(() => _longBreakMinutes = value.round()),
                        onChangeEnd: (value) =>
                            _saveDuration(FocusMode.longBreak, value.round()),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 19),
                _sectionTitle('NOTIFICATION SOUND'),
                _panel(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 7,
                    children: <Widget>[
                      _soundChoice(
                        keyName: 'settings-sound-chime',
                        label: 'Chime',
                        selected: endAlertStyle.hasSound,
                        onTap: () => _setAlertChannels(
                          sound: true,
                          vibration: endAlertStyle.hasVibration,
                        ),
                      ),
                      _soundChoice(
                        keyName: 'settings-sound-rain',
                        label: 'Rain',
                        selected: false,
                        onTap: () => _showMessage(
                          'Rain playback is not available in this build yet.',
                        ),
                      ),
                      _soundChoice(
                        keyName: 'settings-sound-lofi',
                        label: 'Lo-Fi Beats',
                        selected: false,
                        onTap: () => _showMessage(
                          'Lo-Fi Beats playback is not available in this build yet.',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 19),
                _sectionTitle('NOTIFICATION TOGGLES'),
                _panel(
                  child: Column(
                    children: <Widget>[
                      _toggleRow(
                        keyName: 'settings-toggle-big-timer',
                        title: 'Big timer notification',
                        subtitle: 'Use the expanded timer notification.',
                        value: notificationStyle ==
                            FocusSessionNotificationStyle.bigTimer,
                        onChanged: (enabled) => _selectNotificationStyle(
                          enabled
                              ? FocusSessionNotificationStyle.bigTimer
                              : FocusSessionNotificationStyle.simple,
                        ),
                      ),
                      const Divider(height: 15),
                      _toggleRow(
                        keyName: 'settings-toggle-sound',
                        title: 'Sound',
                        subtitle: 'Play a sound when a session ends.',
                        value: endAlertStyle.hasSound,
                        onChanged: (enabled) => _setAlertChannels(
                          sound: enabled,
                          vibration: endAlertStyle.hasVibration,
                        ),
                      ),
                      const Divider(height: 15),
                      _toggleRow(
                        keyName: 'settings-toggle-vibration',
                        title: 'Vibration',
                        subtitle: 'Vibrate when a session ends.',
                        value: endAlertStyle.hasVibration,
                        onChanged: (enabled) => _setAlertChannels(
                          sound: endAlertStyle.hasSound,
                          vibration: enabled,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          key: const ValueKey<String>(
                            'settings-android-alert-channel',
                          ),
                          onPressed: () =>
                              _openEndAlertChannelSettings(endAlertStyle),
                          icon: const Icon(Icons.tune_rounded, size: 16),
                          label: const Text('Android alert settings'),
                          style: TextButton.styleFrom(
                            foregroundColor: FocusOraColors.secondary,
                            textStyle: const TextStyle(fontSize: 10),
                          ),
                        ),
                      ),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          key: const ValueKey<String>(
                            'settings-open-notification-permissions',
                          ),
                          onPressed: _openNotificationSettings,
                          icon: const Icon(
                            Icons.notifications_active_outlined,
                            size: 16,
                          ),
                          label: const Text('App notification permissions'),
                          style: TextButton.styleFrom(
                            foregroundColor: FocusOraColors.secondary,
                            textStyle: const TextStyle(fontSize: 10),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 19),
                _sectionTitle('SCREEN PREVIEW'),
                _panel(
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      key: const ValueKey<String>(
                        'settings-preview-new-focus-screen',
                      ),
                      onPressed: () => context.push('/focus-preview'),
                      icon: const Icon(Icons.landscape_outlined, size: 19),
                      label: const Text('Preview new screen'),
                    ),
                  ),
                ),
                const SizedBox(height: 19),
                _sectionTitle('THEMES'),
                _panel(
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: _soundChoice(
                          keyName: 'settings-theme-dark',
                          label: 'Dark',
                          selected: true,
                          onTap: () {},
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _soundChoice(
                          keyName: 'settings-theme-light',
                          label: 'Light · Soon',
                          selected: false,
                          onTap: () => _showMessage(
                            'Light theme is not available in this build yet.',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 19),
                _sectionTitle('STUDY TARGET'),
                _panel(
                  child: Row(
                    children: <Widget>[
                      const Icon(
                        Icons.track_changes_rounded,
                        color: FocusOraColors.secondary,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            const Text(
                              'Daily focus goal',
                              style: TextStyle(
                                color: FocusOraColors.textPrimary,
                                fontFamily: 'Inter',
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'Current target · ${_formatGoal(dailyGoal)}',
                              style: const TextStyle(
                                color: FocusOraColors.textSecondary,
                                fontFamily: 'Inter',
                                fontSize: 9,
                              ),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        key: const ValueKey<String>('settings-edit-daily-goal'),
                        onPressed: () => _editDailyGoal(dailyGoal),
                        child: const Text('Edit'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: const FocusOraBottomNavigation(currentIndex: 4),
    );
  }
}

String _formatGoal(int minutes) {
  final hours = minutes ~/ 60;
  final remainder = minutes % 60;
  if (remainder == 0) return '${hours}h / day';
  if (hours == 0) return '${remainder}m / day';
  return '${hours}h ${remainder}m / day';
}
