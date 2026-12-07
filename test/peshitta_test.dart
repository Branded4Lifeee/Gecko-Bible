import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/data/peshitta.dart';
import 'package:gecko_bible/study/aramaic_screen.dart';
import 'package:gecko_bible/study/peshitta_screen.dart';

import 'test_repository.dart';

void main() {
  late BibleRepository repository;
  setUpAll(() => repository = openTestRepository());
  tearDownAll(() => repository.close());

  int id(String name) =>
      repository.books.firstWhere((book) => book.name == name).id;

  group('the data', () {
    test('has Syriac for all 27 New Testament books and no other book', () {
      final nt = [
        for (final book in repository.books)
          if (book.section == 'New Testament') book.id,
      ];
      expect(nt, hasLength(27));
      expect(repository.peshitta.books, nt.toSet());
    });

    test('opens with John 1:1 in Syriac and in Murdock', () {
      final first = repository.peshitta.chapter(id('John'), 1).first;
      expect(first.number, 1);
      expect(first.syriac, startsWith('ܒܪܫܝܬ ܐܝܬܘܗܝ ܗܘܐ ܡܠܬܐ'));
      expect(first.english, startsWith('In the beginning, was the Word'));
    });

    test('has only Syriac letters, and numbers its verses like the app', () {
      final syriac = RegExp('^[܀-ݏ ]+\$');
      var mismatches = 0;
      for (final book in repository.books) {
        if (book.section != 'New Testament') continue;
        for (var chapter = 1; chapter <= book.chapters; chapter++) {
          final verses = repository.peshitta.chapter(book.id, chapter);
          expect(verses, isNotEmpty, reason: '${book.name} $chapter');
          for (final verse in verses) {
            expect(
              verse.syriac,
              matches(syriac),
              reason: '${book.name} $chapter:${verse.number}',
            );
          }
          final app = repository
              .chapter(Passage(book.id, chapter))
              .map((verse) => verse.label)
              .toSet();
          for (final verse in verses) {
            if (!app.contains('${verse.number}')) mismatches++;
          }
        }
      }
      // A handful of verses are numbered differently in the WEB's text.
      expect(mismatches, lessThan(40));
    });

    test('mends the places where the source was wrong', () {
      // Hebrews 6:20 to 10:37 had a Latin V where a Syriac mem belongs.
      for (final verse in repository.peshitta.chapter(id('Hebrews'), 7)) {
        expect(verse.syriac, isNot(contains('V')));
      }
      // Mark 9:50 had been run into verse 49.
      final mark = repository.peshitta.chapter(id('Mark'), 9);
      expect(mark.last.number, 50);
      expect(mark.last.syriac, startsWith('ܫܦܝܪܐ ܗܝ ܡܠܚܐ'));
      expect(mark[mark.length - 2].syriac, isNot(contains('50')));
    });

    test('says where Murdock has no verse of its own', () {
      final verses = repository.peshitta.chapter(id('Matthew'), 26);
      expect(verses.firstWhere((verse) => verse.number == 30).english, isNull);
      expect(
        verses.firstWhere((verse) => verse.number == 29).english,
        contains('mount of Olives'),
      );
    });

    test('credits the source and the licence', () {
      expect(peshittaCredit, contains('British and Foreign Bible Society'));
      expect(peshittaCredit, contains('1905'));
      expect(peshittaCredit, contains('Murdock'));
      expect(peshittaCredit, contains('public domain'));
      expect(peshittaCredit, contains('Open Font License'));
    });
  });

  group('the screens', () {
    Future<Passage?> open(WidgetTester tester) async {
      tester.view.physicalSize = const Size(420, 2600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      Passage? picked;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async =>
                  picked = await Navigator.of(context).push<Passage>(
                    MaterialPageRoute(
                      builder: (_) => AramaicScreen(repository: repository),
                    ),
                  ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      final entry = find.text('Read the Peshitta');
      await tester.scrollUntilVisible(entry, 300);
      await tester.ensureVisible(entry);
      await tester.pumpAndSettle();
      await tester.tap(entry);
      await tester.pumpAndSettle();
      return picked;
    }

    testWidgets('the Aramaic page leads to the Syriac books', (tester) async {
      await open(tester);
      expect(find.text('Syriac New Testament'), findsOneWidget);
      expect(find.textContaining('right to left'), findsOneWidget);
      expect(find.text('Matthew'), findsOneWidget);
      expect(find.text('28 chapters'), findsNWidgets(2)); // Matthew and Acts
      expect(find.textContaining('did not have 2 Peter'), findsOneWidget);
    });

    testWidgets('a book opens, turns its chapters, and hands one back', (
      tester,
    ) async {
      // The list is long; the first books are enough.
      Passage? picked;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async =>
                  picked = await Navigator.of(context).push<Passage>(
                    MaterialPageRoute(
                      builder: (_) => SyriacChapterScreen(
                        repository: repository,
                        book: repository.books.firstWhere(
                          (book) => book.name == 'John',
                        ),
                        chapter: 1,
                      ),
                    ),
                  ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('John 1'), findsOneWidget);
      expect(find.textContaining('In the beginning, was the Word'), findsOne);
      expect(find.textContaining('ܒܪܫܝܬ ܐܝܬܘܗܝ ܗܘܐ'), findsOneWidget);
      expect(find.text('Previous'), findsOneWidget);
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('John 2'), findsOneWidget);
      await tester.tap(find.byTooltip('Choose a chapter'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('21'));
      await tester.pumpAndSettle();
      expect(find.text('John 21'), findsOneWidget);
      await tester.tap(find.text('Read this chapter'));
      await tester.pumpAndSettle();
      expect(picked?.book, id('John'));
      expect(picked?.chapter, 21);
    });
  });
}
