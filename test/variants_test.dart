import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/data/omitted_verses.dart';
import 'package:gecko_bible/data/variants.dart';
import 'package:gecko_bible/study/variants_screen.dart';

import 'test_repository.dart';

void main() {
  late BibleRepository repository;

  setUpAll(() => repository = openTestRepository());
  tearDownAll(() => repository.close());

  Book book(String code) => repository.books.firstWhere((b) => b.code == code);

  test('every passage starts and ends at a real verse', () {
    for (final variant in variants) {
      final id = book(variant.code).id;
      expect(
        repository.verseText(Passage(id, variant.chapter, variant.verse)),
        isNotEmpty,
        reason: variant.show,
      );
      // "Mark 16:9–20" or "John 7:53–8:11": the end must exist too.
      final end = RegExp(r'[–-](?:(\d+):)?(\d+)$').firstMatch(variant.show);
      if (end != null) {
        final chapter = int.tryParse(end[1] ?? '') ?? variant.chapter;
        expect(
          repository.verseText(Passage(id, chapter, int.parse(end[2]!))),
          isNotEmpty,
          reason: '${variant.show} end',
        );
      }
      expect(variant.early, isNotEmpty, reason: variant.show);
      expect(variant.later, isNotEmpty, reason: variant.show);
      expect(variant.inApp, isNotEmpty, reason: variant.show);
    }
  });

  test('the intro counts the skipped verses correctly', () {
    final count = omittedVerses.values
        .expand((chapters) => chapters.values)
        .fold<int>(0, (sum, verses) => sum + verses.length);
    expect(count, 16);
    expect(skippedIntro, contains('sixteen'));
  });

  test('the page keeps to plain words', () {
    final banned = RegExp(
      r'\b(kids?|adults?|children)\b',
      caseSensitive: false,
    );
    final words = [
      variantsIntro,
      skippedIntro,
      for (final v in variants) ...[v.title, v.early, v.later, v.inApp, v.note],
    ].join(' ');
    expect(banned.hasMatch(words), isFalse);
  });

  testWidgets('a passage opens and leads to the text', (tester) async {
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
                      builder: (_) => VariantsScreen(repository: repository),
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
    expect(find.text('Where the copies differ'), findsWidgets);
    expect(find.textContaining('The oldest copies'), findsNothing);
    final title = find.text('The ending of Mark');
    await tester.ensureVisible(title);
    await tester.pumpAndSettle();
    await tester.tap(title);
    await tester.pumpAndSettle();
    expect(find.textContaining('The oldest copies'), findsOneWidget);
    expect(find.textContaining('Sinaiticus and Vaticanus'), findsOneWidget);
    final read = find.text('Read Mark 16:9–20');
    await tester.ensureVisible(read);
    await tester.pumpAndSettle();
    await tester.tap(read);
    await tester.pumpAndSettle();
    expect(went?.book, book('MRK').id);
    expect(went?.chapter, 16);
    expect(went?.verse, 9);
  });

  testWidgets('a skipped verse is listed with its older text', (tester) async {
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
                      builder: (_) => VariantsScreen(repository: repository),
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
    final row = find.text('Acts 8:37');
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(went?.book, book('ACT').id);
    expect(went?.chapter, 8);
    expect(went?.verse, 37);
  });
}
