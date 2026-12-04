import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

class YouTubeStudyModeScreen extends StatelessWidget {
  const YouTubeStudyModeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('YouTube Study Mode')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: AppTheme.error.withOpacity(0.12),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Icon(
              Icons.play_circle_fill_rounded,
              color: AppTheme.error,
              size: 35,
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'A calmer way to study on YouTube.',
            style: TextStyle(
              fontSize: 25,
              height: 1.15,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.45,
            ),
          ),
          const SizedBox(height: 9),
          const Text(
            'The planned study experience will help reduce distracting recommendations while keeping study content accessible.',
            style: TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 13,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.warning.withOpacity(0.09),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppTheme.warning.withOpacity(0.2)),
            ),
            child: const Row(
              children: [
                Icon(Icons.hourglass_top_rounded, color: AppTheme.warning),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Planned feature · Post-MVP',
                    style: TextStyle(
                      color: AppTheme.warning,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const _RestrictionPreview(
            icon: Icons.home_outlined,
            title: 'Hide Home Feed',
            description: 'Reduce the temptation to browse unrelated videos.',
          ),
          const _RestrictionPreview(
            icon: Icons.recommend_outlined,
            title: 'Hide Suggested Videos',
            description: 'Keep attention on the video you opened to study.',
          ),
          const _RestrictionPreview(
            icon: Icons.chat_bubble_outline_rounded,
            title: 'Hide Comments',
            description: 'Remove another source of distraction.',
          ),
          const SizedBox(height: 18),
          const SizedBox(
            height: 54,
            child: FilledButton(
              onPressed: null,
              child: Text('Study Mode is not available yet'),
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'No YouTube settings are changed by this preview.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppTheme.textMuted, fontSize: 10),
          ),
        ],
      ),
    );
  }
}

class _RestrictionPreview extends StatelessWidget {
  const _RestrictionPreview({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(17),
          border: Border.all(color: AppTheme.borderSubtle),
        ),
        child: Row(
          children: [
            Icon(icon, color: AppTheme.brandLavender, size: 21),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  )),
                  const SizedBox(height: 3),
                  Text(description, style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 10,
                    height: 1.4,
                  )),
                ],
              ),
            ),
            const Icon(
              Icons.lock_outline_rounded,
              color: AppTheme.textMuted,
              size: 17,
            ),
          ],
        ),
      );
}
