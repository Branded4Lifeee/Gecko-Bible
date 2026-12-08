import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/app.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/data/omitted_verses.dart';
import 'package:gecko_bible/data/user_data.dart';
import 'package:gecko_bible/reader/reader_screen.dart';
import 'package:gecko_bible/settings.dart';
import 'package:gecko_bible/ui/backdrop.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart';

import 'nav.dart';
import 'test_repository.dart';

void main() {
  late BibleRepository repository;
  setUpAll(() {
    Backdrop.animate = false;
    repository = openTestRepository();
  });
  tearDownAll(() => repository.close());
  tearDown(() => repository.inUk = false);

  int id(String code) => repository.books.firstWhere((b) => b.code == code).id;

  test(
    'the list is every verse the King James has and the main text skips',
    () {
      final listed = {
        for (final MapEntry(key: code, value: chapters)
            in omittedVerses.entries)
          for (final MapEntry(key: chapter, value: numbers) in chapters.entries)
            for (final number in numbers) (id(code), chapter, number),
      };
      final skipped = <(int, int, int)>{};
      for (final book in repository.books) {
        if (book.section != 'New Testament') continue;
        for (var chapter = 1; chapter <= book.chapters; chapter++) {
          final passage = Passage(book.id, chapter);
          final have = {
            for (final verse in repository.chapter(passage)) verse.number,
          };
          for (final number
              in repository.translated(Translation.kjv, passage).keys) {
            if (!have.contains(number)) skipped.add((book.id, chapter, number));
          }
        }
      }
      expect(listed, skipped);
      expect(listed, hasLength(16));
    },
  );

  test('each place has verses on both sides and a text to read', () {
    for (final (book, chapter, number) in [
      (id('MAT'), 17, 21),
      (id('MRK'), 9, 44),
      (id('MRK'), 9, 46),
      (id('JHN'), 5, 4),
      (id('ACT'), 8, 37),
      (id('ROM'), 16, 24),
    ]) {
      final numbers = [
        for (final verse in repository.chapter(Passage(book, chapter)))
          verse.number,
      ];
      expect(numbers, isNot(contains(number)));
      expect(numbers.any((n) => n < number), isTrue);
      expect(repository.omittedIn(book, chapter), contains(number));
      expect(
        repository.omittedText(Passage(book, chapter, number)),
        isNotNull,
        reason: '$chapter:$number',
      );
    }
    expect(repository.omittedIn(id('GEN'), 1), isEmpty);
    expect(repository.omittedIn(id('MAT'), 5), isEmpty);
  });

  test(
    'the King James is read where it is offered, Murdock where it is not',
    () {
      final passage = Passage(id('MAT'), 17, 21);
      final kjv = repository.omittedText(passage)!;
      expect(kjv.source, 'King James Version');
      expect(kjv.text, startsWith('Howbeit this kind goeth not out'));
      repository.inUk = true;
      final murdock = repository.omittedText(passage)!;
      expect(murdock.source, contains('Murdock'));
      expect(murdock.text, contains('this kind goeth not out'));
      // Every one of them can be read in the United Kingdom too.
      for (final MapEntry(key: code, value: chapters)
          in omittedVerses.entries) {
        for (final MapEntry(key: chapter, value: numbers) in chapters.entries) {
          for (final number in numbers) {
            expect(
              repository.omittedText(Passage(id(code), chapter, number)),
              isNotNull,
              reason: '$code $chapter:$number',
            );
          }
        }
      }
    },
  );

  testWidgets(
    'the reader says where a verse is skipped and shows it on a tap',
    (tester) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final settings = Settings(await SharedPreferences.getInstance());
      await tester.pumpWidget(
        GeckoBibleApp(
          repository: repository,
          settings: settings,
          userData: UserData(sqlite3.openInMemory()),
        ),
      );
      await tester.pumpAndSettle();
      await goTo(tester, 'Read');
      tester
          .state<ReaderScreenState>(find.byType(ReaderScreen))
          .open(Passage(id('MAT'), 17));
      await tester.pumpAndSettle();
      final note = find.textContaining('Verse 21 is not in the oldest');
      await tester.scrollUntilVisible(note, 300);
      expect(note, findsOneWidget);
      expect(find.textContaining('Howbeit this kind'), findsNothing);
      await tester.tap(note);
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Howbeit this kind', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('King James Version'), findsOneWidget);
    },
  );
}
