import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/theme/focusora_colors.dart';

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
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxHeight < 680;
            final imageHeight = (constraints.maxHeight * 0.39)
                .clamp(205.0, compact ? 250.0 : 310.0)
                .toDouble();

            return SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: IntrinsicHeight(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(23, 18, 23, 22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Center(
                          child: Image.asset(
                            'assets/branding/focusora-lockup.webp',
                            key: const ValueKey<String>('onboarding-brand-lockup'),
                            width: 248,
                            height: 62,
                            fit: BoxFit.contain,
                          ),
                        ),
                        SizedBox(height: compact ? 13 : 19),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(19),
                          child: SizedBox(
                            width: double.infinity,
                            height: imageHeight,
                            child: Image.asset(
                              'assets/images/focusora-welcome-study-art.webp',
                              key: const ValueKey<String>('focusora-onboarding-art'),
                              fit: BoxFit.cover,
                              filterQuality: FilterQuality.medium,
                            ),
                          ),
                        ),
                        SizedBox(height: compact ? 18 : 24),
                        Text(
                          'Focus deeply.',
                          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.6,
                                color: FocusOraColors.textPrimary,
                              ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Achieve consistently.',
                          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                color: FocusOraColors.secondary,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.35,
                              ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Designed to help you eliminate distractions and build better study habits.',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: FocusOraColors.textSecondary,
                                height: 1.45,
                              ),
                        ),
                        const Spacer(),
                        if (_saveError != null) ...<Widget>[
                          const SizedBox(height: 18),
                          Text(
                            _saveError!,
                            style: const TextStyle(
                              color: FocusOraColors.accent,
                              fontSize: 12,
                            ),
                          ),
                        ],
                        const SizedBox(height: 21),
                        const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            _OnboardingDot(active: true),
                            SizedBox(width: 8),
                            _OnboardingDot(active: false),
                            SizedBox(width: 8),
                            _OnboardingDot(active: false),
                          ],
                        ),
                        const SizedBox(height: 20),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            key: const ValueKey<String>('onboarding-get-started'),
                            onPressed: _isCompleting ? null : _getStarted,
                            child: _isCompleting
                                ? const SizedBox(
                                    width: 19,
                                    height: 19,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: <Widget>[
                                      Text('Get Started'),
                                      SizedBox(width: 9),
                                      Icon(Icons.arrow_forward_rounded, size: 18),
                                    ],
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _OnboardingDot extends StatelessWidget {
  const _OnboardingDot({required this.active});

  final bool active;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      width: active ? 19 : 6,
      height: 6,
      decoration: BoxDecoration(
        color: active ? FocusOraColors.primary : Colors.white.withAlpha(95),
        borderRadius: BorderRadius.circular(12),
      ),
    );
  }
}
