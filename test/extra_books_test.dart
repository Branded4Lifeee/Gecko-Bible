import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/data/bible_repository.dart';

import 'test_repository.dart';

void main() {
  late BibleRepository repository;
  setUpAll(() => repository = openTestRepository());
  tearDownAll(() => repository.close());

  int id(String name) => repository.books.firstWhere((b) => b.name == name).id;

  test('the Apocrypha show their translators notes, links and names', () {
    final tobit = id('Tobit');
    expect(
      repository.notes(Passage(tobit, 1, 13)).single,
      endsWith('Gr. beauty.'),
    );
    expect(
      repository.crossReferences(Passage(tobit, 2, 6)).single.label,
      'Amos 8:10',
    );
    expect(
      repository.matchedNames(Passage(tobit, 1, 4)).map((n) => n.name),
      containsAll(['Israel', 'Jerusalem']),
    );
  });

  test('a namesake of a better known person is not matched', () {
    final maccabees = id('1 Maccabees');
    expect(
      repository.matchedNames(Passage(maccabees, 2, 5)).map((n) => n.name),
      isNot(contains('Jonathan')),
    );
  });

  test('Jubilees has the printed outline and its references', () {
    final jubilees = id('Jubilees');
    expect(
      repository.chapter(Passage(jubilees, 5)).first.heading,
      'The Angels of God marry the daughters of men',
    );
    expect(
      repository.crossReferences(Passage(jubilees, 5, 2)).first.label,
      startsWith('Genesis 6:1'),
    );
    expect(
      repository
          .citedBy(Passage(id('Genesis'), 6, 1))
          .map((result) => result.label),
      contains('Jubilees 5 (whole chapter)'),
    );
  });

  test('1 Enoch headings are headings, not verses', () {
    final enoch = id('1 Enoch');
    final chapter41 = repository.chapter(Passage(enoch, 41));
    expect(chapter41.map((v) => v.label), isNot(contains('XL')));
    expect(chapter41[2].label, '3');
    expect(chapter41[2].heading, 'Astronomical Secrets');
    final headings = repository
        .chapter(Passage(enoch, 22))
        .map((v) => v.heading)
        .toList();
    expect(headings, contains('Ethiopic version'));
    expect(headings, contains('Greek version'));
    for (var c = 1; c <= 108; c++) {
      for (final verse in repository.chapter(Passage(enoch, c))) {
        expect(verse.english, isNot(matches(r' (E|G\^g)$')));
        expect(verse.english.length, greaterThan(10));
      }
    }
    expect(
      repository.citedBy(Passage(id('Jude'), 1, 14)).map((r) => r.label),
      contains('1 Enoch 1:9'),
    );
  });
}
