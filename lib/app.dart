import 'package:flutter/material.dart';

import 'art/art_image.dart';
import 'data/bible_repository.dart';
import 'data/user_data.dart';
import 'device/device.dart';
import 'home_widgets/home_widgets.dart';
import 'settings.dart';
import 'settings_scope.dart';
import 'shell.dart';
import 'stories/picture_store.dart';
import 'theme.dart';
import 'ui/wood_grain.dart';
import 'update/updates.dart';
import 'voice/audio.dart';
import 'voice/speech.dart';
import 'voice/voice_store.dart';

class GeckoBibleApp extends StatelessWidget {
  const GeckoBibleApp({
    super.key,
    required this.repository,
    required this.settings,
    required this.userData,
    this.updates,
    this.homeWidgets,
    this.device,
    this.speech,
    this.voiceStore,
    this.audio,
    this.pictureStore,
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

  /// The phone's voice, unless a test stands in for it.
  final Speech? speech;

  /// Null where no voices can be downloaded and played, as in most tests.
  final VoiceStore? voiceStore;
  final AudioOut? audio;

  /// Null where no pictures can be downloaded.
  final PictureStore? pictureStore;

  /// Whether to walk a newcomer through the app, once.
  final bool showTour;

  @override
  Widget build(BuildContext context) {
    return DeviceScope(
      device: device,
      child: ListenableBuilder(
        listenable: settings,
        builder: (context, _) => MaterialApp(
          // Above every page, so that art anywhere finds its downloads.
          builder: (context, child) => SettingsScope(
            settings: settings,
            child: Pictures(
              store: pictureStore,
              child: WoodGrain(
                on: settings.appearance == Appearance.woodsy,
                child: child!,
              ),
            ),
          ),
          debugShowCheckedModeBanner: false,
          title: 'Branded 4 Life Study Bible',
          themeMode: switch (settings.appearance) {
            Appearance.system => ThemeMode.system,
            Appearance.dark || Appearance.woodsy => ThemeMode.dark,
            Appearance.light || Appearance.sepia => ThemeMode.light,
          },
          theme: appTheme(
            Brightness.light,
            paper: settings.appearance == Appearance.sepia ? sepiaPaper : null,
          ),
          darkTheme: appTheme(
            Brightness.dark,
            woodsy: settings.appearance == Appearance.woodsy,
          ),
          home: Shell(
            repository: repository,
            settings: settings,
            userData: userData,
            updates: updates,
            homeWidgets: homeWidgets,
            speech: speech,
            voiceStore: voiceStore,
            audio: audio,
            pictureStore: pictureStore,
            showTour: showTour,
          ),
        ),
      ),
    );
  }
}
