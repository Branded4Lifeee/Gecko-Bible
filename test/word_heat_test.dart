import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/data/study_repository.dart';
import 'package:gecko_bible/study/word_heat.dart';
import 'package:gecko_bible/study/word_screen.dart';

import 'test_repository.dart';

void main() {
  late BibleRepository repository;
  late HeatLayout layout;

  setUpAll(() {
    repository = openTestRepository();
    layout = HeatLayout([
      for (final book in repository.books)
        if (book.inCanon(Canon.protestant)) book,
    ]);
  });
  tearDownAll(() => repository.close());

  test('the strip holds the 66 books and 1,189 chapters', () {
    expect(layout.books.length, 66);
    expect(layout.cells, 1189);
    expect(layout.books.first.name, 'Genesis');
    expect(layout.books.last.name, 'Revelation');
  });

  test('a touch lands on the chapter drawn there', () {
    for (final width in [320.0, 411.0, 1000.0]) {
      for (final (index, book) in layout.books.indexed) {
        for (var chapter = 1; chapter <= book.chapters; chapter++) {
          final (x, cell) = layout.span(index, chapter, width);
          final hit = layout.at(x + cell / 2, width);
          expect(hit, isNotNull, reason: '${book.name} $chapter at $width');
          expect(hit!.$1.id, book.id, reason: '${book.name} $chapter');
          expect(hit.$2, chapter, reason: '${book.name} $chapter at $width');
        }
      }
    }
  });

  test('the strip fills the width and the gaps stay small', () {
    const width = 400.0;
    final (x, cell) = layout.span(layout.books.length - 1, 22, width);
    expect(x + cell, closeTo(width, 0.001));
    expect(layout.at(-1, width), isNull);
    expect(layout.at(width + 1, width), isNull);
  });

  test('a word that is used a lot and one that is used once', () {
    final many = repository.study.occurrences('G3588');
    expect(many.length, greaterThan(5000));
    final one = repository.study.occurrences('G0026');
    expect(one, isNotEmpty);
    expect(one.first.book, isNot(0));
  });

  testWidgets('the word page shows the strip and a touch opens the chapter', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const word = Word(
      text: 'ἀγάπη',
      translit: 'agapē',
      gloss: 'love',
      strong: 'G0026',
      morph: '',
    );
    Passage? went;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async =>
                  went = await Navigator.of(context).push<Passage>(
                    MaterialPageRoute(
                      builder: (_) =>
                          WordScreen(repository: repository, word: word),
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
    expect(find.byType(WordHeat), findsOneWidget);
    expect(find.text('Genesis'), findsOneWidget);
    expect(find.text('Revelation'), findsOneWidget);
    expect(find.text('All'), findsOneWidget);

    // Narrow the list to the busiest book, then check every row is from it.
    final chip = find.byType(ChoiceChip).at(1);
    final label = (tester.widget<ChoiceChip>(chip).label as Text).data!;
    final name = label.replaceAll(RegExp(r'\s\d+$'), '');
    await tester.ensureVisible(chip);
    await tester.pumpAndSettle();
    await tester.tap(chip);
    await tester.pumpAndSettle();
    expect(find.textContaining('verse'), findsWidgets);
    await tester.drag(find.byType(ListView), const Offset(0, -3000));
    await tester.pumpAndSettle();
    final tiles = tester.widgetList<ListTile>(find.byType(ListTile)).toList();
    expect(tiles, isNotEmpty);
    for (final tile in tiles) {
      expect((tile.title as Text).data, startsWith(name));
    }
    await tester.drag(find.byType(ListView), const Offset(0, 6000));
    await tester.pumpAndSettle();

    // Touch the strip where John 3 is drawn.
    final johnIndex = layout.books.indexWhere((b) => b.name == 'John');
    final (x, cell) = layout.span(johnIndex, 3, 368);
    final origin = tester.getTopLeft(find.byType(WordHeat));
    await tester.tapAt(origin + Offset(x + cell / 2, 20));
    await tester.pumpAndSettle();
    expect(repository.book(went!.book).name, 'John');
    expect(went?.chapter, 3);
  });
}
