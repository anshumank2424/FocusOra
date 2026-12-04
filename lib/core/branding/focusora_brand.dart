import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Reusable FocusOra logo lockup.
///
/// The spiral mark uses the exact artwork supplied for the FocusOra brand.
class FocusOraBrand extends StatelessWidget {
  const FocusOraBrand({
    super.key,
    this.markSize = 44,
    this.showTagline = true,
  });

  final double markSize;
  final bool showTagline;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: 'FocusOra',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          FocusOraMark(size: markSize),
          SizedBox(width: markSize * 0.23),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text.rich(
                const TextSpan(
                  children: [
                    TextSpan(
                      text: 'Focus',
                      style: TextStyle(color: AppTheme.textPrimary),
                    ),
                    TextSpan(
                      text: 'Ora',
                      style: TextStyle(color: AppTheme.brandLavender),
                    ),
                  ],
                ),
                style: TextStyle(
                  fontSize: markSize * 0.39,
                  height: 1,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.65,
                ),
              ),
              if (showTagline) ...[
                SizedBox(height: markSize * 0.075),
                Text(
                  'YOUR SPACE TO FOCUS',
                  style: TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: markSize * 0.195,
                    letterSpacing: markSize * 0.027,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// The official FocusOra spiral symbol.
class FocusOraMark extends StatelessWidget {
  const FocusOraMark({super.key, this.size = 44});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      image: true,
      label: 'FocusOra spiral logo',
      child: Image.asset(
        'assets/branding/focusora_spiral.webp',
        width: size,
        height: size,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
        errorBuilder: (context, error, stackTrace) {
          return SizedBox(
            width: size,
            height: size,
            child: const Center(
              child: Icon(Icons.image_not_supported_outlined, size: 20),
            ),
          );
        },
      ),
    );
  }
}
