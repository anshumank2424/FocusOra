import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/branding/focusora_brand.dart';
import '../../../core/constants/app_preferences.dart';
import '../../../core/navigation/focusora_shell.dart';
import '../../../core/theme/app_theme.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  bool _isContinuing = false;

  Future<void> _continue() async {
    if (_isContinuing) return;
    setState(() => _isContinuing = true);
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setBool(onboardingCompletedKey, true);
    } catch (_) {
      // Continue into the app if the preference write is unavailable.
    }
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => const FocusOraShell()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 26),
          child: Column(
            children: [
              const Align(
                alignment: Alignment.centerLeft,
                child: FocusOraBrand(markSize: 44),
              ),
              const Spacer(),
              Container(
                width: double.infinity,
                height: 260,
                decoration: BoxDecoration(
                  gradient: AppTheme.focusCardGradient,
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(color: AppTheme.borderStrong),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Positioned(
                      top: 26,
                      right: 34,
                      child: Icon(
                        Icons.auto_awesome_rounded,
                        size: 24,
                        color: AppTheme.brandLavender.withOpacity(0.8),
                      ),
                    ),
                    Positioned(
                      left: 35,
                      bottom: 38,
                      child: Icon(
                        Icons.menu_book_rounded,
                        size: 44,
                        color: AppTheme.success.withOpacity(0.9),
                      ),
                    ),
                    Positioned(
                      right: 38,
                      bottom: 36,
                      child: Icon(
                        Icons.lightbulb_outline_rounded,
                        size: 36,
                        color: AppTheme.focusAccent.withOpacity(0.9),
                      ),
                    ),
                    Container(
                      width: 160,
                      height: 160,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppTheme.brandPurple.withOpacity(0.12),
                        boxShadow: [
                          BoxShadow(
                            color: AppTheme.brandPurple.withOpacity(0.22),
                            blurRadius: 42,
                            spreadRadius: 8,
                          ),
                        ],
                      ),
                      child: const Center(child: FocusOraMark(size: 118)),
                    ),
                    Positioned(
                      bottom: 25,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 13,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.background.withOpacity(0.82),
                          borderRadius: BorderRadius.circular(30),
                        ),
                        child: const Text(
                          'YOUR SPACE TO FOCUS',
                          style: TextStyle(
                            color: AppTheme.textSecondary,
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.2,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              const Text(
                'Focus deeply.\nAchieve consistently.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 31,
                  height: 1.16,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.8,
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Build steady study habits with focused sessions, clear progress, and fewer distractions.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 14,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 25),
              const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _ProgressDot(active: true),
                  SizedBox(width: 7),
                  _ProgressDot(active: false),
                  SizedBox(width: 7),
                  _ProgressDot(active: false),
                ],
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 56,
                child: FilledButton(
                  onPressed: _isContinuing ? null : _continue,
                  child: _isContinuing
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Get Started'),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Small steps. Deep work. Real progress.',
                style: TextStyle(
                  color: AppTheme.textMuted,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProgressDot extends StatelessWidget {
  const _ProgressDot({required this.active});
  final bool active;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: active ? 24 : 7,
        height: 7,
        decoration: BoxDecoration(
          color: active ? AppTheme.brandPurple : AppTheme.disabled,
          borderRadius: BorderRadius.circular(20),
        ),
      );
}
