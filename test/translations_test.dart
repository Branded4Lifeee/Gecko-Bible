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
        for (final each in Translation.values) {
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
}
