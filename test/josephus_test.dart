import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/data/sections.dart';

import 'test_repository.dart';

void main() {
  late BibleRepository repository;
  setUpAll(() => repository = openTestRepository());
  tearDownAll(() => repository.close());

  List<Book> josephus() =>
      repository.books.where((book) => book.section == 'Josephus').toList();

  Book named(String name) =>
      repository.books.firstWhere((book) => book.name == name);

  String text(String name, int chapter, String label) => repository
      .chapter(Passage(named(name).id, chapter))
      .firstWhere((verse) => verse.label == label)
      .english;

  test('Josephus has 32 books on a shelf of their own', () {
    final books = josephus();
    expect(books, hasLength(32));
    expect(
      books.where((book) => book.name.startsWith('Antiquities, ')),
      hasLength(21), // the preface and twenty books
    );
    expect(
      books.where((book) => book.name.startsWith('Jewish War, ')),
      hasLength(8), // the preface and seven books
    );
    expect(books.last.name, 'The Life of Josephus');
    expect(sectionNotes['Josephus'], isNotNull);
    // They come after every earlier book, so saved places do not move.
    expect(books.first.id, 201);
    expect(books.last.id, 232);
    for (final book in books) {
      expect(book.canons, isEmpty, reason: book.name);
      expect(book.intro, contains('Whiston'), reason: book.name);
      expect(book.from, inInclusiveRange(75, 100), reason: book.name);
    }
  });

  test('keeps his own numbering of books, chapters and sections', () {
    expect(named('Antiquities, Book 1').chapters, 22);
    expect(named('Antiquities, Book 2').chapters, 16);
    expect(named('Antiquities, Book 18').chapters, 9);
    expect(named('Antiquities, Book 20').chapters, 11);
    expect(named('Jewish War, Book 1').chapters, 33);
    expect(named('Jewish War, Book 2').chapters, 22);
    expect(named('Jewish War, Book 7').chapters, 11);
    expect(named('Against Apion, Book 2').chapters, 1);
    // Antiquities 18.3.3, 18.5.2, 20.9.1: the passages quoted most often.
    expect(text('Antiquities, Book 18', 3, '3'), contains('Jesus, a wise man'));
    expect(
      text('Antiquities, Book 18', 5, '2'),
      contains('John, that was called the Baptist'),
    );
    expect(text('Antiquities, Book 20', 9, '1'), contains('James'));
    expect(text('Jewish War, Book 3', 8, '9'), contains('Vespasian'));
    expect(text('Against Apion, Book 2', 1, '17'), contains('Theocracy'));
    expect(text('The Life of Josephus', 1, '76'), contains('Epaphroditus'));
    // A chapter's title is on its first section.
    final first = repository.chapter(
      Passage(named('Antiquities, Book 1').id, 1),
    );
    expect(first.first.heading, startsWith('The Constitution of the World'));
    expect(first.first.label, '1');
  });

  test('every chapter has text and no footnote number is left in it', () {
    final stray = RegExp(r'<a |\[\d+\]|(?<!\d)[a-z.,;]\d{1,2}(\s|$)');
    for (final book in josephus()) {
      for (var chapter = 1; chapter <= book.chapters; chapter++) {
        final verses = repository.chapter(Passage(book.id, chapter));
        expect(verses, isNotEmpty, reason: '${book.name} $chapter');
        for (final verse in verses) {
          expect(verse.english.trim(), isNotEmpty);
          expect(
            stray.hasMatch(verse.english),
            isFalse,
            reason: '${book.name} $chapter:${verse.label}',
          );
        }
      }
    }
    // The marker after "over" is gone, so the sentence reads on.
    expect(
      text('Antiquities, Book 1', 1, '2'),
      contains('after the seventh day was over begins'),
    );
  });

  test('the translator\'s notes are kept with the verse they belong to', () {
    final note = repository.notes(
      Passage(named('Antiquities, Book 1').id, 1, 2),
    );
    expect(note, isNotEmpty);
    expect(note.first, contains('enigmatically'));
    var total = 0;
    for (final book in josephus()) {
      for (var chapter = 1; chapter <= book.chapters; chapter++) {
        for (final verse in repository.chapter(Passage(book.id, chapter))) {
          total += repository
              .notes(Passage(book.id, chapter, verse.number))
              .length;
        }
      }
    }
    expect(total, greaterThan(800));
  });

  test('Bible passages named in the notes are linked both ways', () {
    final matthew = repository.books
        .firstWhere((book) => book.name == 'Matthew')
        .id;
    final cited = repository.citedBy(Passage(matthew, 24, 21));
    expect(
      cited.any((result) => result.label.startsWith('Jewish War')),
      isTrue,
      reason: cited.map((result) => result.label).join(', '),
    );
  });
}
