import 'package:flutter/material.dart';

/// Brand colours: the navy of the original buttons and the tan of its
/// background gradient.
abstract final class CowSpotterColors {
  static const navy = Color(0xFF0C0E31);
  static const tan = Color(0xFFB6803A);
}

ThemeData cowSpotterTheme() {
  return ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: CowSpotterColors.navy,
      primary: CowSpotterColors.navy,
      tertiary: CowSpotterColors.tan,
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: CowSpotterColors.navy,
        foregroundColor: Colors.white,
      ),
    ),
  );
}
