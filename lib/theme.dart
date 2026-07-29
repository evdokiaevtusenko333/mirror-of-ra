import 'package:flutter/material.dart';

/// CASINO_GOLD preset, palette overridden for the Ancient-Egypt brief.
/// The preset [name] stays CASINO_GOLD per pipeline rule #11b.
class AppTheme {
  static const String name = 'CASINO_GOLD';

  // Backgrounds
  static const Color bgDeep = Color(0xFF3D2B1F); // dark stone
  static const Color bgDeeper = Color(0xFF1F150E); // loader stone (darker)
  static const Color bgMid = Color(0xFF241811); // panels

  // Surfaces
  static const Color stone = Color(0xFF2A1D12);

  // Accents
  static const Color sun = Color(0xFFFFD60A); // sun ray (primary)
  static const Color gold = Color(0xFFD9A441); // sand / gold (secondary)
  static const Color turquoise = Color(0xFF2A9D8F); // linked mirrors / gates
  static const Color lapis = Color(0xFF264653); // cool engraving
  static const Color danger = Color(0xFF9D0208); // cursed / errors / lose

  // Text
  static const Color textPrimary = Color(0xFFFFF3B0); // warm cream
  static const Color textSecondary = Color(0xFFD9A441);

  static ThemeData build() {
    final scheme = ColorScheme.fromSeed(
      seedColor: gold,
      brightness: Brightness.dark,
    ).copyWith(
      primary: sun,
      secondary: gold,
      surface: stone,
      error: danger,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: bgDeep,
      fontFamily: 'Roboto',
      textTheme: const TextTheme(
        displayLarge: TextStyle(
          fontSize: 34,
          fontWeight: FontWeight.w900,
          letterSpacing: 3,
          color: textPrimary,
        ),
        headlineMedium: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.w800,
          color: textPrimary,
        ),
        bodyLarge: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w500,
          color: textPrimary,
        ),
        bodySmall: TextStyle(
          fontSize: 12,
          letterSpacing: 2,
          fontWeight: FontWeight.w600,
          color: textSecondary,
        ),
      ),
    );
  }

  /// Warm gold gradient used on primary CTAs and the sun charge bar.
  static const LinearGradient goldGradient = LinearGradient(
    colors: [gold, sun],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );
}
