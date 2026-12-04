import 'package:flutter/material.dart';

import 'data/bible_repository.dart';
import 'data/user_data.dart';
import 'settings.dart';
import 'shell.dart';
import 'theme.dart';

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
        theme: appTheme(
          Brightness.light,
          paper: settings.appearance == Appearance.sepia
              ? const Color(0xFFF4ECD8)
              : null,
        ),
        darkTheme: appTheme(Brightness.dark),
        home: Shell(
          repository: repository,
          settings: settings,
          userData: userData,
        ),
      ),
    );
  }
}
