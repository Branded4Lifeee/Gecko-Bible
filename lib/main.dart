import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart';

import 'app.dart';
import 'data/bible_repository.dart';
import 'data/user_data.dart';
import 'settings.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const Center(child: CircularProgressIndicator(color: Colors.brown)));
  try {
    final repository = await BibleRepository.openBundled();
    final settings = Settings(await SharedPreferences.getInstance());
    final directory = await getApplicationSupportDirectory();
    final userData = UserData(sqlite3.open('${directory.path}/user.db'));
    runApp(
      GeckoBibleApp(
        repository: repository,
        settings: settings,
        userData: userData,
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
