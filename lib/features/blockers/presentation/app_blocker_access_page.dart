import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/theme/focusora_colors.dart';
import '../../focus/application/focus_session_controller.dart';
import '../data/installed_apps_service.dart';

class AppBlockerAccessPage extends ConsumerStatefulWidget {
  const AppBlockerAccessPage({super.key});

  @override
  ConsumerState<AppBlockerAccessPage> createState() =>
      _AppBlockerAccessPageState();
}

class _AppBlockerAccessPageState extends ConsumerState<AppBlockerAccessPage>
    with WidgetsBindingObserver {
  static const String _consentKey = 'focusora_blocking_consent_v1';

  final AppBlockingService _blockingService = AppBlockingService();

  bool _isLoading = true;
  bool _hasConsented = false;
  bool _consentChecked = false;
  bool _serviceEnabled = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_refreshStatus());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshStatus());
    }
  }

  Future<void> _refreshStatus() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final hasConsented = preferences.getBool(_consentKey) ?? false;
      var serviceEnabled = false;
      try {
        serviceEnabled =
            await _blockingService.isAccessibilityServiceEnabled();
      } catch (_) {
        _errorMessage =
            'FocusOra could not check Android access. Make sure you opened the installed Android app.';
      }

      if (!mounted) return;
      setState(() {
        _hasConsented = hasConsented;
        _consentChecked = hasConsented;
        _serviceEnabled = serviceEnabled;
        _isLoading = false;
      });

      // A newly enabled AccessibilityService starts in a safe, inactive state.
      // Re-sync it with the actual restored FocusOra timer when the user returns.
      try {
        final session = ref.read(focusSessionProvider);
        await _blockingService.syncFocusSessionActive(
          session.isRunning,
          countdownEndsAtUtc: session.countdownEndsAtUtc,
        );
      } catch (_) {
        // The permission state remains visible even if native sync is unavailable.
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'Could not load the app-blocking permission status.';
      });
    }
  }

  Future<void> _acceptAndOpenSettings() async {
    if (!_consentChecked) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please read and accept the separate app-blocking disclosure first.'),
        ),
      );
      return;
    }

    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setBool(_consentKey, true);
      await _blockingService.saveConsent(true);

      if (!mounted) return;
      setState(() {
        _hasConsented = true;
        _errorMessage = null;
      });

      await _blockingService.openAccessibilitySettings();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage =
            'The disclosure was saved, but Android Settings could not be opened. Open Settings manually and search for Accessibility.';
      });
    }
  }

  Future<void> _withdrawConsent() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setBool(_consentKey, false);
      await _blockingService.saveConsent(false);

      if (!mounted) return;
      setState(() {
        _hasConsented = false;
        _consentChecked = false;
        _errorMessage = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('App blocking consent withdrawn. FocusOra will not enforce the blocklist.'),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Could not withdraw consent on this device. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final accessReady = _hasConsented && _serviceEnabled;

    return Scaffold(
      appBar: AppBar(title: const Text('App blocker access')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: FocusOraColors.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: (accessReady
                              ? FocusOraColors.success
                              : FocusOraColors.primary)
                          .withAlpha(90),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Icon(
                            accessReady
                                ? Icons.verified_user_outlined
                                : Icons.shield_outlined,
                            color: accessReady
                                ? FocusOraColors.success
                                : const Color(0xFFB9B8FF),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              accessReady ? 'Permission is ready' : 'Permission not ready',
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 9),
                      Text(
                        _isLoading
                            ? 'Checking Android permission…'
                            : accessReady
                                ? 'You have consented and enabled FocusOra app-blocking access. Restrictions apply only to selected apps while a focus session is running.'
                                : 'App blocking will remain off until you give consent here and enable FocusOra in Android Accessibility settings.',
                        style: const TextStyle(
                          color: FocusOraColors.textSecondary,
                          fontSize: 13,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                Text(
                  'Important permission disclosure',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 10),
                const Text(
                  'FocusOra uses Android AccessibilityService only to detect which app is currently in the foreground. It reads the foreground app’s package name and compares it on this device with the apps you selected.',
                  style: TextStyle(
                    color: FocusOraColors.textSecondary,
                    fontSize: 13,
                    height: 1.55,
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  'FocusOra does not read screen text, messages, passwords, keystrokes, or the contents of other apps. This foreground-app information is not sent to FocusOra servers. The service checks selected apps only while your focus session is active.',
                  style: TextStyle(
                    color: FocusOraColors.textSecondary,
                    fontSize: 13,
                    height: 1.55,
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  'This is an optional productivity feature. You can allow a blocked app once, pause app blocking, withdraw consent here, or turn off FocusOra in Android Accessibility settings at any time.',
                  style: TextStyle(
                    color: FocusOraColors.textSecondary,
                    fontSize: 13,
                    height: 1.55,
                  ),
                ),
                const SizedBox(height: 16),
                CheckboxListTile(
                  value: _consentChecked,
                  onChanged: _isLoading
                      ? null
                      : (value) {
                          setState(() {
                            _consentChecked = value ?? false;
                          });
                        },
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: const Text(
                    'I understand and agree to this use of Android AccessibilityService.',
                    style: TextStyle(fontSize: 13, height: 1.4),
                  ),
                ),
                const SizedBox(height: 8),
                FilledButton.icon(
                  onPressed: _isLoading || !_consentChecked
                      ? null
                      : _acceptAndOpenSettings,
                  icon: const Icon(Icons.settings_outlined),
                  label: Text(
                    _hasConsented
                        ? 'Open Android accessibility settings'
                        : 'Agree and open Android settings',
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: _isLoading ? null : _refreshStatus,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Check permission status'),
                ),
                if (_hasConsented) ...<Widget>[
                  const SizedBox(height: 10),
                  TextButton(
                    onPressed: _isLoading ? null : _withdrawConsent,
                    child: const Text('Withdraw app-blocking consent'),
                  ),
                ],
                if (_errorMessage != null) ...<Widget>[
                  const SizedBox(height: 12),
                  Text(
                    _errorMessage!,
                    style: const TextStyle(
                      color: FocusOraColors.accent,
                      fontSize: 12,
                      height: 1.45,
                    ),
                  ),
                ],
                const SizedBox(height: 22),
                Text(
                  'What to do in Android Settings',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 8),
                const Text(
                  '''1. Open Accessibility or Installed apps / Downloaded apps.
2. Select “FocusOra app blocker”.
3. Turn on the service and confirm Android’s warning.
4. Return to FocusOra and tap “Check permission status”.''',
                  style: TextStyle(
                    color: FocusOraColors.textSecondary,
                    fontSize: 12,
                    height: 1.7,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'The wording and menu location can differ between Android devices. Turning off the service in Android Settings immediately stops FocusOra from receiving accessibility events.',
                  style: TextStyle(
                    color: FocusOraColors.textSecondary,
                    fontSize: 11,
                    height: 1.5,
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
