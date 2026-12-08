import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/data/quotes.dart';
import 'package:gecko_bible/study/quotes_screen.dart';

import 'test_repository.dart';

void main() {
  late BibleRepository repository;
  late Quotes quotes;

  setUpAll(() {
    repository = openTestRepository();
    quotes = Quotes.parse(File('assets/quotes.json.gz').readAsBytesSync());
  });
  tearDownAll(() => repository.close());

  test('the file holds the links and every verse in it exists', () {
    expect(quotes.oldTestament.length, greaterThan(350));
    expect(quotes.outside.length, greaterThan(15));
    for (final quote in quotes.all) {
      final here = Passage(quote.book, quote.chapter, quote.verse);
      final there = Passage(
        quote.sourceBook,
        quote.sourceChapter,
        quote.sourceVerse,
      );
      expect(repository.verseText(here), isNotEmpty, reason: '$here');
      expect(
        repository.verseText(there),
        isNotEmpty,
        reason:
            '${quote.sourceBook} ${quote.sourceChapter}:${quote.sourceVerse}',
      );
      expect(quote.book, greaterThan(54));
      if (!quote.kind.outside) expect(quote.sourceBook, lessThan(40));
    }
  });

  test('well known quotations are found', () {
    Quote? find(String book, int chapter, int verse, String from) {
      final id = repository.books.firstWhere((b) => b.name == book).id;
      for (final q in quotes.all) {
        if (q.book == id &&
            q.chapter == chapter &&
            q.verse == verse &&
            repository.book(q.sourceBook).name == from) {
          return q;
        }
      }
      return null;
    }

    expect(find('Matthew', 2, 6, 'Micah'), isNotNull);
    expect(find('Matthew', 22, 37, 'Deuteronomy'), isNotNull);
    expect(find('Romans', 1, 17, 'Habakkuk'), isNotNull);
    expect(find('Hebrews', 1, 5, 'Psalms')?.kind, QuoteKind.quotation);
    expect(find('Jude', 1, 14, '1 Enoch')?.kind, QuoteKind.outsideQuoted);
  });

  test('shared words are set in bold inside the verse', () {
    const plain = TextStyle();
    final spans = sharedWords(
      'He was numbered with the transgressors, and made intercession.',
      'numbered with the transgressors',
      plain,
    );
    expect(spans.length, 3);
    expect((spans[1] as TextSpan).text, 'numbered with the transgressors');
    expect((spans[1] as TextSpan).style?.fontWeight, FontWeight.w700);
  });

  testWidgets('a book opens, a quotation unfolds and can be read', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Passage? went;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async =>
                  went = await Navigator.of(context).push<Passage>(
                    MaterialPageRoute(
                      builder: (_) => QuotesScreen(repository: repository),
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
    for (var i = 0; i < 100 && find.text('Matthew').evaluate().isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
      await tester.pump();
    }
    await tester.ensureVisible(find.text('Matthew'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Matthew'));
    await tester.pumpAndSettle();
    final first = find.textContaining('from ').first;
    await tester.ensureVisible(first);
    await tester.pumpAndSettle();
    await tester.tap(first);
    await tester.pumpAndSettle();
    final read = find.textContaining('Read Matthew').first;
    await tester.ensureVisible(read);
    await tester.pumpAndSettle();
    await tester.tap(read);
    await tester.pumpAndSettle();
    expect(
      went?.book,
      repository.books.firstWhere((b) => b.name == 'Matthew').id,
    );
  });
}
