import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/data/bible_repository.dart';

import 'test_repository.dart';

void main() {
  late BibleRepository repository;
  setUpAll(() => repository = openTestRepository());
  tearDownAll(() => repository.close());

  test('ancient writings link to the Bible and back again', () {
    final book = repository.books.firstWhere(
      (b) => b.name == 'Descent into Hell (Greek)',
    );
    var checked = 0;
    for (var verse = 1; verse < 40; verse++) {
      final here = Passage(book.id, 1, verse);
      for (final link in repository.crossReferences(here)) {
        expect(link.preview, isNotEmpty);
        expect(
          repository.citedBy(link.target).map((use) => use.target.book),
          contains(book.id),
        );
        checked++;
      }
    }
    expect(checked, greaterThan(5));
  });

  test('Bible links are unchanged', () {
    expect(
      repository.crossReferences(const Passage(1, 1, 1)).first.label,
      startsWith('John 1:1'),
    );
  });
}
