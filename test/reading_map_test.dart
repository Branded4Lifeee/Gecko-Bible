import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/data/user_data.dart';
import 'package:gecko_bible/mine/reading_map_screen.dart';
import 'package:gecko_bible/settings.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart';

import 'test_repository.dart';

void main() {
  late BibleRepository repository;

  setUpAll(() => repository = openTestRepository());
  tearDownAll(() => repository.close());

  Book book(String code) => repository.books.firstWhere((b) => b.code == code);

  test('commas separate the thousands', () {
    expect(withCommas(0), '0');
    expect(withCommas(999), '999');
    expect(withCommas(1189), '1,189');
    expect(withCommas(1234567), '1,234,567');
  });

  test('chapters are counted by book', () {
    final genesis = book('GEN');
    final seen = {(genesis.id, 1), (genesis.id, 2), (book('JHN').id, 3)};
    final one = readCount([genesis], seen);
    expect(one.read, 2);
    expect(one.total, genesis.chapters);
    final both = readCount([genesis, book('JHN')], seen);
    expect(both.read, 3);
    expect(both.total, genesis.chapters + book('JHN').chapters);
    expect(readCount(const [], seen).total, 0);
  });

  test('the 66 books have 1,189 chapters and the library has more', () {
    final canon = repository.books.where((b) => b.inCanon(Canon.protestant));
    expect(readCount(canon, {}).total, 1189);
    expect(readCount(repository.books, {}).total, greaterThan(1189));
  });

  Future<(Settings, UserData)> setUp(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final settings = Settings(await SharedPreferences.getInstance());
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    return (settings, UserData(sqlite3.openInMemory()));
  }

  testWidgets('chapters that were read are counted and squares open them', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final (settings, userData) = await setUp(tester);
    final genesis = book('GEN');
    userData.markRead(genesis.id, 1);
    userData.markRead(genesis.id, 2);
    Passage? went;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async =>
                  went = await Navigator.of(context).push<Passage>(
                    MaterialPageRoute(
                      builder: (_) => ReadingMapScreen(
                        repository: repository,
                        settings: settings,
                        userData: userData,
                      ),
                    ),
                  ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Your Bible at a glance'), findsWidgets);
    expect(find.textContaining('2 of 1,189 chapters read'), findsOneWidget);
    expect(find.text('2 of 50'), findsOneWidget);
    expect(find.bySemanticsLabel('Genesis 1, read'), findsOneWidget);
    expect(find.bySemanticsLabel('Genesis 3, not read yet'), findsOneWidget);

    // Reading another chapter lights its square and changes the count.
    userData.markRead(genesis.id, 3);
    await tester.pumpAndSettle();
    expect(find.text('3 of 50'), findsOneWidget);
    expect(find.bySemanticsLabel('Genesis 3, read'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Genesis 7, not read yet'));
    await tester.pumpAndSettle();
    expect(went?.book, genesis.id);
    expect(went?.chapter, 7);
    handle.dispose();
  });

  testWidgets('the other books can be shown too', (tester) async {
    final (settings, userData) = await setUp(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: ReadingMapScreen(
          repository: repository,
          settings: settings,
          userData: userData,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('A chapter lights up here'), findsOneWidget);
    expect(find.textContaining('of 1,189 chapters read'), findsOneWidget);
    await tester.tap(find.text('Every book'));
    await tester.pumpAndSettle();
    expect(find.textContaining('of 1,189 chapters read'), findsNothing);
    expect(find.textContaining('chapters read'), findsOneWidget);
  });
}
