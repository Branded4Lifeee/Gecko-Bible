import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/offline/downloads.dart';
import 'package:gecko_bible/offline/offline_screen.dart';
import 'package:gecko_bible/settings.dart';
import 'package:gecko_bible/settings_scope.dart';
import 'package:gecko_bible/stories/picture_store.dart';
import 'package:gecko_bible/voice/voice_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_repository.dart';

void main() {
  late BibleRepository repository;
  setUpAll(() => repository = openTestRepository());
  tearDownAll(() => repository.close());

  Future<void> open(WidgetTester tester, String voice) async {
    final folder = Directory.systemTemp.createTempSync('offline');
    addTearDown(() => folder.deleteSync(recursive: true));
    SharedPreferences.setMockInitialValues({'voice': voice});
    final settings = Settings(await SharedPreferences.getInstance());
    Future<Uint8List?> fetch(
      Uri address, {
      int? from,
      int? length,
      void Function(int received, int? total)? onProgress,
    }) async => null;
    final downloads = Downloads(
      pictures: PictureStore(folder: () async => folder, fetch: fetch),
      voices: VoiceStore(folder: () async => folder, fetch: fetch),
    );
    await tester.pumpWidget(
      SettingsScope(
        settings: settings,
        child: MaterialApp(
          home: OfflineScreen(repository: repository, downloads: downloads),
        ),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump();
  }

  testWidgets('everything at once shows what it holds and its size', (
    tester,
  ) async {
    await open(tester, 'hays');
    expect(find.text('Everything at once'), findsOneWidget);
    expect(find.text('Story book pictures, about 52 MB'), findsOneWidget);
    expect(find.text('Art for the scriptures, about 21 MB'), findsOneWidget);
    expect(
      find.textContaining('Every book read by Barry Hays, about '),
      findsOneWidget,
    );
    expect(find.text('Download everything'), findsOneWidget);
    expect(
      find.textContaining(RegExp(r'Still to download: about [\d.]+ GB')),
      findsOneWidget,
    );
  });

  testWidgets('the phone voice needs nothing, so only pictures are left', (
    tester,
  ) async {
    await open(tester, 'phone');
    expect(
      find.text('Reading aloud with the phone voice, which needs nothing'),
      findsOneWidget,
    );
    expect(find.text('Still to download: about 73 MB.'), findsOneWidget);
  });
}
