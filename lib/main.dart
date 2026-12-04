import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'data/bible_repository.dart';
import 'settings.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const Center(child: CircularProgressIndicator(color: Colors.brown)));
  try {
    final repository = await BibleRepository.openBundled();
    final settings = Settings(await SharedPreferences.getInstance());
    runApp(GeckoBibleApp(repository: repository, settings: settings));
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
