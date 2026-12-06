import 'package:flutter/material.dart';

/// Every colour of the lapis and gold look. Change it here.
abstract final class Lapis {
  /// The page behind everything.
  static const deep = Color(0xFF090E22);

  /// The bar along the foot.
  static const bar = Color(0xFF070C1D);
  static const raised = Color(0xFF111936);
  static const high = Color(0xFF1B2550);
  static const line = Color(0xFF28325A);
  static const gold = Color(0xFFE2B65C);
  static const ivory = Color(0xFFF4F0E4);
  static const mist = Color(0xFFA7B1D3);
}

/// The page colour of the sepia look.
const sepiaPaper = Color(0xFFF4ECD8);

/// The font of headings and of scripture.
const serif = 'Spectral';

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
      surfaceContainerLowest: Lapis.bar,
      surfaceContainerLow: Lapis.raised,
      surfaceContainer: Lapis.raised,
      surfaceContainerHigh: Lapis.high,
      outline: const Color(0xFF4A578A),
      outlineVariant: Lapis.line,
    );
  } else {
    scheme = scheme.copyWith(
      primary: const Color(0xFF24398A),
      surface: paper ?? const Color(0xFFFBF9F4),
      onSurface: const Color(0xFF161B30),
      onSurfaceVariant: const Color(0xFF565D78),
      surfaceContainerLowest: paper ?? const Color(0xFFF3F0E8),
      surfaceContainerLow: paper == null
          ? const Color(0xFFF3F0E8)
          : const Color(0xFFEDE3CB),
      outlineVariant: paper == null
          ? const Color(0xFFDCD7C9)
          : const Color(0xFFD6C9A8),
    );
  }

  TextStyle heading(double size, [FontWeight weight = FontWeight.w600]) =>
      TextStyle(
        fontFamily: serif,
        fontFamilyFallback: const ['GeckoMarks'],
        fontSize: size,
        fontWeight: weight,
        height: 1.2,
        color: scheme.onSurface,
      );

  final hairline = BorderSide(color: scheme.outlineVariant, width: 0.8);
  final base = ThemeData(brightness: brightness, colorScheme: scheme);

  return ThemeData(
    // Editors' brackets in some old texts that the other fonts lack.
    fontFamilyFallback: const ['GeckoMarks'],
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    textTheme: base.textTheme.copyWith(
      displaySmall: heading(40),
      headlineLarge: heading(36),
      headlineMedium: heading(30),
      headlineSmall: heading(25),
      titleLarge: heading(21),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      titleTextStyle: heading(20),
    ),
    listTileTheme: ListTileThemeData(
      titleTextStyle: heading(18, FontWeight.w400),
      subtitleTextStyle: base.textTheme.bodyMedium?.copyWith(
        fontSize: 13.5,
        height: 1.35,
        color: scheme.onSurfaceVariant,
      ),
      iconColor: scheme.primary,
    ),
    dividerTheme: DividerThemeData(
      color: scheme.outlineVariant,
      thickness: 0.8,
      space: 1,
    ),
    chipTheme: ChipThemeData(
      backgroundColor: Colors.transparent,
      side: hairline,
      shape: const StadiumBorder(),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: scheme.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: scheme.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: heading(22),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      linearMinHeight: 2,
      linearTrackColor: scheme.outlineVariant,
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {TargetPlatform.android: FadeForwardsPageTransitionsBuilder()},
    ),
  );
}
