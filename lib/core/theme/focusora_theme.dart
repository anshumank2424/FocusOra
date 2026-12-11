import 'package:flutter/material.dart';

import 'focusora_colors.dart';

/// Shared visual system for every FocusOra screen.
///
/// Keep contrast high, surfaces quiet and primary violet reserved for focus
/// actions. Screen-specific styling should build on these defaults rather
/// than introducing unrelated colours or corner radii.
abstract final class FocusOraTheme {
  static final TextTheme _textTheme =
      ThemeData.dark(useMaterial3: true).textTheme.apply(
            fontFamily: 'Inter',
            bodyColor: FocusOraColors.textPrimary,
            displayColor: FocusOraColors.textPrimary,
          );

  static final ThemeData darkTheme =
      ThemeData.dark(useMaterial3: true).copyWith(
    fontFamily: 'Inter',
    brightness: Brightness.dark,
    colorScheme: ColorScheme.fromSeed(
      seedColor: FocusOraColors.primary,
      brightness: Brightness.dark,
    ).copyWith(
      primary: FocusOraColors.primary,
      secondary: FocusOraColors.secondary,
      tertiary: FocusOraColors.accent,
      surface: FocusOraColors.surface,
      onSurface: FocusOraColors.textPrimary,
    ),
    scaffoldBackgroundColor: FocusOraColors.background,
    appBarTheme: const AppBarTheme(
      backgroundColor: FocusOraColors.background,
      foregroundColor: FocusOraColors.textPrimary,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: FocusOraColors.textPrimary,
        fontSize: 18,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.35,
      ),
    ),
    textTheme: _textTheme.copyWith(
      headlineLarge: _textTheme.headlineLarge?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -1.0,
      ),
      headlineMedium: _textTheme.headlineMedium?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -0.7,
      ),
      headlineSmall: _textTheme.headlineSmall?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -0.45,
      ),
      titleLarge: _textTheme.titleLarge?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -0.25,
      ),
      titleMedium: _textTheme.titleMedium?.copyWith(
        fontWeight: FontWeight.w700,
      ),
      bodyLarge: _textTheme.bodyLarge?.copyWith(height: 1.45),
      bodyMedium: _textTheme.bodyMedium?.copyWith(height: 1.45),
      bodySmall: _textTheme.bodySmall?.copyWith(
        color: FocusOraColors.textSecondary,
        height: 1.4,
      ),
    ),
    dividerTheme: DividerThemeData(
      color: Colors.white.withAlpha(18),
      thickness: 1,
      space: 1,
    ),
    cardTheme: CardThemeData(
      color: FocusOraColors.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: Colors.white.withAlpha(18)),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: FocusOraColors.primary,
        foregroundColor: Colors.white,
        minimumSize: const Size(0, 54),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: FocusOraColors.textPrimary,
        minimumSize: const Size(0, 50),
        side: BorderSide(color: Colors.white.withAlpha(35)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: FocusOraColors.secondary,
        textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: FocusOraColors.textSecondary,
        minimumSize: const Size(44, 44),
        tapTargetSize: MaterialTapTargetSize.padded,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: FocusOraColors.surfaceRaised,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      hintStyle: const TextStyle(color: FocusOraColors.textSecondary),
      labelStyle: const TextStyle(color: FocusOraColors.textSecondary),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: Colors.white.withAlpha(20)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: FocusOraColors.secondary, width: 1.3),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: FocusOraColors.accent),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: FocusOraColors.accent, width: 1.3),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: FocusOraColors.surfaceHighest,
      contentTextStyle: const TextStyle(
        color: FocusOraColors.textPrimary,
        fontSize: 13,
        height: 1.35,
      ),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: FocusOraColors.secondary,
      circularTrackColor: FocusOraColors.surfaceHighest,
      linearTrackColor: FocusOraColors.surfaceHighest,
      linearMinHeight: 5,
    ),
  );
}
