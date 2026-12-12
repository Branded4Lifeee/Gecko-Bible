import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart';

import 'app.dart';
import 'app_info_screen.dart';
import 'data/bible_repository.dart';
import 'data/region.dart';
import 'data/user_data.dart';
import 'device/device.dart';
import 'home_widgets/home_widgets.dart';
import 'plans/group_plans.dart';
import 'settings.dart';
import 'stories/picture_store.dart';
import 'update/update_install.dart';
import 'update/updates.dart';
import 'i18n/i18n.dart';
import 'voice/audio.dart';
import 'voice/voice_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const Center(child: CircularProgressIndicator(color: Colors.brown)));
  try {
    final repository = await BibleRepository.openBundled();
    final device = Platform.isAndroid ? const Device() : null;
    if (device != null) repository.inUk = await phoneSeemsInUk(device);
    final preferences = await SharedPreferences.getInstance();
    final settings = Settings(preferences);
    await Menus.use(settings.language);
    connectGroups(settings);
    final directory = await getApplicationSupportDirectory();
    final userData = UserData(sqlite3.open('${directory.path}/user.db'));
    runApp(
      GeckoBibleApp(
        repository: repository,
        settings: settings,
        userData: userData,
        showTour: true,
        device: device,
        // Downloaded readings stay until removed, unlike the temporary folder.
        voiceStore: Platform.isAndroid
            ? VoiceStore(folder: getApplicationSupportDirectory)
            : null,
        audio: Platform.isAndroid ? AndroidAudio() : null,
        // What is already downloaded is learned as the app opens.
        pictureStore: Platform.isAndroid
            ? (PictureStore(folder: getApplicationSupportDirectory)..scan())
            : null,
        homeWidgets: Platform.isAndroid
            ? HomeWidgets(repository, settings, userData: userData)
            : null,
        // Published builds are for Android only.
        updates: Platform.isAndroid
            ? Updates(
                preferences,
                installed: appVersion,
                installedBuild: appBuild,
                installer: UpdateInstall(
                  folder: getTemporaryDirectory,
                  installer: AndroidInstaller(),
                ),
              )
            : null,
      ),
    );
  } catch (error) {
    runApp(
      MaterialApp(
        home: Scaffold(
          body: Center(child: Text('Could not open the Bible text.\n$error')),
        ),
      ),
    );
  }
}
