import 'package:flutter/material.dart';

import 'focusora_colors.dart';

abstract final class FocusOraTheme {
  static final ThemeData darkTheme = ThemeData.dark(useMaterial3: true).copyWith(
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
    ),
    textTheme: ThemeData.dark(useMaterial3: true).textTheme.apply(
      bodyColor: FocusOraColors.textPrimary,
      displayColor: FocusOraColors.textPrimary,
    ),
    cardTheme: CardThemeData(
      color: FocusOraColors.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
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
        minimumSize: const Size(0, 52),
        side: BorderSide(color: Colors.white.withAlpha(35)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: FocusOraColors.surfaceRaised,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
    ),
  );
}
