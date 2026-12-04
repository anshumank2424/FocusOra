import 'package:flutter/material.dart';

import '../../../core/branding/focusora_brand.dart';
import '../../../core/theme/app_theme.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({
    super.key,
    required this.onOpenBlockers,
    required this.onOpenYouTubeStudyMode,
  });

  final VoidCallback onOpenBlockers;
  final VoidCallback onOpenYouTubeStudyMode;

  void _showNotReady(BuildContext context, String feature) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(feature + ' will be connected in a later implementation step.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Profile & settings'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: AppTheme.focusCardGradient,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppTheme.borderSubtle),
            ),
            child: const Row(
              children: [
                CircleAvatar(
                  radius: 27,
                  backgroundColor: AppTheme.elevatedSurface,
                  child: Icon(
                    Icons.person_rounded,
                    color: AppTheme.brandLavender,
                    size: 27,
                  ),
                ),
                SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Local profile',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Your progress is currently saved on this device.',
                        style: TextStyle(
                          color: AppTheme.textSecondary,
                          fontSize: 11,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 23),
          const _SettingsSectionTitle('Focus preferences'),
          _SettingsTile(
            icon: Icons.tune_rounded,
            title: 'Timer settings',
            subtitle: 'Default focus and break durations',
            onTap: () => _showNotReady(context, 'Timer preferences'),
          ),
          _SettingsTile(
            icon: Icons.shield_outlined,
            title: 'Blocked apps',
            subtitle: 'Manage your distraction list',
            onTap: onOpenBlockers,
          ),
          _SettingsTile(
            icon: Icons.notifications_none_rounded,
            title: 'Notifications',
            subtitle: 'Session alerts and reminders',
            trailing: const _ComingSoonTag(),
            onTap: () => _showNotReady(context, 'Notifications'),
          ),
          _SettingsTile(
            icon: Icons.palette_outlined,
            title: 'Theme',
            subtitle: 'Deep Space · Dark',
            trailing: const Icon(
              Icons.check_circle_rounded,
              color: AppTheme.success,
              size: 18,
            ),
            onTap: () => _showNotReady(context, 'Theme selection'),
          ),
          const SizedBox(height: 18),
          const _SettingsSectionTitle('Study tools'),
          _SettingsTile(
            icon: Icons.play_circle_outline_rounded,
            title: 'YouTube Study Mode',
            subtitle: 'Hide distracting parts of YouTube',
            trailing: const _PlannedTag(),
            onTap: onOpenYouTubeStudyMode,
          ),
          const SizedBox(height: 18),
          const _SettingsSectionTitle('Data & support'),
          _SettingsTile(
            icon: Icons.cloud_outlined,
            title: 'Data & sync',
            subtitle: 'Local-first · Cloud sync not connected',
            trailing: const _ComingSoonTag(),
            onTap: () => _showNotReady(context, 'Cloud sync'),
          ),
          _SettingsTile(
            icon: Icons.backup_outlined,
            title: 'Backup',
            subtitle: 'Export your focus data',
            trailing: const _ComingSoonTag(),
            onTap: () => _showNotReady(context, 'Backup'),
          ),
          _SettingsTile(
            icon: Icons.info_outline_rounded,
            title: 'About FocusOra',
            subtitle: 'Version 1.0.0 · Your space to focus',
            onTap: () => showAboutDialog(
              context: context,
              applicationName: 'FocusOra',
              applicationVersion: '1.0.0',
              applicationLegalese: 'Small steps. Deep work. Real progress.',
              applicationIcon: const FocusOraMark(size: 42),
            ),
          ),
          const SizedBox(height: 20),
          const Center(
            child: Text(
              'BUILT FOR STEADY PROGRESS',
              style: TextStyle(
                color: AppTheme.textMuted,
                fontSize: 9,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsSectionTitle extends StatelessWidget {
  const _SettingsSectionTitle(this.title);
  final String title;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(left: 2, bottom: 9),
        child: Text(
          title.toUpperCase(),
          style: const TextStyle(
            color: AppTheme.textSecondary,
            fontSize: 10,
            letterSpacing: 1.4,
            fontWeight: FontWeight.w800,
          ),
        ),
      );
}

class _SettingsTile extends StatelessWidget {
  const _SettingsTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 3, vertical: 2),
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: AppTheme.elevatedSurface,
            borderRadius: BorderRadius.circular(13),
          ),
          child: Icon(icon, color: AppTheme.brandLavender, size: 20),
        ),
        title: Text(title, style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
        )),
        subtitle: Text(subtitle, style: const TextStyle(
          color: AppTheme.textSecondary,
          fontSize: 10,
        )),
        trailing: trailing ?? const Icon(
          Icons.chevron_right_rounded,
          color: AppTheme.textMuted,
        ),
        onTap: onTap,
      );
}

class _ComingSoonTag extends StatelessWidget {
  const _ComingSoonTag();

  @override
  Widget build(BuildContext context) => const Text(
        'LATER',
        style: TextStyle(
          color: AppTheme.textMuted,
          fontSize: 8,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.6,
        ),
      );
}

class _PlannedTag extends StatelessWidget {
  const _PlannedTag();

  @override
  Widget build(BuildContext context) => const Text(
        'PLANNED',
        style: TextStyle(
          color: AppTheme.warning,
          fontSize: 8,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.6,
        ),
      );
}
