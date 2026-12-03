import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/theme/focusora_colors.dart';
import '../data/installed_apps_service.dart';
import '../domain/installed_app.dart';

class AppBlocklistPage extends StatefulWidget {
  const AppBlocklistPage({super.key});

  @override
  State<AppBlocklistPage> createState() => _AppBlocklistPageState();
}

class _AppBlocklistPageState extends State<AppBlocklistPage> {
  static const String _preferencesKey = 'focusora_blocked_packages_v1';

  final AppBlockingService _installedAppsService = AppBlockingService();
  final TextEditingController _searchController = TextEditingController();

  List<InstalledApp> _apps = const <InstalledApp>[];
  Set<String> _blockedPackages = <String>{};
  bool _isLoading = true;
  bool _isSaving = false;
  bool _hasBlockingConsent = false;
  bool _isAccessibilityEnabled = false;
  String? _loadError;
  String? _saveError;
  String _searchQuery = '';

  List<InstalledApp> get _filteredApps {
    final query = _searchQuery.trim().toLowerCase();
    if (query.isEmpty) return _apps;
    return _apps.where((app) {
      return app.label.toLowerCase().contains(query) ||
          app.packageName.toLowerCase().contains(query);
    }).toList();
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });

    try {
      final preferences = await SharedPreferences.getInstance();
      final savedPackages =
          preferences.getStringList(_preferencesKey) ?? <String>[];
      final hasConsent =
          preferences.getBool('focusora_blocking_consent_v1') ?? false;

      if (mounted) {
        setState(() {
          _blockedPackages = savedPackages.toSet();
          _hasBlockingConsent = hasConsent;
        });
      }

      // Keep Android's native service configuration in sync with the locally
      // saved list. A failed sync does not discard the user's saved selection.
      try {
        await _installedAppsService.setBlockedPackages(savedPackages);
      } catch (_) {}
      try {
        final enabled =
            await _installedAppsService.isAccessibilityServiceEnabled();
        if (mounted) {
          setState(() {
            _isAccessibilityEnabled = enabled;
          });
        }
      } catch (_) {}

      final apps = await _installedAppsService.getLaunchableApps();
      if (!mounted) return;

      setState(() {
        _apps = apps;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError =
            'FocusOra could not read the app list on this device. Check that you are using the Android app, then try again.';
      });
    }
  }

  Future<void> _setBlocked(InstalledApp app, bool shouldBlock) async {
    if (_isSaving) return;

    final updatedPackages = <String>{..._blockedPackages};
    if (shouldBlock) {
      updatedPackages.add(app.packageName);
    } else {
      updatedPackages.remove(app.packageName);
    }

    setState(() {
      _isSaving = true;
      _saveError = null;
    });

    try {
      final preferences = await SharedPreferences.getInstance();
      final values = updatedPackages.toList()..sort();
      final saved = await preferences.setStringList(_preferencesKey, values);
      if (!saved) {
        throw StateError('Preferences did not confirm the save.');
      }

      if (!mounted) return;
      setState(() {
        _blockedPackages = updatedPackages;
      });
      try {
        await _installedAppsService.setBlockedPackages(values);
      } catch (_) {
        if (mounted) {
          setState(() {
            _saveError =
                'Your selection is saved, but Android could not sync it yet. Reopen this page to retry.';
          });
        }
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saveError = 'Could not save your selection. Please try again.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final filteredApps = _filteredApps;

    return Scaffold(
      appBar: AppBar(
        title: const Text('App blocker'),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.all(17),
                  decoration: BoxDecoration(
                    color: FocusOraColors.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: FocusOraColors.primary.withAlpha(85),
                    ),
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Icon(
                            Icons.shield_moon_outlined,
                            color: Color(0xFFB9B8FF),
                          ),
                          SizedBox(width: 9),
                          Text(
                            'Your distraction list',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 9),
                      Text(
                        'Choose the apps you want FocusOra to restrict during a focus session. Your selection is stored on this device.',
                        style: TextStyle(
                          color: FocusOraColors.textSecondary,
                          fontSize: 13,
                          height: 1.45,
                        ),
                      ),
                      SizedBox(height: 12),
                      Text(
                        _hasBlockingConsent && _isAccessibilityEnabled
                            ? 'ACCESS READY — RESTRICTIONS APPLY ONLY DURING FOCUS SESSIONS'
                            : 'SETUP REQUIRED — APP BLOCKING IS OFF',
                        style: TextStyle(
                          color: Color(0xFFFBBF24),
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.75,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () => context.push('/blockers/access'),
                  icon: const Icon(Icons.security_rounded),
                  label: Text(
                    _hasBlockingConsent && _isAccessibilityEnabled
                        ? 'Manage Android access'
                        : 'Set up Android access',
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        'Installed apps',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: FocusOraColors.surfaceRaised,
                        borderRadius: BorderRadius.circular(30),
                      ),
                      child: Text(
                        '${_blockedPackages.length} selected',
                        style: const TextStyle(
                          color: FocusOraColors.textSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _searchController,
                  onChanged: (value) {
                    setState(() {
                      _searchQuery = value;
                    });
                  },
                  decoration: InputDecoration(
                    hintText: 'Search apps',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _searchQuery.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear search',
                            onPressed: () {
                              _searchController.clear();
                              setState(() {
                                _searchQuery = '';
                              });
                            },
                            icon: const Icon(Icons.close_rounded),
                          ),
                  ),
                ),
                if (_saveError != null) ...<Widget>[
                  const SizedBox(height: 10),
                  _MessageCard(
                    message: _saveError!,
                    icon: Icons.error_outline_rounded,
                    color: FocusOraColors.accent,
                  ),
                ],
                const SizedBox(height: 12),
                if (_isLoading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 42),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_loadError != null)
                  _LoadErrorState(
                    message: _loadError!,
                    onRetry: _load,
                  )
                else if (_apps.isEmpty)
                  const _EmptyAppsState()
                else if (filteredApps.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 34),
                    child: Center(
                      child: Text(
                        'No apps match your search.',
                        style: TextStyle(color: FocusOraColors.textSecondary),
                      ),
                    ),
                  )
                else
                  ...filteredApps.map((app) {
                    final isBlocked =
                        _blockedPackages.contains(app.packageName);
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: Material(
                        color: FocusOraColors.surface,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: BorderSide(
                            color: isBlocked
                                ? FocusOraColors.primary.withAlpha(125)
                                : Colors.white.withAlpha(15),
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: ListTile(
                          key: ValueKey<String>(
                            'block-app-${app.packageName}',
                          ),
                          onTap: _isSaving
                              ? null
                              : () => _setBlocked(app, !isBlocked),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 3,
                          ),
                          leading: CircleAvatar(
                            radius: 20,
                            backgroundColor: FocusOraColors.surfaceHighest,
                            child: Text(
                              app.label.substring(0, 1).toUpperCase(),
                              style: const TextStyle(
                                color: FocusOraColors.textPrimary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          title: Text(
                            app.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            app.packageName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: FocusOraColors.textSecondary,
                              fontSize: 10,
                            ),
                          ),
                          trailing: Checkbox(
                            value: isBlocked,
                            onChanged: _isSaving
                                ? null
                                : (value) => _setBlocked(app, value ?? false),
                          ),
                        ),
                      ),
                    );
                  }),
                if (_isSaving) ...<Widget>[
                  const SizedBox(height: 8),
                  const LinearProgressIndicator(minHeight: 2),
                ],
                const SizedBox(height: 14),
                const Text(
                  'You can change this list at any time. FocusOra will not hide apps, lock your device, or prevent you from stopping the feature.',
                  style: TextStyle(
                    color: FocusOraColors.textSecondary,
                    fontSize: 11,
                    height: 1.45,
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

class _MessageCard extends StatelessWidget {
  const _MessageCard({
    required this.message,
    required this.icon,
    required this.color,
  });

  final String message;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withAlpha(18),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: color.withAlpha(65)),
      ),
      child: Row(
        children: <Widget>[
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: color, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

class _LoadErrorState extends StatelessWidget {
  const _LoadErrorState({
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 30),
      child: Column(
        children: <Widget>[
          const Icon(
            Icons.phone_android_rounded,
            color: FocusOraColors.textSecondary,
            size: 34,
          ),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: FocusOraColors.textSecondary,
              fontSize: 12,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Try again'),
          ),
        ],
      ),
    );
  }
}

class _EmptyAppsState extends StatelessWidget {
  const _EmptyAppsState();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 34),
      child: Column(
        children: <Widget>[
          Icon(
            Icons.apps_rounded,
            color: FocusOraColors.textSecondary,
            size: 36,
          ),
          SizedBox(height: 12),
          Text(
            'No launchable apps were found.',
            style: TextStyle(
              color: FocusOraColors.textSecondary,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}
