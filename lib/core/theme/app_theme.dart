import 'package:flutter/material.dart';

/// Single source of truth for FocusOra's brand and semantic colours.
///
/// Brand purple is sampled from the owner-supplied spiral logo. Components
/// should use these semantic tokens instead of introducing local hex values.
class AppTheme {
  AppTheme._();

  // Brand foundation.
  static const Color brandPurple = Color(0xFF7024FA);
  static const Color brandPurpleDeep = Color(0xFF4D13C7);
  static const Color brandPurpleGlow = Color(0xFF934BFF);
  static const Color brandLavender = Color(0xFFD7C5FF);

  // App surfaces.
  static const Color background = Color(0xFF090611);
  static const Color surface = Color(0xFF130E20);
  static const Color elevatedSurface = Color(0xFF1D1530);
  static const Color overlaySurface = Color(0xFF271B3D);

  // Text.
  static const Color textPrimary = Color(0xFFF8F5FF);
  static const Color textSecondary = Color(0xFFB9B0CA);
  static const Color textMuted = Color(0xFF8D849F);

  // Borders and interaction states.
  static const Color borderSubtle = Color(0x1FFFFFFF);
  static const Color borderStrong = Color(0x40D7C5FF);
  static const Color focusOutline = Color(0xFFB99AFF);
  static const Color disabled = Color(0xFF625A70);

  // Semantic status colours.
  static const Color success = Color(0xFF8FE3C0);
  static const Color warning = Color(0xFFFFC078);
  static const Color error = Color(0xFFFF718A);
  static const Color info = Color(0xFF83B9FF);

  // Feature accents.
  static const Color xpAccent = Color(0xFFD7C5FF);
  static const Color sessionAccent = success;
  static const Color focusAccent = Color(0xFFFFC78F);
  static const Color streakAccent = Color(0xFFFFA47D);

  // Compatibility names retained while screens migrate to semantic tokens.
  static const Color primary = brandPurple;
  static const Color primarySoft = brandLavender;
  static const Color muted = textSecondary;
  static const Color mint = success;

  static const LinearGradient brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [brandPurpleGlow, brandPurple, brandPurpleDeep],
  );

  static const LinearGradient focusCardGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF24153D),
      Color(0xFF171025),
      Color(0xFF100F1C),
    ],
  );

  static const LinearGradient horizonGradient = LinearGradient(
    colors: [brandPurple, brandLavender, success],
  );

  static ThemeData get dark {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: brandPurple,
      brightness: Brightness.dark,
      surface: surface,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme.copyWith(
        primary: brandPurple,
        onPrimary: Colors.white,
        primaryContainer: const Color(0xFF32166A),
        onPrimaryContainer: textPrimary,
        secondary: success,
        onSecondary: const Color(0xFF10271E),
        surface: surface,
        onSurface: textPrimary,
        onSurfaceVariant: textSecondary,
        outline: borderStrong,
        outlineVariant: borderSubtle,
        error: error,
        onError: const Color(0xFF2B0710),
      ),
      scaffoldBackgroundColor: background,
      splashFactory: InkSparkle.splashFactory,
      textTheme: ThemeData.dark().textTheme.apply(
        bodyColor: textPrimary,
        displayColor: textPrimary,
      ),
      iconTheme: const IconThemeData(color: textSecondary),
      dividerTheme: const DividerThemeData(
        color: borderSubtle,
        thickness: 1,
        space: 1,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: background,
        foregroundColor: textPrimary,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: borderSubtle),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: elevatedSurface,
        selectedColor: brandPurple.withOpacity(0.22),
        side: const BorderSide(color: borderSubtle),
        labelStyle: const TextStyle(
          color: textSecondary,
          fontWeight: FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: brandPurple,
          foregroundColor: Colors.white,
          disabledBackgroundColor: disabled,
          disabledForegroundColor: textMuted,
          textStyle: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 15,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: textPrimary,
          disabledForegroundColor: textMuted,
          side: const BorderSide(color: borderStrong),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 18),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        hintStyle: const TextStyle(color: textMuted),
        labelStyle: const TextStyle(color: textSecondary),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: borderSubtle),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: focusOutline, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: error),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: overlaySurface,
        contentTextStyle: const TextStyle(color: textPrimary),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
    );
  }
}
