import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/data/region.dart';
import 'package:gecko_bible/reader/display_sheet.dart';
import 'package:gecko_bible/settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_repository.dart';

void main() {
  late BibleRepository repository;
  setUpAll(() => repository = openTestRepository());
  tearDownAll(() => repository.close());
  tearDown(() => repository.inUk = false);

  Book coded(String code) {
    repository.inUk = false;
    return repository.books.firstWhere((book) => book.code == code);
  }

  test('any sign of the United Kingdom counts', () {
    bool uk({
      String network = '',
      String sim = '',
      String zone = 'America/Denver',
      String locale = 'US',
    }) => seemsInUk({
      'network': network,
      'sim': sim,
      'zone': zone,
      'locale': locale,
    });

    expect(uk(network: 'gb'), true);
    expect(uk(sim: 'gb', network: 'us'), true);
    expect(uk(zone: 'Europe/London'), true);
    expect(uk(network: 'je'), true);
    // A tablet with no network or SIM is judged by its language region too.
    expect(uk(locale: 'GB'), true);
    // British English on an American phone is not being in Britain.
    expect(uk(network: 'us', sim: 'us', locale: 'GB'), false);
    expect(uk(network: 'ie', sim: 'ie', zone: 'Europe/Dublin'), false);
    expect(uk(), false);
  });

  test('every held book is in the app under that code', () {
    final codes = {for (final book in repository.books) book.code};
    expect(codes.containsAll(ukHeldBooks), true);
    expect(repository.books, hasLength(181));
  });

  test('in the United Kingdom the held texts are nowhere to be had', () {
    final abraham = coded('TAB1');
    final john = const Passage(58, 3, 16);
    final words = repository.chapter(Passage(abraham.id, 1)).first.english;
    final phrase = words.split(' ').take(6).join(' ');
    expect(repository.search('"$phrase"'), isNotEmpty);
    expect(repository.translated(Translation.kjv, john), isNotEmpty);

    repository.inUk = true;

    expect(repository.books, hasLength(181 - ukHeldBooks.length));
    expect(repository.translations, [Translation.asv]);
    expect(repository.translated(Translation.kjv, john), isEmpty);
    expect(repository.translated(Translation.asv, john), isNotEmpty);
    for (final code in ukHeldBooks) {
      expect(repository.books.any((book) => book.code == code), false);
    }
    // A way in from a bookmark or a list shows why, not the text.
    final shown = repository.chapter(Passage(abraham.id, 1));
    expect(shown.single.english, ukNotice);
    expect(repository.verseText(Passage(abraham.id, 1, 1)), '');
    expect(repository.search('"$phrase"'), isEmpty);
    expect(repository.reference('${abraham.name} 1'), isNull);
    // Its name is still known, for the note or list that points there.
    expect(repository.book(abraham.id).name, abraham.name);
  });

  test('turning the page steps over a held book', () {
    final abraham = coded('TAB1');
    repository.inUk = true;
    final all = <int>[];
    Passage? page = const Passage(1, 1);
    while (page != null) {
      if (all.isEmpty || all.last != page.book) all.add(page.book);
      page = repository.adjacent(page, 1);
    }
    expect(all, [for (final book in repository.books) book.id]);
    // Also from inside one, as when the phone has just arrived.
    final next = repository.adjacent(Passage(abraham.id, 3), 1)!;
    expect(repository.isHeld(next.book), false);
    final before = repository.adjacent(Passage(abraham.id, 3), -1)!;
    expect(repository.isHeld(before.book), false);
  });

  testWidgets('the King James is not offered there, and the sheet says why', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'beside': 'kjv'});
    final settings = Settings(await SharedPreferences.getInstance());
    repository.inUk = true;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DisplaySheet(
            settings: settings,
            translations: repository.translations,
          ),
        ),
      ),
    );
    expect(find.widgetWithText(ChoiceChip, 'King James'), findsNothing);
    expect(
      find.widgetWithText(ChoiceChip, 'American Standard'),
      findsOneWidget,
    );
    expect(find.textContaining('United Kingdom'), findsOneWidget);
    expect(
      tester
          .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'None'))
          .selected,
      true,
    );
  });
}
