import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/data/reading_plan.dart';
import 'package:gecko_bible/guide/guide_content.dart';
import 'package:gecko_bible/study/commentary.dart';
import 'package:gecko_bible/study/grammar.dart';

import 'test_repository.dart';

void main() {
  late BibleRepository repository;
  setUpAll(() => repository = openTestRepository());
  tearDownAll(() => repository.close());

  test('commentary is split into parts without losing the text', () {
    final first = Commentary.parse(
      repository.study.commentary(const Passage(1, 1, 1))!,
    );
    expect(first.introduction, startsWith('Genesis'));
    expect(first.outline.first, ('God creates heaven and earth.', '1-2'));
    expect(first.verses, '1-2');
    expect(first.paragraphs.length, greaterThan(2));

    final later = repository.study.commentary(const Passage(1, 1, 3))!;
    final parsed = Commentary.parse(later);
    expect(parsed.verses, '3-5');
    expect('Verses 3-5 ${parsed.paragraphs.join(' ')}', later);
    expect(referencesIn(later), contains('1 John 5:20'));
  });

  test('grammar codes read as English', () {
    expect(
      describeGrammar('V-AAI-3S', greek: true),
      'verb, aorist, active, indicative (statement), third person, singular',
    );
    expect(
      describeGrammar('HVqp3ms', greek: false),
      'verb, simple (qal), perfect, third person, masculine, singular',
    );
    expect(
      describeGrammar('HTd/Ncmpa', greek: false),
      '"the" + noun, masculine, plural',
    );
    expect(describeGrammar('???', greek: true), '');
  });

  test('search ranks the phrase first and matches word starts', () {
    final found = repository.find('God so loved');
    expect(found.results.first.label, 'John 3:16');
    for (final result in repository.search('art')) {
      expect(result.text.toLowerCase(), matches(RegExp(r'(?<![a-z])art')));
    }
    final narrowed = repository.find(
      'love',
      where: (book) => book.section == 'New Testament',
    );
    expect(narrowed.results.every((r) => r.target.book >= 55), isTrue);
  });

  test('feelings understand denial and loss', () {
    List<String> names(String text) => [
      for (final feeling in matchFeelings(text)) feeling.name,
    ];
    expect(names('I am not anxious, just tired'), ['Tired']);
    expect(names('I am not happy'), ['Sad']);
    expect(names('I lost my dad'), ['Grieving']);
    expect(names("I can't stop worrying"), ['Anxious']);
  });

  test('reading plans balance the length of each day', () {
    final lengths = repository.chapterLengths;
    for (final plan in ReadingPlan.all) {
      final days = plan.schedule(repository.books, lengths);
      expect(days.every((day) => day.isNotEmpty), isTrue, reason: plan.key);
    }
    final year = ReadingPlan.all
        .firstWhere((plan) => plan.key == 'bible')
        .schedule(repository.books, lengths);
    final sizes = [
      for (final day in year)
        day.fold(0, (sum, p) => sum + lengths[(p.book, p.chapter)]!),
    ]..sort();
    // Nine days in ten are within half again of the middle day.
    expect(
      sizes[sizes.length * 9 ~/ 10],
      lessThan(sizes[sizes.length ~/ 2] * 1.5),
    );
  });
}
