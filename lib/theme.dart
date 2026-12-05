import 'package:flutter/material.dart';

/// Every colour of the lapis and gold look. Change it here.
abstract final class Lapis {
  static const deep = Color(0xFF0B1330);
  static const raised = Color(0xFF15214A);
  static const high = Color(0xFF1E2D60);
  static const line = Color(0xFF33447D);
  static const gold = Color(0xFFE2B65C);
  static const ivory = Color(0xFFF4F0E4);
  static const mist = Color(0xFFB3BCD9);
}

/// The page colour of the sepia look.
const sepiaPaper = Color(0xFFF4ECD8);

ThemeData appTheme(Brightness brightness, {Color? paper}) {
  var scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF2B4A9B),
    brightness: brightness,
    surface: paper,
  );
  if (brightness == Brightness.dark) {
    scheme = scheme.copyWith(
      primary: Lapis.gold,
      onPrimary: Lapis.deep,
      secondaryContainer: Lapis.high,
      onSecondaryContainer: Lapis.gold,
      surface: Lapis.deep,
      onSurface: Lapis.ivory,
      onSurfaceVariant: Lapis.mist,
      surfaceContainerLow: Lapis.raised,
      surfaceContainer: Lapis.raised,
      surfaceContainerHigh: Lapis.high,
      outline: Lapis.line,
      outlineVariant: Lapis.line,
    );
  }
  return ThemeData(
    // Editors' brackets in some old texts that the other fonts lack.
    fontFamilyFallback: const ['GeckoMarks'],
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      scrolledUnderElevation: 0,
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {TargetPlatform.android: FadeForwardsPageTransitionsBuilder()},
    ),
  );
}
