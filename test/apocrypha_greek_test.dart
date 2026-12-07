import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/data/bible_repository.dart';

import 'test_repository.dart';

/// The Greek of the Apocrypha, set beside the English from its own small
/// database.
void main() {
  late BibleRepository repository;
  setUpAll(() => repository = openTestRepository());
  tearDownAll(() => repository.close());

  Verse verse(String code, int chapter, String label) {
    final book = repository.books.firstWhere((book) => book.code == code);
    return repository
        .chapter(Passage(book.id, chapter))
        .firstWhere((verse) => verse.label == label);
  }

  test('the first verse of each book is in Greek', () {
    for (final (code, start) in [
      ('TOB', 'ΒΙΒΛΟΣ'),
      ('JDT', null),
      ('WIS', 'ἈΓΑΠΗΣΑΤΕ'),
      ('SIR', null),
      ('BAR', null),
      ('1MA', null),
      ('2MA', null),
      ('1ES', null),
      ('3MA', null),
      ('4MA', 'ΦΙΛΟΣΟΦΩΤΑΤΟΝ'),
    ]) {
      final first = verse(code, 1, '1');
      expect(first.original, isNotNull, reason: code);
      expect(first.language, OriginalLanguage.greek, reason: code);
      if (start != null) expect(first.original, startsWith(start));
    }
  });

  test('verses numbered differently are paired by what they say', () {
    // Sirach 31 in this English is Sirach 34 in the Greek.
    expect(verse('SIR', 31, '1').original, startsWith('Ἀγρυπνία πλούτου'));
    // And 33:16 is the Greek 30:25.
    expect(verse('SIR', 33, '16').original, startsWith('Ὡς καλαμώμενος'));
    // The Letter of Jeremiah is Baruch 6, Susanna and Bel are Daniel 13 and 14.
    expect(verse('BAR', 6, '1').original, startsWith('ΑΝΤΙΓΡΑΦΟΝ'));
    expect(verse('DAG', 13, '1').original, startsWith('ΚΑΙ ἦν ἀνὴρ'));
    expect(verse('DAG', 14, '1').original, isNotNull);
    // Tobit 4:8 is the Greek 4:7a.
    expect(verse('TOB', 4, '8').original, contains('ἐὰν'));
  });

  test("Psalm 151's title and first verse are apart", () {
    final title = verse('PS2', 1, '0').original!;
    final first = verse('PS2', 1, '1').original!;
    expect(title, startsWith('Οὗτος ὁ ψαλμὸς'));
    expect(first, startsWith('Μικρὸς ἤμην'));
    expect(title, isNot(contains('Μικρὸς')));
  });

  test('nearly every verse has its Greek, and none has a wrong language', () {
    var verses = 0, greek = 0;
    for (final book in repository.books.where(
      (book) => book.section == 'Apocrypha' && book.code != '2ES',
    )) {
      var own = 0, total = 0;
      for (var chapter = 1; chapter <= book.chapters; chapter++) {
        for (final each in repository.chapter(Passage(book.id, chapter))) {
          total++;
          if (each.original != null) {
            own++;
            expect(each.language, OriginalLanguage.greek, reason: book.code);
            expect(each.original!.trim(), isNotEmpty);
          }
        }
      }
      expect(own / total, greaterThan(.9), reason: book.code);
      verses += total;
      greek += own;
    }
    expect(greek / verses, greaterThan(.97));
  });

  test('2 Esdras has no Greek, and the other books are as they were', () {
    final esdras = repository.books.firstWhere((book) => book.code == '2ES');
    for (var chapter = 1; chapter <= esdras.chapters; chapter++) {
      for (final each in repository.chapter(Passage(esdras.id, chapter))) {
        expect(each.original, isNull);
      }
    }
    expect(verse('GEN', 1, '1').language, OriginalLanguage.hebrew);
    expect(verse('MAT', 1, '1').language, OriginalLanguage.greek);
    expect(verse('1EN', 1, '1').original, isNull);
  });
}
