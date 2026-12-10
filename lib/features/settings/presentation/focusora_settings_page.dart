import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/focusora_colors.dart';
import '../../../core/widgets/focusora_bottom_navigation.dart';
import '../../focus/application/focus_session_notification_service.dart';

class FocusOraSettingsPage extends ConsumerWidget {
  const FocusOraSettingsPage({super.key});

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
        const SnackBar(
          content: Text('Could not open notification settings.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
                  'Manage your FocusOra experience.',
                  style: TextStyle(
                    color: FocusOraColors.textSecondary,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 24),
                const _SettingsSectionTitle(title: 'FOCUS & SESSIONS'),
                const SizedBox(height: 10),
                _SettingsOptionTile(
                  icon: Icons.notifications_none_rounded,
                  title: 'Notifications',
                  subtitle: 'Manage FocusOra notification settings',
                  onTap: () => _openNotificationSettings(context, ref),
                ),
                const SizedBox(height: 10),
                _SettingsOptionTile(
                  icon: Icons.history_rounded,
                  title: 'Session history',
                  subtitle: 'Review your completed focus sessions',
                  onTap: () => context.push('/history'),
                ),
                const SizedBox(height: 10),
                _SettingsOptionTile(
                  icon: Icons.timer_outlined,
                  title: 'Focus timer',
                  subtitle: 'Open focus modes and timer controls',
                  onTap: () => context.push('/focus'),
                ),
                const SizedBox(height: 24),
                const _SettingsSectionTitle(title: 'ABOUT'),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(17),
                  decoration: BoxDecoration(
                    color: FocusOraColors.surface,
                    borderRadius: BorderRadius.circular(19),
                    border: Border.all(color: Colors.white.withAlpha(18)),
                  ),
                  child: const Row(
                    children: <Widget>[
                      Image(
                        image: AssetImage('assets/branding/focusora-mark.webp'),
                        width: 42,
                        height: 42,
                      ),
                      SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'FocusOra',
                              style: TextStyle(
                                color: FocusOraColors.textPrimary,
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            SizedBox(height: 3),
                            Text(
                              'Focus. Achieve. Grow.',
                              style: TextStyle(
                                color: FocusOraColors.textSecondary,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: const FocusOraBottomNavigation(currentIndex: 3),
    );
  }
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

class _SettingsOptionTile extends StatelessWidget {
  const _SettingsOptionTile({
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
  Widget build(BuildContext context) {
    return Material(
      color: FocusOraColors.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 15),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.white.withAlpha(18)),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: FocusOraColors.primary.withAlpha(30),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(icon, color: FocusOraColors.secondary, size: 21),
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
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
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
