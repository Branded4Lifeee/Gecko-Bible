import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/data/bible_repository.dart';

import 'test_repository.dart';

void main() {
  late BibleRepository repository;
  setUpAll(() => repository = openTestRepository());
  tearDownAll(() => repository.close());

  int id(String name) =>
      repository.books.firstWhere((book) => book.name == name).id;

  Verse verse(String book, int chapter, String label) => repository
      .chapter(Passage(id(book), chapter))
      .firstWhere((verse) => verse.label == label);

  test('contains 66 books plus the Apocrypha', () {
    int count(String section) =>
        repository.books.where((book) => book.section == section).length;
    expect(count('Old Testament'), 39);
    expect(count('New Testament'), 27);
    expect(count('Apocrypha'), 15);
    expect(repository.book(id('Psalms')).chapters, 150);
  });

  test('merges in the New Testament-era books with their introductions', () {
    expect(repository.books.length, 181);
    expect(repository.book(id('Gospel of Thomas')).canons, isEmpty);
    expect(repository.book(id('Genesis')).canons, 'JPCOE');
    expect(repository.books.every((book) => book.intro.isNotEmpty), isTrue);
    expect(verse('Gospel of Thomas', 1, '114').english, contains('Mary'));
    expect(
      repository.chapter(Passage(id('Didache'), 1)).first.english,
      startsWith('There are two ways'),
    );
  });

  test('keeps the numbering of the later additions', () {
    expect(repository.book(id('Epistle of the Apostles')).chapters, 51);
    expect(repository.book(id('2 Enoch (Secrets of Enoch)')).chapters, 68);
    expect(verse('Acts of John', 1, '115').english, contains('eternal life'));
    expect(verse('Odes of Solomon', 1, '1').english, startsWith('The Lord is'));
    expect(
      repository.book(id('Gospel of the Hebrews')).intro,
      contains('FRAGMENTS ONLY'),
    );
  });

  test('search treats wildcard characters literally', () {
    expect(
      repository.search('Jesus wept').map((result) => result.label),
      contains('John 11:35'),
    );
    expect(repository.search('%'), isEmpty);
    expect(repository.search('   '), isEmpty);
  });

  test('pairs English with the right original language', () {
    expect(verse('Genesis', 1, '1').language, OriginalLanguage.hebrew);
    expect(verse('Daniel', 2, '5').language, OriginalLanguage.aramaic);
    expect(verse('John', 3, '16').language, OriginalLanguage.greek);
    expect(verse('John', 3, '16').original, startsWith('Οὕτως'));
    expect(verse('Tobit', 1, '1').original, isNull);
  });

  test('uses English verse numbers for the Hebrew', () {
    // Malachi 4:1 is 3:19 in the Hebrew numbering.
    expect(verse('Malachi', 4, '1').original, contains('הַיּוֹם֙'));
  });

  test('returns cross-references that point at real verses', () {
    final found = repository.crossReferences(
      Passage(id('John'), 3, 16),
      limit: 5,
    );
    expect(found, hasLength(5));
    expect(found.first.preview, isNotEmpty);
  });

  test('has Enoch and Jubilees in full', () {
    expect(repository.book(id('1 Enoch')).chapters, 108);
    expect(repository.book(id('Jubilees')).chapters, 50);
  });

  test('provides words, lexicon, commentary and dictionary', () {
    final passage = Passage(id('John'), 3, 16);
    final love = repository.study.words(passage)[2];
    expect(love.strong, 'G0025');
    expect(repository.study.lexicon(love.strong)!.gloss, 'to love');
    expect(repository.study.occurrences(love.strong), isNotEmpty);
    expect(repository.study.commentary(passage), isNotEmpty);
    expect(repository.study.dictionary('moses').first.term, 'MOSES');
  });

  test('moves between books and stops at both ends', () {
    final next = repository.adjacent(Passage(id('Genesis'), 50), 1)!;
    expect((next.book, next.chapter), (id('Exodus'), 1));
    expect(repository.adjacent(Passage(id('Genesis'), 1), -1), isNull);
    final last = repository.books.last;
    expect(repository.adjacent(Passage(last.id, last.chapters), 1), isNull);
  });
}
