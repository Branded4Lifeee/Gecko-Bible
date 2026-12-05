import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/data/user_data.dart';
import 'package:gecko_bible/search_screen.dart';
import 'package:sqlite3/sqlite3.dart';

import 'test_repository.dart';

void main() {
  late BibleRepository repository;
  setUpAll(() => repository = openTestRepository());
  tearDownAll(() => repository.close());

  Future<void> pump(WidgetTester tester, [UserData? userData]) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: SearchScreen(
          repository: repository,
          userData: userData ?? UserData(sqlite3.openInMemory()),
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
    expect(find.text('PEOPLE AND PLACES'), findsOneWidget);
    expect(find.text('DICTIONARY'), findsOneWidget);
    expect(find.textContaining(RegExp(r'^\d+ VERSES$')), findsOneWidget);
  });

  testWidgets('a feeling brings up its passages', (tester) async {
    await pump(tester);
    await type(tester, 'anxious');
    expect(find.text('IF YOU FEEL ANXIOUS'), findsOneWidget);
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
    expect(find.text('TOLD SIDE BY SIDE'), findsOneWidget);
    expect(find.text('YOUR NOTES'), findsOneWidget);
    await type(tester, 'Enoch');
    expect(find.widgetWithText(ActionChip, '1 Enoch'), findsOneWidget);
    expect(find.text('TOLD SIDE BY SIDE'), findsNothing);
  });
}
