import 'package:flutter/material.dart';

import '../theme/focusora_colors.dart';

/// The shared FocusOra identity: official swirl asset, divider and wordmark.
class FocusOraBrandLockup extends StatelessWidget {
  const FocusOraBrandLockup({
    super.key,
    this.iconSize = 40,
    this.fontSize = 23,
    this.taglineFontSize = 11,
    this.spacing = 9,
    this.showDivider = true,
    this.tagline = 'Focus. Achieve. Grow.',
    this.fontWeight = FontWeight.w800,
    this.wordmarkColor = FocusOraColors.textPrimary,
    this.taglineColor = FocusOraColors.textSecondary,
    this.dividerColor,
  });

  final double iconSize;
  final double fontSize;
  final double taglineFontSize;
  final double spacing;
  final bool showDivider;
  final String? tagline;
  final FontWeight fontWeight;
  final Color wordmarkColor;
  final Color taglineColor;
  final Color? dividerColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        Image.asset(
          'assets/branding/focusora-mark.webp',
          key: const ValueKey<String>('focusora-brand-mark'),
          semanticLabel: 'FocusOra logo',
          width: iconSize,
          height: iconSize,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
        ),
        if (showDivider) ...<Widget>[
          SizedBox(width: spacing * 0.55),
          Container(
            key: const ValueKey<String>('focusora-brand-divider'),
            width: 1.2,
            height: iconSize * 0.78,
            decoration: BoxDecoration(
              color: dividerColor ??
                  FocusOraColors.textSecondary.withAlpha(115),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          SizedBox(width: spacing),
        ] else
          SizedBox(width: spacing),
        Flexible(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'FocusOra',
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: wordmarkColor,
                  fontSize: fontSize,
                  fontWeight: fontWeight,
                  letterSpacing: -0.75,
                  height: 1,
                ),
              ),
              if (tagline != null) ...<Widget>[
                const SizedBox(height: 4),
                Text(
                  tagline!,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: taglineColor,
                    fontSize: taglineFontSize,
                    fontWeight: FontWeight.w400,
                    letterSpacing: 0,
                    height: 1.1,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
