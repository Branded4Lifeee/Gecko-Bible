import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/data/reading_plan.dart';
import 'package:gecko_bible/data/user_data.dart';
import 'package:gecko_bible/guide/guide_content.dart';
import 'package:sqlite3/sqlite3.dart';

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
    expect(repository.books.length, 200);
    expect(repository.book(id('Gospel of Thomas')).canons, isEmpty);
    expect(repository.book(id('Genesis')).canons, 'JPCOE');
    expect(repository.books.every((book) => book.intro.isNotEmpty), isTrue);
    expect(verse('Gospel of Thomas', 1, '114').english, contains('Mary'));
    expect(
      repository.chapter(Passage(id('Didache'), 1)).first.english,
      startsWith('There are two ways'),
    );
  });

  test('reads the five books made from scans and typed pages cleanly', () {
    const chapters = {
      'Apocalypse of Abraham': 32,
      '2 Baruch (Syriac Apocalypse)': 87,
      'Ascension of Isaiah': 11,
      'Acts of Peter': 43,
      'Pistis Sophia': 58,
    };
    final stray = RegExp(
      r'\^|\[\d+[ab]\]|THE APOCALYPSE OF BARUCH|Footnote|\bLegge\b|\d+\s*$',
    );
    chapters.forEach((name, count) {
      expect(repository.book(id(name)).chapters, count, reason: name);
      for (var chapter = 1; chapter <= count; chapter++) {
        final verses = repository.chapter(Passage(id(name), chapter));
        expect(verses, isNotEmpty, reason: '$name $chapter');
        for (final verse in verses) {
          expect(
            verse.english,
            isNot(matches(stray)),
            reason: '$name $chapter:${verse.label}',
          );
        }
      }
    });
    expect(
      verse('2 Baruch (Syriac Apocalypse)', 1, '2').english,
      startsWith('\u201cHast thou seen all that'),
    );
    expect(
      repository.chapter(Passage(id('Pistis Sophia'), 21)).first.heading,
      startsWith('The Second Document'),
    );
    expect(
      repository.chapter(Passage(id('Acts of Peter'), 42)).first.heading,
      'The Coptic fragment',
    );
    expect(repository.book(id('Pistis Sophia')).intro, contains('Horner'));
  });

  test(
    'reads the Twelve Patriarchs, 3 Enoch and the Acts of Andrew cleanly',
    () {
      const chapters = {
        'Testament of Reuben': 7,
        'Testament of Simeon': 9,
        'Testament of Levi': 19,
        'Testament of Judah': 26,
        'Testament of Issachar': 7,
        'Testament of Zebulun': 10,
        'Testament of Dan': 7,
        'Testament of Naphtali': 9,
        'Testament of Gad': 8,
        'Testament of Asher': 8,
        'Testament of Joseph': 20,
        'Testament of Benjamin': 12,
        '3 Enoch (Hebrew Book of Enoch)': 48,
        'Acts of Andrew (Gregory of Tours)': 41,
      };
      final stray = RegExp(r'\^|[*\u2022|~{}<>\\]|(^|\s)i(\s|$)');
      // Odeberg's lists of divine names are set in mixed capitals (SeDeQ).
      final mixed = RegExp(r'[a-z][A-Z]');
      chapters.forEach((name, count) {
        expect(repository.book(id(name)).chapters, count, reason: name);
        for (var chapter = 1; chapter <= count; chapter++) {
          final verses = repository.chapter(Passage(id(name), chapter));
          expect(verses, isNotEmpty, reason: '$name $chapter');
          for (final verse in verses) {
            expect(
              verse.english,
              isNot(matches(stray)),
              reason: '$name $chapter:${verse.label}',
            );
            if (!name.startsWith('3 Enoch')) {
              expect(
                verse.english,
                isNot(matches(mixed)),
                reason: '$name $chapter:${verse.label}',
              );
            }
            expect(verse.number, greaterThan(0), reason: '$name $chapter');
          }
        }
      });
      expect(
        verse('Testament of Reuben', 1, '1').english,
        startsWith('The copy of the Testament of Reuben'),
      );
      expect(
        verse('3 Enoch (Hebrew Book of Enoch)', 1, '1').english,
        startsWith('Rabbi Ishmael said'),
      );
      expect(
        repository
            .chapter(Passage(id('3 Enoch (Hebrew Book of Enoch)'), 22))
            .map((verse) => verse.label)
            .toList(),
        [for (var n = 1; n <= 35; n++) '$n'],
      );
      expect(
        repository
            .chapter(Passage(id('Acts of Andrew (Gregory of Tours)'), 1))
            .first
            .heading,
        "Gregory's prologue",
      );
      expect(
        repository.book(id('Testament of Levi')).intro,
        contains('Charles'),
      );
      expect(
        repository.books
            .where((book) => book.section == 'Twelve Patriarchs')
            .length,
        12,
      );
    },
  );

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

  test('reads typed references', () {
    final john = repository.reference('jn 3:16')!;
    expect((john.book, john.chapter, john.verse), (id('John'), 3, 16));
    expect(repository.reference('1 Cor 13')!.book, id('1 Corinthians'));
    expect(repository.reference('John 99'), isNull);
    expect(repository.reference('forty days'), isNull);
  });

  test('links people and places to verses', () {
    final verse = Passage(id('Exodus'), 4, 14);
    final aaron = repository.names(verse).firstWhere((n) => n.name == 'Aaron');
    expect(aaron.kind, 'Person');
    expect(aaron.summary, isNotEmpty);
    expect(repository.mentions(aaron).length, greaterThan(250));
    final paul = repository
        .names(Passage(id('Romans'), 1, 1))
        .firstWhere((n) => n.name == 'Paul');
    expect(
      repository.mentions(paul).map((v) => v.target.book),
      contains(id('Acts')),
    );
  });

  test('reading plans cover every chapter once', () {
    for (final plan in ReadingPlan.all) {
      final days = plan.schedule(repository.books, repository.chapterLengths);
      expect(days.length, plan.days);
      expect(days.every((day) => day.isNotEmpty), isTrue, reason: plan.key);
      // A plan set out by hand is checked on its own.
      if (plan.listing != null) continue;
      // Every chapter of the plan's books appears exactly once.
      final planned = [
        for (final day in days)
          for (final p in day) (p.book, p.chapter),
      ];
      final wanted = repository.books
          .where(
            (b) => plan.tracks.any(
              (runs) => runs.any((r) => b.id >= r.$1 && b.id <= r.$2),
            ),
          )
          .fold(0, (sum, b) => sum + b.chapters);
      expect(planned.length, wanted, reason: plan.key);
      expect(planned.toSet().length, wanted, reason: plan.key);
    }
  });

  test('a backup restores marks and rejects other text', () {
    final from = UserData(sqlite3.openInMemory());
    const verse = Passage(1, 1, 1);
    from.save(verse, const Mark(highlight: 2, note: 'hi'));
    final to = UserData(sqlite3.openInMemory());
    expect(to.restore(from.backup()).marks, 1);
    expect(to.mark(verse).note, 'hi');
    expect(() => to.restore('hello'), throwsFormatException);
    expect(
      () => to.restore('{"geckoBible":1,"marks":[[1]]}'),
      throwsFormatException,
    );
  });

  test('every verse the guide names exists', () {
    final references = [for (final feeling in feelings) ...feeling.references];
    for (final reference in references) {
      final passage = repository.reference(reference);
      expect(passage, isNotNull, reason: reference);
      expect(repository.verseText(passage!), isNotEmpty, reason: reference);
    }
  });

  test('reads feelings and signs of danger from typed words', () {
    expect(matchFeelings('Worried and alone').map((f) => f.name), [
      'Anxious',
      'Lonely',
    ]);
    expect(matchFeelings('I made dinner'), isEmpty);
    for (final text in ['thinking about suicide', "I don't want to be here"]) {
      expect(needsUrgentHelp(text), isTrue, reason: text);
    }
    expect(needsUrgentHelp('I am anxious about work'), isFalse);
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
    // The Apocrypha now has its Greek; 2 Esdras, which survives only in
    // Latin and other languages, has none.
    expect(verse('Tobit', 1, '1').language, OriginalLanguage.greek);
    expect(verse('Tobit', 1, '1').original, startsWith('ΒΙΒΛΟΣ'));
    expect(verse('2 Esdras', 1, '1').original, isNull);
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
