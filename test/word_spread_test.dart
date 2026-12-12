import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/data/study_repository.dart';
import 'package:gecko_bible/study/word_screen.dart';

import 'test_repository.dart';

void main() {
  late BibleRepository repository;
  setUpAll(() => repository = openTestRepository());
  tearDownAll(() => repository.close());

  test('the places named where a word is used, most named first', () {
    // Ierousalem, the Greek name of Jerusalem.
    final uses = repository.study.occurrences('G2419');
    expect(uses, isNotEmpty);
    final places = wordPlaces(repository, uses);
    expect(places.first.$1.name, 'Jerusalem');
    expect(places.first.$2, greaterThan(50));
    for (final (name, count) in places) {
      expect(name.place, isNotNull);
      expect(count, greaterThan(0));
    }
    for (var i = 1; i < places.length; i++) {
      expect(places[i - 1].$2, greaterThanOrEqualTo(places[i].$2));
    }
    expect(wordPlaces(repository, const []), isEmpty);
  });

  testWidgets('a word shows where it falls and the places its verses name', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: WordScreen(
          repository: repository,
          word: const Word(
            text: 'Ἰερουσαλήμ',
            translit: 'Ierousalēm',
            gloss: 'Jerusalem',
            strong: 'G2419',
            morph: 'N-PRI',
          ),
        ),
      ),
    );
    expect(find.text('Places named in these verses'), findsOneWidget);
    expect(find.textContaining('Jerusalem '), findsWidgets);
  });
}
