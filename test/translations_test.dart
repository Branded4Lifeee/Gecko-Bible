import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/data/bible_repository.dart';

import 'test_repository.dart';

void main() {
  late BibleRepository repository;
  setUpAll(() => repository = openTestRepository());
  tearDownAll(() => repository.close());

  test('older translations line up with the main text', () {
    const john = Passage(58, 3, 16);
    expect(
      repository.translated(Translation.kjv, john)[16],
      startsWith('For God so loved the world, that he gave his only begotten'),
    );
    expect(
      repository.translated(Translation.asv, john)[16],
      contains('believeth on him'),
    );
    // Every verse of the main text of the Old and New Testament has one, bar a
    // heading the American Standard prints differently.
    for (final book in repository.books) {
      if (book.section != 'Old Testament' && book.section != 'New Testament') {
        expect(repository.translated(Translation.kjv, Passage(book.id, 1)), {});
        continue;
      }
      for (var chapter = 1; chapter <= book.chapters; chapter++) {
        final passage = Passage(book.id, chapter);
        final wanted = {
          for (final verse in repository.chapter(passage)) verse.number,
        };
        for (final each in [Translation.kjv, Translation.asv]) {
          final found = repository.translated(each, passage).keys.toSet();
          expect(
            wanted.difference(found),
            isEmpty,
            reason: '${each.short} ${book.name} $chapter',
          );
        }
      }
    }
  });

  group('other languages', () {
    const english = {Translation.kjv, Translation.asv};
    final others = [
      for (final each in Translation.values)
        if (!english.contains(each)) each,
    ];

    test('give John 3:16 under the main text\'s verse 16', () {
      const john = Passage(58, 3);
      const starts = {
        Translation.spanish: 'Porque de tal manera amó Dios al mundo',
        Translation.german: 'Also hat Gott die Welt geliebt',
        Translation.french: 'Car Dieu a tant aimé le monde',
        Translation.italian: 'Poiché Iddio ha tanto amato il mondo',
        Translation.vietnamese: 'Vì Đức Chúa Trời yêu thương thế gian',
      };
      expect(starts.keys, unorderedEquals(others));
      for (final MapEntry(key: each, value: start) in starts.entries) {
        expect(
          repository.translated(each, john)[16],
          startsWith(start),
          reason: each.title,
        );
      }
    });

    test('hold every verse of a chapter they have, or none of it', () {
      for (final each in others) {
        var left = 0;
        for (final book in repository.books) {
          if (book.section != 'Old Testament' &&
              book.section != 'New Testament') {
            expect(repository.translated(each, Passage(book.id, 1)), {});
            continue;
          }
          for (var chapter = 1; chapter <= book.chapters; chapter++) {
            final passage = Passage(book.id, chapter);
            final found = repository.translated(each, passage).keys.toSet();
            if (found.isEmpty) {
              left++;
              continue;
            }
            // Never fewer verses than the main text, nor any past its end.
            final wanted = {
              for (final verse in repository.chapter(passage))
                if (verse.number > 0) verse.number,
            };
            expect(
              wanted.difference(found),
              isEmpty,
              reason: '${each.short} ${book.name} $chapter',
            );
            expect(
              found.reduce((a, b) => a > b ? a : b),
              wanted.reduce((a, b) => a > b ? a : b),
              reason: '${each.short} ${book.name} $chapter',
            );
          }
        }
        // A few chapters are numbered another way and are left out.
        expect(left, lessThan(60), reason: each.title);
      }
    });

    test('count a Psalm\'s title as the Hebrew does, and still line up', () {
      // The Louis Segond numbers Psalm 51 as the Hebrew does: the title takes
      // verses 1 and 2, so that its verse 3 is the main text's verse 1.
      const psalms = 19;
      expect(
        repository.translated(Translation.french, const Passage(psalms, 51))[1],
        startsWith('O Dieu! Aie pitié de moi'),
      );
      expect(
        repository.translated(Translation.french, const Passage(psalms, 3))[2],
        startsWith('Combien qui disent'),
      );
      expect(
        repository.translated(
          Translation.french,
          const Passage(psalms, 119),
        )[105],
        startsWith('Ta parole est une lampe'),
      );
    });
  });
}
