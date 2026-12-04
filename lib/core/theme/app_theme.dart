import 'package:flutter/material.dart';

/// Single source of truth for FocusOra's brand, typography and semantic colours.
class AppTheme {
  AppTheme._();

  static const Color brandPurple = Color(0xFF7024FA);
  static const Color brandPurpleDeep = Color(0xFF4D13C7);
  static const Color brandPurpleGlow = Color(0xFF934BFF);
  static const Color brandLavender = Color(0xFFD7C5FF);
  static const Color background = Color(0xFF090611);
  static const Color surface = Color(0xFF130E20);
  static const Color elevatedSurface = Color(0xFF1D1530);
  static const Color overlaySurface = Color(0xFF271B3D);
  static const Color textPrimary = Color(0xFFF8F5FF);
  static const Color textSecondary = Color(0xFFB9B0CA);
  static const Color textMuted = Color(0xFF8D849F);
  static const Color borderSubtle = Color(0x1FFFFFFF);
  static const Color borderStrong = Color(0x40D7C5FF);
  static const Color focusOutline = Color(0xFFB99AFF);
  static const Color disabled = Color(0xFF625A70);
  static const Color success = Color(0xFF8FE3C0);
  static const Color warning = Color(0xFFFFC078);
  static const Color error = Color(0xFFFF718A);
  static const Color info = Color(0xFF83B9FF);
  static const Color xpAccent = Color(0xFFD7C5FF);
  static const Color sessionAccent = success;
  static const Color focusAccent = Color(0xFFFFC78F);
  static const Color streakAccent = Color(0xFFFFA47D);

  // Compatibility names retained while screens migrate to semantic tokens.
  static const Color primary = brandPurple;
  static const Color primarySoft = brandLavender;
  static const Color muted = textSecondary;
  static const Color mint = success;

  // Typography — Manrope Balanced v1.0.
  static const String fontFamily = 'Manrope';

  static TextStyle _manrope({
    required double size,
    required FontWeight weight,
    double height = 1.25,
    double letterSpacing = 0,
  }) => TextStyle(
        fontFamily: fontFamily,
        fontSize: size,
        fontWeight: weight,
        height: height,
        letterSpacing: letterSpacing,
        fontVariations: [FontVariation('wght', (weight.index + 1) * 100.0)],
      );

  static TextTheme get typography => TextTheme(
        displayLarge: _manrope(size: 32, weight: FontWeight.w700, height: 1.18, letterSpacing: -0.7),
        displayMedium: _manrope(size: 28, weight: FontWeight.w700, height: 1.2, letterSpacing: -0.5),
        displaySmall: _manrope(size: 24, weight: FontWeight.w600, height: 1.22, letterSpacing: -0.3),
        headlineLarge: _manrope(size: 24, weight: FontWeight.w700, height: 1.22, letterSpacing: -0.35),
        headlineMedium: _manrope(size: 22, weight: FontWeight.w700, height: 1.25, letterSpacing: -0.25),
        headlineSmall: _manrope(size: 20, weight: FontWeight.w600, height: 1.25),
        titleLarge: _manrope(size: 20, weight: FontWeight.w600, height: 1.3),
        titleMedium: _manrope(size: 18, weight: FontWeight.w600, height: 1.3),
        titleSmall: _manrope(size: 16, weight: FontWeight.w600, height: 1.3),
        bodyLarge: _manrope(size: 16, weight: FontWeight.w400, height: 1.5),
        bodyMedium: _manrope(size: 14, weight: FontWeight.w400, height: 1.45),
        bodySmall: _manrope(size: 12, weight: FontWeight.w400, height: 1.4),
        labelLarge: _manrope(size: 14, weight: FontWeight.w600, height: 1.2),
        labelMedium: _manrope(size: 12, weight: FontWeight.w500, height: 1.2, letterSpacing: 0.15),
        labelSmall: _manrope(size: 11, weight: FontWeight.w500, height: 1.2, letterSpacing: 0.2),
      );

  static const LinearGradient brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [brandPurpleGlow, brandPurple, brandPurpleDeep],
  );
  static const LinearGradient focusCardGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF24153D), Color(0xFF171025), Color(0xFF100F1C)],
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
      fontFamily: fontFamily,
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
      textTheme: typography.apply(bodyColor: textPrimary, displayColor: textPrimary),
      primaryTextTheme: typography.apply(bodyColor: Colors.white, displayColor: Colors.white),
      iconTheme: const IconThemeData(color: textSecondary),
      dividerTheme: const DividerThemeData(color: borderSubtle, thickness: 1, space: 1),
      appBarTheme: const AppBarTheme(
        backgroundColor: background,
        foregroundColor: textPrimary,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: TextStyle(fontFamily: fontFamily, fontSize: 20, fontWeight: FontWeight.w600, color: textPrimary),
      ),
      cardTheme: CardThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: borderSubtle)),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: elevatedSurface,
        selectedColor: brandPurple.withOpacity(0.22),
        side: const BorderSide(color: borderSubtle),
        labelStyle: const TextStyle(fontFamily: fontFamily, color: textSecondary, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: brandPurple,
          foregroundColor: Colors.white,
          disabledBackgroundColor: disabled,
          disabledForegroundColor: textMuted,
          textStyle: const TextStyle(fontFamily: fontFamily, fontWeight: FontWeight.w600, fontSize: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: textPrimary,
          disabledForegroundColor: textMuted,
          textStyle: const TextStyle(fontFamily: fontFamily, fontWeight: FontWeight.w600, fontSize: 14),
          side: const BorderSide(color: borderStrong),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 18),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        hintStyle: const TextStyle(fontFamily: fontFamily, color: textMuted, fontWeight: FontWeight.w400, fontSize: 14),
        labelStyle: const TextStyle(fontFamily: fontFamily, color: textSecondary, fontWeight: FontWeight.w500, fontSize: 13),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: borderSubtle)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: focusOutline, width: 1.5)),
        errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: error)),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: overlaySurface,
        contentTextStyle: const TextStyle(fontFamily: fontFamily, color: textPrimary, fontWeight: FontWeight.w500),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }
}
