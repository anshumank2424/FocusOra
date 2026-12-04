import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

class AppBlockerScreen extends StatefulWidget {
  const AppBlockerScreen({
    super.key,
    required this.onPreviewShield,
  });

  final VoidCallback onPreviewShield;

  @override
  State<AppBlockerScreen> createState() => _AppBlockerScreenState();
}

class _AppBlockerScreenState extends State<AppBlockerScreen> {
  String _listMode = 'Blocklist';

  void _showIntegrationNote() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'App selection will be enabled when the Android blocking service is integrated.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('App blocker'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
        children: [
          const Text(
            'Protect your focus time.',
            style: TextStyle(
              fontSize: 25,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 7),
          const Text(
            'Choose which apps should be restricted during a focus session.',
            style: TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 13,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 22),
          Container(
            padding: const EdgeInsets.all(17),
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppTheme.borderSubtle),
            ),
            child: const Row(
              children: [
                _StatusIcon(),
                SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Blocking is not active',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Android service setup is still required.',
                        style: TextStyle(
                          color: AppTheme.textSecondary,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                _NotActiveBadge(),
              ],
            ),
          ),
          const SizedBox(height: 20),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment<String>(
                value: 'Blocklist',
                label: Text('Blocklist'),
                icon: Icon(Icons.block_rounded),
              ),
              ButtonSegment<String>(
                value: 'Allowlist',
                label: Text('Allowlist'),
                icon: Icon(Icons.verified_user_outlined),
              ),
            ],
            selected: {_listMode},
            onSelectionChanged: (selection) {
              setState(() => _listMode = selection.first);
            },
            showSelectedIcon: false,
          ),
          const SizedBox(height: 19),
          Row(
            children: [
              Expanded(
                child: Text(
                  _listMode == 'Blocklist' ? 'Blocked apps' : 'Allowed apps',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const Text(
                '0 selected',
                style: TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 11,
                ),
              ),
            ],
          ),
          const SizedBox(height: 11),
          Container(
            padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppTheme.borderSubtle),
            ),
            child: Column(
              children: [
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    color: AppTheme.elevatedSurface,
                    borderRadius: BorderRadius.circular(17),
                  ),
                  child: const Icon(
                    Icons.apps_rounded,
                    color: AppTheme.textSecondary,
                    size: 27,
                  ),
                ),
                const SizedBox(height: 13),
                Text(
                  'No ' + _listMode.toLowerCase() + ' apps yet',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Installed-app discovery and selection will be connected with the Android blocker service.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 11,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: _showIntegrationNote,
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Add apps'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          FilledButton.tonalIcon(
            onPressed: _showIntegrationNote,
            icon: const Icon(Icons.shield_outlined),
            label: const Text('Enable app blocking'),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: widget.onPreviewShield,
            icon: const Icon(Icons.visibility_outlined),
            label: const Text('Preview focus shield screen'),
          ),
          const SizedBox(height: 12),
          const Text(
            'The controls above are a UI preview. No apps are currently being monitored or blocked.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppTheme.textMuted,
              fontSize: 10,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusIcon extends StatelessWidget {
  const _StatusIcon();

  @override
  Widget build(BuildContext context) => Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: AppTheme.warning.withOpacity(0.12),
          borderRadius: BorderRadius.circular(14),
        ),
        child: const Icon(Icons.shield_outlined, color: AppTheme.warning),
      );
}

class _NotActiveBadge extends StatelessWidget {
  const _NotActiveBadge();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
        decoration: BoxDecoration(
          color: AppTheme.warning.withOpacity(0.12),
          borderRadius: BorderRadius.circular(20),
        ),
        child: const Text(
          'NOT ACTIVE',
          style: TextStyle(
            color: AppTheme.warning,
            fontSize: 8,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.4,
          ),
        ),
      );
}

class FocusModeActiveScreen extends StatelessWidget {
  const FocusModeActiveScreen({
    super.key,
    required this.onReturnToFocus,
  });

  final VoidCallback onReturnToFocus;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                  tooltip: 'Close preview',
                ),
              ),
              const Spacer(),
              Container(
                width: 94,
                height: 94,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppTheme.brandPurple.withOpacity(0.16),
                  boxShadow: [
                    BoxShadow(
                      color: AppTheme.brandPurple.withOpacity(0.2),
                      blurRadius: 36,
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.shield_rounded,
                  color: AppTheme.brandLavender,
                  size: 48,
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'Focus mode active',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 27,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'This is the screen that can be shown when a distracting app is restricted during a focus session.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 13,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 22),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppTheme.borderSubtle),
                ),
                child: const Column(
                  children: [
                    Text(
                      'A little reminder',
                      style: TextStyle(
                        color: AppTheme.brandLavender,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'You chose this time for something that matters. Return to your next small step.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.45,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'PREVIEW ONLY — APP BLOCKING IS NOT CONNECTED',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppTheme.warning,
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.7,
                ),
              ),
              const Spacer(),
              SizedBox(
                width: double.infinity,
                height: 56,
                child: FilledButton.icon(
                  onPressed: onReturnToFocus,
                  icon: const Icon(Icons.arrow_back_rounded),
                  label: const Text('Return to focus'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
