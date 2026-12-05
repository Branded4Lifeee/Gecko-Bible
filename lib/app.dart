import 'package:flutter/material.dart';

import 'data/bible_repository.dart';
import 'data/user_data.dart';
import 'device/device.dart';
import 'home_widgets/home_widgets.dart';
import 'settings.dart';
import 'shell.dart';
import 'theme.dart';
import 'update/updates.dart';

class GeckoBibleApp extends StatelessWidget {
  const GeckoBibleApp({
    super.key,
    required this.repository,
    required this.settings,
    required this.userData,
    this.updates,
    this.homeWidgets,
    this.device,
    this.showTour = false,
  });

  final BibleRepository repository;
  final Settings settings;
  final UserData userData;

  /// Null where the app should never look for updates, as in most tests.
  final Updates? updates;

  /// Null where there are no home screen widgets to keep up to date.
  final HomeWidgets? homeWidgets;

  /// Null where sharing, files and reminders are not to be had.
  final Device? device;

  /// Whether to walk a newcomer through the app, once.
  final bool showTour;

  @override
  Widget build(BuildContext context) {
    return DeviceScope(
      device: device,
      child: ListenableBuilder(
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
            paper: settings.appearance == Appearance.sepia ? sepiaPaper : null,
          ),
          darkTheme: appTheme(Brightness.dark),
          home: Shell(
            repository: repository,
            settings: settings,
            userData: userData,
            updates: updates,
            homeWidgets: homeWidgets,
            showTour: showTour,
          ),
        ),
      ),
    );
  }
}
