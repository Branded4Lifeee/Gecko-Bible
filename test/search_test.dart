import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/data/meaning.dart';
import 'package:gecko_bible/data/user_data.dart';
import 'package:gecko_bible/search_screen.dart';
import 'package:sqlite3/sqlite3.dart';

import 'test_repository.dart';

void main() {
  late BibleRepository repository;
  late MeaningIndex? meaning;
  setUpAll(() async {
    repository = openTestRepository();
    meaning = await MeaningIndex.load(
      (path) async => ByteData.sublistView(File(path).readAsBytesSync()),
    );
  });
  tearDownAll(() => repository.close());

  Future<void> pump(
    WidgetTester tester, [
    UserData? userData,
    Future<MeaningIndex?> Function()? find,
  ]) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: SearchScreen(
          repository: repository,
          userData: userData ?? UserData(sqlite3.openInMemory()),
          meaning: find ?? () async => meaning,
        ),
      ),
    );
  }

  Future<void> type(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    // The verses are searched once the typing stops.
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
  }

  testWidgets('one query finds places, dictionary entries and verses', (
    tester,
  ) async {
    await pump(tester);
    await type(tester, 'Bethlehem');
    expect(find.text('People and places'), findsOneWidget);
    expect(find.text('Dictionary'), findsOneWidget);
    expect(find.textContaining(RegExp(r'^\d+ verses$')), findsOneWidget);
  });

  testWidgets('a feeling brings up its passages', (tester) async {
    await pump(tester);
    await type(tester, 'anxious');
    expect(find.text('If you feel anxious'), findsOneWidget);
    expect(find.text('Philippians 4:6'), findsWidgets);
  });

  testWidgets('words suggesting danger bring up help', (tester) async {
    await pump(tester);
    await type(tester, 'I want to die');
    expect(find.textContaining('please reach a person'), findsOneWidget);
  });

  testWidgets('books, parallel stories and notes are found', (tester) async {
    final userData = UserData(sqlite3.openInMemory())
      ..save(const Passage(1, 1, 1), const Mark(note: 'ask about baptism'));
    await pump(tester, userData);
    await type(tester, 'baptism');
    expect(find.text('Told side by side'), findsOneWidget);
    expect(find.text('Your notes'), findsOneWidget);
    await type(tester, 'Enoch');
    expect(find.widgetWithText(ActionChip, '1 Enoch'), findsOneWidget);
    expect(find.text('Told side by side'), findsNothing);
  });

  testWidgets('what is on a person\'s mind finds verses close in meaning', (
    tester,
  ) async {
    await pump(tester);
    await type(tester, 'I am afraid about tomorrow');
    expect(find.text('Close in meaning'), findsOneWidget);
    expect(find.text('Matthew 6:34'), findsOneWidget);
    // A tap goes to the verse.
    await tester.tap(find.text('Matthew 6:34'));
    await tester.pumpAndSettle();
  });

  testWidgets(
    'a verse that has the words is listed once, not again by meaning',
    (tester) async {
      await pump(tester);
      await type(tester, 'Jesus wept');
      expect(find.text('John 11:35'), findsOneWidget);
    },
  );

  testWidgets('books are suggested by what their introductions say', (
    tester,
  ) async {
    await pump(tester);
    await type(tester, 'wise sayings for daily life');
    expect(find.text('Books close in meaning'), findsOneWidget);
    expect(find.widgetWithText(ActionChip, 'Proverbs'), findsOneWidget);
    await type(tester, 'asdfgh qwerty zxcv');
    expect(find.text('Books close in meaning'), findsNothing);
  });

  testWidgets('people, places and dictionary entries are found by meaning', (
    tester,
  ) async {
    await pump(tester);
    await type(tester, 'the king who built the temple');
    // The first search works the entries out, which takes a few moments.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('Names and entries close in meaning'), findsOneWidget);
    await type(tester, 'asdfgh qwerty zxcv');
    await tester.pumpAndSettle();
    expect(find.text('Names and entries close in meaning'), findsNothing);
  });

  testWidgets('words that mean nothing here find nothing by meaning', (
    tester,
  ) async {
    await pump(tester);
    await type(tester, 'asdfgh qwerty zxcv');
    expect(find.text('Close in meaning'), findsNothing);
  });

  testWidgets(
    'a phrase in quotes and a reference are not looked up by meaning',
    (tester) async {
      await pump(tester);
      await type(tester, '"in the beginning"');
      expect(find.text('Close in meaning'), findsNothing);
      await type(tester, 'John 3:16');
      expect(find.text('Close in meaning'), findsNothing);
    },
  );

  testWidgets('the shelf chosen limits what is found by meaning', (
    tester,
  ) async {
    await pump(tester);
    await type(tester, 'how to pray');
    expect(find.text('Close in meaning'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Old Testament'));
    await tester.pumpAndSettle();
    // Every reference listed under it is in the Old Testament.
    final old = {
      for (final book in repository.books)
        if (book.section == 'Old Testament') book.name,
    };
    final shown = tester
        .widgetList<ListTile>(find.byType(ListTile))
        .map((tile) => tile.title)
        .whereType<Text>()
        .map((text) => text.data ?? '')
        .where((name) => RegExp(r'^[\w ]+ \d+:\d+$').hasMatch(name))
        .toList();
    expect(shown, isNotEmpty);
    expect(
      shown.every(
        (name) => old.contains(name.replaceFirst(RegExp(r' \d+:\d+$'), '')),
      ),
      isTrue,
      reason: shown.join(', '),
    );
  });

  testWidgets('where the file cannot be read, search still works', (
    tester,
  ) async {
    await pump(tester, null, () async => null);
    await type(tester, 'anxious');
    expect(find.text('If you feel anxious'), findsOneWidget);
    expect(find.text('Close in meaning'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
