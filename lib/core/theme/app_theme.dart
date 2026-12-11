import 'package:flutter/material.dart';

/// Dark Charcoal + Metallic Gold + Neon Lime theme inspired by FC career cards.
abstract final class AppTheme {
  static const Color bgDark = Color(0xFF0B0E14);
  static const Color surface = Color(0xFF141923);
  static const Color surfaceElevated = Color(0xFF1B2230);
  static const Color gold = Color(0xFFD4AF37);
  static const Color goldBright = Color(0xFFF3D46B);
  static const Color neonLime = Color(0xFFB6FF3B);
  static const Color pitchGreen = Color(0xFF28A745);
  static const Color cyanAccent = Color(0xFF40C4FF);
  static const Color textPrimary = Color(0xFFF5F7FA);
  static const Color textMuted = Color(0xFF9AA4B2);

  static ThemeData buildTheme() {
    return ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: bgDark,
      colorScheme: const ColorScheme.dark(
        primary: gold,
        secondary: neonLime,
        surface: surface,
        onPrimary: Colors.black,
        onSecondary: Colors.black,
        onSurface: textPrimary,
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: Color(0x33D4AF37)),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: bgDark,
        foregroundColor: textPrimary,
        elevation: 0,
      ),
      useMaterial3: true,
    );
  }
}
