import 'package:flutter/material.dart';

import '../../../core/theme/focusora_colors.dart';
import '../../../core/widgets/focusora_brand_lockup.dart';
import '../../../core/widgets/focusora_reference_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/theme/focusora_colors.dart';
import '../../../core/widgets/focusora_brand_lockup.dart';

class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key});

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  bool _isCompleting = false;
  String? _saveError;

  Future<void> _getStarted() async {
    if (_isCompleting) return;
    setState(() {
      _isCompleting = true;
      _saveError = null;
    });

    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setBool('focusora_onboarding_complete_v1', true);
      if (!mounted) return;
      context.go('/home');
    } catch (error) {
      debugPrint('FocusOra could not save onboarding completion: $error');
      if (!mounted) return;
      setState(() {
        _isCompleting = false;
        _saveError = 'Your welcome progress could not be saved. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FocusOraColors.background,
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          const FocusOraReferenceBackdrop(
            asset: 'assets/images/art_home.webp',
            bottomShade: false,
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const <double>[0, .38, .72, 1],
                colors: <Color>[
                  const Color(0x33080518),
                  const Color(0x22080518),
                  const Color(0xAA080511),
                  FocusOraColors.background.withAlpha(250),
                ],
              ),
            ),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return Padding(
                  padding: const EdgeInsets.fromLTRB(24, 24, 24, 25),
                  child: Column(
                    children: <Widget>[
                      const Spacer(flex: 4),
                      const Center(
                        child: FocusOraBrandLockup(
                          key: ValueKey<String>('onboarding-brand-lockup'),
                          iconSize: 82,
                          fontSize: 34,
                          taglineFontSize: 13,
                          spacing: 14,
                          showDivider: false,
                          tagline: 'Focus. Achieve. Grow.',
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const Spacer(flex: 5),
                      if (_saveError != null) ...<Widget>[
                        Text(
                          _saveError!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: FocusOraColors.accent,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      FocusOraReferenceButton(
                        key: const ValueKey<String>('onboarding-get-started'),
                        label: _isCompleting ? 'Starting…' : 'Get Started',
                        onPressed: _isCompleting ? null : _getStarted,
                        icon: Icons.arrow_forward_rounded,
                        height: 50,
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

