import 'package:flutter/material.dart';

import '../theme/focusora_colors.dart';

/// Reusable FocusOra wordmark built from the verified brand mark asset and
/// native text, so the in-app identity does not depend on a fragile lockup file.
class FocusOraBrandLockup extends StatelessWidget {
  const FocusOraBrandLockup({
    super.key,
    this.iconSize = 40,
    this.fontSize = 23,
    this.spacing = 9,
  });

  final double iconSize;
  final double fontSize;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        Image.asset(
          'assets/branding/focusora-mark.webp',
          key: const ValueKey<String>('focusora-brand-mark'),
          width: iconSize,
          height: iconSize,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
        ),
        SizedBox(width: spacing),
        Flexible(
          child: Text(
            'FocusOra',
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: FocusOraColors.textPrimary,
              fontSize: fontSize,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.75,
              height: 1,
            ),
          ),
        ),
      ],
    );
  }
}
