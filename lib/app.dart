import 'package:flutter/material.dart';

import 'data/bible_repository.dart';
import 'data/user_data.dart';
import 'reader/reader_screen.dart';
import 'settings.dart';

class GeckoBibleApp extends StatelessWidget {
  const GeckoBibleApp({
    super.key,
    required this.repository,
    required this.settings,
    required this.userData,
  });

  final BibleRepository repository;
  final Settings settings;
  final UserData userData;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Gecko Bible',
        themeMode: switch (settings.appearance) {
          Appearance.system => ThemeMode.system,
          Appearance.dark => ThemeMode.dark,
          Appearance.light || Appearance.sepia => ThemeMode.light,
        },
        theme: _theme(
          Brightness.light,
          paper: settings.appearance == Appearance.sepia
              ? const Color(0xFFF4ECD8)
              : null,
        ),
        darkTheme: _theme(Brightness.dark),
        home: ReaderScreen(
          repository: repository,
          settings: settings,
          userData: userData,
        ),
      ),
    );
  }

  ThemeData _theme(Brightness brightness, {Color? paper}) {
    var scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF4C7A34),
      brightness: brightness,
      surface: paper,
    );
    if (brightness == Brightness.dark) {
      // The night manuscript look: deep ink, parchment text, gecko green.
      scheme = scheme.copyWith(
        primary: const Color(0xFFA6E36B),
        onPrimary: const Color(0xFF0E1513),
        secondaryContainer: const Color(0xFF24402E),
        onSecondaryContainer: const Color(0xFFD9F5C4),
        surface: const Color(0xFF0E1513),
        onSurface: const Color(0xFFECE6D6),
        onSurfaceVariant: const Color(0xFFA9B5AC),
        surfaceContainerLow: const Color(0xFF18241F),
        surfaceContainer: const Color(0xFF18241F),
        surfaceContainerHigh: const Color(0xFF1F2E27),
        outlineVariant: const Color(0xFF3B4C44),
      );
    }
    return ThemeData(
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        scrolledUnderElevation: 0,
      ),
    );
  }
}
