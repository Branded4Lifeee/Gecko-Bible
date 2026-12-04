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
    final scheme = ColorScheme.fromSeed(
      seedColor: Colors.brown,
      brightness: brightness,
      surface: paper,
    );
    return ThemeData(colorScheme: scheme, scaffoldBackgroundColor: paper);
  }
}
