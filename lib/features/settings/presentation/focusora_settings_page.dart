import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/focusora_colors.dart';
import '../../../core/widgets/focusora_brand_lockup.dart';
import '../../../core/widgets/focusora_bottom_navigation.dart';
import '../../dashboard/application/daily_focus_goal_provider.dart';
import '../../focus/application/focus_session_notification_service.dart';

class FocusOraSettingsPage extends ConsumerWidget {
  const FocusOraSettingsPage({super.key});

  Future<void> _editDailyGoal(BuildContext context, WidgetRef ref,
      int currentMinutes) async {
    final selectedMinutes = await showDialog<int>(
      context: context,
      builder: (dialogContext) {
        var selected = currentMinutes.clamp(60, 720).toInt();
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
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
                        Text('1 hour', style: TextStyle(color: FocusOraColors.textSecondary, fontSize: 11)),
                        Text('12 hours', style: TextStyle(color: FocusOraColors.textSecondary, fontSize: 11)),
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
            );
          },
        );
      },
    );

    if (selectedMinutes == null || !context.mounted) return;
    try {
      await saveDailyFocusGoalMinutes(context, ref, selectedMinutes);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Daily goal updated to ${_formatGoal(selectedMinutes)}.')),
      );
    } catch (error, stackTrace) {
      debugPrint('FocusOra could not save the daily goal: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save the daily focus goal.')),
      );
    }
  }

  Future<void> _selectNotificationStyle(
    BuildContext context,
    WidgetRef ref,
    FocusSessionNotificationStyle style,
  ) async {
    try {
      await ref.read(focusSessionNotificationStyleProvider.notifier).select(style);
    } catch (error, stackTrace) {
      debugPrint('FocusOra could not save the notification style: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save the notification style.')),
      );
    }
  }

  Future<void> _selectEndAlertStyle(
    BuildContext context,
    WidgetRef ref,
    FocusSessionEndAlertStyle style,
  ) async {
    try {
      await ref.read(focusSessionEndAlertStyleProvider.notifier).select(style);
    } catch (error, stackTrace) {
      debugPrint('FocusOra could not save the session alert style: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save the session alert style.')),
      );
    }
  }

  Future<void> _openNotificationSettings(
    BuildContext context,
    WidgetRef ref,
  ) async {
    try {
      await ref
          .read(focusSessionNotificationServiceProvider)
          .openNotificationSettings();
    } catch (error, stackTrace) {
      debugPrint('FocusOra could not open notification settings: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open notification settings.')),
      );
    }
  }

  Future<void> _openEndAlertChannelSettings(
    BuildContext context,
    WidgetRef ref,
    FocusSessionEndAlertStyle style,
  ) async {
    try {
      await ref
          .read(focusSessionNotificationServiceProvider)
          .openEndAlertChannelSettings(style: style);
    } catch (error, stackTrace) {
      debugPrint('FocusOra could not open session alert settings: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open Android alert settings.')),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dailyGoal = ref.watch(dailyFocusGoalMinutesProvider);
    final goalMinutes = dailyGoal.maybeWhen(
      data: (minutes) => minutes,
      orElse: () => defaultDailyFocusGoalMinutes,
    );
    final notificationStyle = ref.watch(focusSessionNotificationStyleProvider);
    final endAlertStyle = ref.watch(focusSessionEndAlertStyleProvider);

    return Scaffold(
      backgroundColor: FocusOraColors.background,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 28),
              children: <Widget>[
                Text(
                  'Settings',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        color: FocusOraColors.textPrimary,
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const SizedBox(height: 5),
                const Text(
                  'Make FocusOra work the way you study.',
                  style: TextStyle(
                    color: FocusOraColors.textSecondary,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 24),
                const _SettingsSectionTitle(title: 'STUDY TARGET'),
                const SizedBox(height: 10),
                _SettingsPanel(
                  child: _SettingsActionTile(
                    icon: Icons.track_changes_rounded,
                    title: 'Daily focus goal',
                    subtitle: 'Current target · ${_formatGoal(goalMinutes)}',
                    actionLabel: 'Edit',
                    onTap: () => _editDailyGoal(context, ref, goalMinutes),
                    key: const ValueKey<String>('settings-edit-daily-goal'),
                  ),
                ),
                const SizedBox(height: 22),
                const _SettingsSectionTitle(title: 'NOTIFICATIONS'),
                const SizedBox(height: 10),
                _SettingsPanel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const _SettingsPreferenceHeading(
                        icon: Icons.timer_outlined,
                        title: 'Ongoing timer notification',
                        subtitle: 'Choose how an active focus session appears.',
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: FocusSessionNotificationStyle.values.map((style) {
                          return ChoiceChip(
                            key: ValueKey<String>('settings-notification-style-${style.preferenceValue}'),
                            label: Text(style.label),
                            selected: notificationStyle == style,
                            onSelected: (_) => _selectNotificationStyle(context, ref, style),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 20),
                      const Divider(height: 1),
                      const SizedBox(height: 17),
                      const _SettingsPreferenceHeading(
                        icon: Icons.notifications_active_outlined,
                        title: 'Session completion alert',
                        subtitle: 'Choose the alert style used when a timer ends.',
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: FocusSessionEndAlertStyle.values.map((style) {
                          return ChoiceChip(
                            key: ValueKey<String>('settings-end-alert-${style.preferenceValue}'),
                            label: Text(style.label),
                            selected: endAlertStyle == style,
                            onSelected: (_) => _selectEndAlertStyle(context, ref, style),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          key: const ValueKey<String>('settings-android-alert-channel'),
                          onPressed: () => _openEndAlertChannelSettings(context, ref, endAlertStyle),
                          icon: const Icon(Icons.tune_rounded, size: 17),
                          label: const Text('Android alert settings'),
                        ),
                      ),
                      const Divider(height: 1),
                      const SizedBox(height: 8),
                      _SettingsActionTile(
                        icon: Icons.settings_outlined,
                        title: 'App notification permissions',
                        subtitle: 'Manage FocusOra permissions in Android Settings.',
                        onTap: () => _openNotificationSettings(context, ref),
                        key: const ValueKey<String>('settings-open-notification-permissions'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                const _SettingsSectionTitle(title: 'QUICK ACCESS'),
                const SizedBox(height: 10),
                _SettingsPanel(
                  child: Column(
                    children: <Widget>[
                      _SettingsActionTile(
                        icon: Icons.history_rounded,
                        title: 'Session history',
                        subtitle: 'Review your completed focus sessions.',
                        onTap: () => context.push('/history'),
                      ),
                      const Divider(height: 1),
                      _SettingsActionTile(
                        icon: Icons.center_focus_strong_rounded,
                        title: 'Focus timer',
                        subtitle: 'Open focus modes and timer controls.',
                        onTap: () => context.push('/focus'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                const _SettingsSectionTitle(title: 'ABOUT'),
                const SizedBox(height: 10),
                _SettingsPanel(
                  child: const FocusOraBrandLockup(
                    iconSize: 42,
                    fontSize: 15,
                    taglineFontSize: 11,
                    spacing: 12,
                  ),
                ),
                const SizedBox(height: 12),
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

class _SettingsSectionTitle extends StatelessWidget {
  const _SettingsSectionTitle({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: const TextStyle(
        color: FocusOraColors.textSecondary,
        fontSize: 10,
        fontWeight: FontWeight.w800,
        letterSpacing: 1.1,
      ),
    );
  }
}

class _SettingsPanel extends StatelessWidget {
  const _SettingsPanel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: FocusOraColors.surface,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: Colors.white.withAlpha(18)),
      ),
      child: child,
    );
  }
}

class _SettingsPreferenceHeading extends StatelessWidget {
  const _SettingsPreferenceHeading({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: FocusOraColors.primary.withAlpha(30),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: FocusOraColors.secondary, size: 20),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                title,
                style: const TextStyle(
                  color: FocusOraColors.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: const TextStyle(
                  color: FocusOraColors.textSecondary,
                  fontSize: 11,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SettingsActionTile extends StatelessWidget {
  const _SettingsActionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.actionLabel,
    super.key,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final String? actionLabel;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(13),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: <Widget>[
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: FocusOraColors.primary.withAlpha(30),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: FocusOraColors.secondary, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      style: const TextStyle(
                        color: FocusOraColors.textPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: FocusOraColors.textSecondary,
                        fontSize: 11,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              if (actionLabel != null) ...<Widget>[
                const SizedBox(width: 8),
                Text(
                  actionLabel!,
                  style: const TextStyle(
                    color: FocusOraColors.secondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ] else
                const Icon(
                  Icons.chevron_right_rounded,
                  color: FocusOraColors.textSecondary,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
