import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/data/meaning.dart';
import 'package:gecko_bible/data/study_repository.dart';

import 'test_repository.dart';

void main() {
  late MeaningIndex index;
  late BibleRepository repository;
  late Map<String, dynamic> fixture;
  setUpAll(() async {
    repository = openTestRepository();
    index = await MeaningIndex.load(
      (path) async => ByteData.sublistView(File(path).readAsBytesSync()),
    );
    fixture =
        jsonDecode(File('test/fixtures/meaning.json').readAsStringSync())
            as Map<String, dynamic>;
  });
  tearDownAll(() => repository.close());

  test('the file holds every verse of every book', () {
    expect(index.dims, 128);
    expect(index.verses, greaterThan(52000));
    expect(index.scale, greaterThan(1));
    // Every verse it can point at is in the Bible database.
    final books = {for (final book in repository.books) book.id};
    for (final hit in index.find('love', limit: 40, least: 0)) {
      expect(books, contains(hit.passage.book));
      expect(repository.verseText(hit.passage), isNotEmpty);
    }
  });

  test('words are cut into pieces as the original does', () {
    for (final entry in fixture['tokens'] as List<dynamic>) {
      final [String text, List<dynamic> ids] = entry as List<dynamic>;
      expect(index.pieceIds(text), ids.cast<int>(), reason: text);
    }
  });

  test('the same verses come first as in the Python check', () {
    for (final answer in fixture['answers'] as List<dynamic>) {
      final query = answer['query'] as String;
      final expected = [
        for (final each in answer['best'] as List<dynamic>)
          '${each[0]}.${each[1]}.${each[2]}',
      ];
      final found = [
        for (final hit in index.find(query, limit: 10))
          '${hit.passage.book}.${hit.passage.chapter}.${hit.passage.verse}',
      ];
      if (expected.isEmpty) {
        expect(found, isEmpty, reason: query);
        continue;
      }
      expect(found.first, expected.first, reason: query);
      final shared = expected.take(5).where(found.take(5).contains).length;
      expect(shared, greaterThanOrEqualTo(4), reason: query);
    }
  });

  test('a feeling finds the verses a person would expect', () {
    Passage verse(String reference) => repository.reference(reference)!;
    bool has(String query, String reference) {
      final want = verse(reference);
      return index
          .find(query, limit: 12)
          .any(
            (hit) =>
                hit.passage.book == want.book &&
                hit.passage.chapter == want.chapter &&
                hit.passage.verse == want.verse,
          );
    }

    expect(has('I am afraid about tomorrow', 'Matthew 6:34'), isTrue);
    expect(has('being tired and exhausted', 'Matthew 11:28'), isTrue);
    expect(has('forgiving someone who hurt me', 'Colossians 3:13'), isTrue);
    expect(has('the greatest commandment', 'Matthew 22:38'), isTrue);
    expect(has('God is love', '1 John 4:16'), isTrue);
  });

  test('nothing is found for words that mean nothing here', () {
    expect(index.find('asdfgh qwerty zxcv'), isEmpty);
    expect(index.find(''), isEmpty);
    expect(index.find('!!!'), isEmpty);
    expect(index.find('שלום'), isA<List<MeaningHit>>());
  });

  test('a search can be kept to some books', () {
    final newTestament = {
      for (final book in repository.books)
        if (book.section == 'New Testament') book.id,
    };
    final hits = index.find(
      'how to pray',
      limit: 20,
      allow: newTestament.contains,
    );
    expect(hits, isNotEmpty);
    expect(
      hits.every((hit) => newTestament.contains(hit.passage.book)),
      isTrue,
    );
    // Closest first.
    for (var i = 1; i < hits.length; i++) {
      expect(hits[i].score, lessThanOrEqualTo(hits[i - 1].score));
    }
  });

  test('a search over every verse is quick', () {
    final watch = Stopwatch()..start();
    for (var i = 0; i < 5; i++) {
      index.find('trusting God when things are hard', limit: 12);
    }
    // Slower here than on a phone, which runs compiled code.
    expect(watch.elapsedMilliseconds / 5, lessThan(400));
  });

  test('books are found by what their introductions say', () {
    final docs = index.embedAll([
      for (final book in repository.books) '${book.name}. ${book.intro}',
    ]);
    String first(String query) =>
        repository.books[index.rankDocs(query, docs).first.$1].name;
    expect(first('wise sayings for daily life'), 'Proverbs');
    expect(first('love poems'), 'Song');
    expect(first('a woman who saved her people'), 'Judith');
    expect(first('prayers and songs'), 'Psalms');
    expect(first('a letter about a runaway slave'), 'Philemon');
    // A phrase with no meaning here finds nothing.
    expect(index.rankDocs('zzzqqq', docs), isEmpty);
  });

  test('people, places and dictionary entries are found by meaning', () async {
    final items = <Object>[
      ...repository.allNames(),
      ...repository.study.dictionary('', limit: 100000),
    ];
    expect(items.length, greaterThan(8000));
    final watch = Stopwatch()..start();
    final docs = await index.embedAllInSteps([
      for (final item in items)
        switch (item) {
          Name(:final name, :final summary) => '$name. $summary',
          DictionaryEntry(:final term, :final body) =>
            '$term. ${body.length > 260 ? body.substring(0, 260) : body}',
          _ => '',
        },
    ]);
    // Even without the phone's speed up this is a few seconds at most.
    expect(watch.elapsed.inSeconds, lessThan(30));
    // Something close to "a ruler who built a temple" is a king or a builder.
    final found = index.rankDocs(
      'the king who built the temple',
      docs,
      limit: 5,
      least: 0.3,
    );
    expect(found, isNotEmpty);
    final text = [
      for (final (row, _) in found)
        switch (items[row]) {
          Name(:final name, :final summary) => '$name $summary',
          DictionaryEntry(:final term, :final body) => '$term $body',
          _ => '',
        },
    ].join(' ').toLowerCase();
    expect(text, anyOf(contains('temple'), contains('king')));
    // Working in steps gives what working all at once gives.
    final few = [for (final item in items.take(50)) '$item'];
    final once = index.embedAll(few);
    final steps = await index.embedAllInSteps(few, step: 7);
    expect(steps.weights, once.weights);
    expect(steps.vectors, once.vectors);
    // ignore: avoid_print
    print('embedded ${items.length} in ${watch.elapsedMilliseconds} ms');
  });
}
