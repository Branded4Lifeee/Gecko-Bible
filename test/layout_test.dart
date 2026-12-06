import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/app.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/data/layout.dart';
import 'package:gecko_bible/data/user_data.dart';
import 'package:gecko_bible/settings.dart';
import 'package:gecko_bible/ui/backdrop.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart';

import 'nav.dart';
import 'test_repository.dart';

void main() {
  late BibleRepository repository;
  setUpAll(() {
    Backdrop.animate = false;
    repository = openTestRepository();
  });
  tearDownAll(() => repository.close());

  Verse verse(Passage chapter, String label) =>
      repository.chapter(chapter).firstWhere((v) => v.label == label);

  group('the layout data', () {
    test('sets a psalm in lines, with Selah at the right', () {
      const psalm = Passage(19, 3);
      final setting = repository.setting(psalm);
      expect(setting.inLines, isTrue);
      final second = verse(psalm, '2');
      final lines = setting.of(second.ord).lines(second.english);
      expect([for (final line in lines) line.level], [1, 2, 7]);
      expect(
        second.english.substring(lines[0].from, lines[0].to),
        'Many say of me,',
      );
      expect(second.english.substring(lines[2].from, lines[2].to), 'Selah');
      expect(lines[1].indent, 1);
      expect(lines[2].atRight, isTrue);
    });

    test(
      'keeps prose as running text, with a gap where a paragraph starts',
      () {
        const genesis = Passage(1, 1);
        final setting = repository.setting(genesis);
        final third = verse(genesis, '3');
        expect(setting.of(third.ord).lines(third.english), isEmpty);
        expect(setting.of(third.ord).gap, isTrue);
        // Verse 27 is poetry, so part of the chapter is set in lines.
        final made = verse(genesis, '27');
        expect(setting.of(made.ord).lines(made.english).length, greaterThan(1));
        expect(repository.setting(const Passage(72, 1)).inLines, isFalse);
      },
    );

    test('puts each footnote after the word it belongs to', () {
      const genesis = Passage(1, 1);
      final third = verse(genesis, '3');
      final notes = repository.setting(genesis).of(third.ord).notes;
      expect(notes, hasLength(1));
      expect(notes.single.text, 'Cited in 2 Corinthians 4:6');
      expect(third.english.substring(0, notes.single.at), endsWith('light,”'));
    });

    test('is consistent with the text of every verse', () {
      var notes = 0;
      var laidOut = 0;
      for (final book in repository.books) {
        if (book.id > 81) continue;
        for (var chapter = 1; chapter <= book.chapters; chapter++) {
          final passage = Passage(book.id, chapter);
          final setting = repository.setting(passage);
          for (final verse in repository.chapter(passage)) {
            final each = setting.of(verse.ord);
            final text = verse.english;
            var previous = -1;
            for (final (start, level) in each.starts) {
              expect(
                start,
                greaterThan(previous),
                reason: '$passage ${verse.label}',
              );
              expect(start, lessThanOrEqualTo(text.length));
              expect(const {0, 1, 2, 3, 4, 7, 8}, contains(level));
              previous = start;
            }
            if (each.starts.isNotEmpty) {
              expect(
                each.starts.first.$1,
                0,
                reason: '$passage ${verse.label}',
              );
              laidOut++;
            }
            for (final note in each.notes) {
              expect(note.at, inInclusiveRange(0, text.length));
              expect(note.text, isNotEmpty);
              notes++;
            }
          }
        }
      }
      expect(notes, 4846);
      expect(laidOut, greaterThan(11000));
    });

    test('letters notes a to z and then aa, ab and so on', () {
      expect(VerseSetting.letter(0), 'a');
      expect(VerseSetting.letter(25), 'z');
      expect(VerseSetting.letter(26), 'aa');
      expect(VerseSetting.letter(27), 'ab');
    });
  });

  group('in the reader', () {
    Future<Settings> read(
      WidgetTester tester,
      Passage passage, {
      Map<String, Object> more = const {},
    }) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({
        'book': passage.book,
        'chapter': passage.chapter,
        'showOriginal': false,
        'showArt': false,
        ...more,
      });
      final settings = Settings(await SharedPreferences.getInstance());
      await tester.pumpWidget(
        GeckoBibleApp(
          repository: repository,
          settings: settings,
          userData: UserData(sqlite3.openInMemory()),
        ),
      );
      await tester.pumpAndSettle();
      await goTo(tester, 'Read');
      return settings;
    }

    Finder mark(String letter) => find.byWidgetPredicate(
      (widget) =>
          widget is Semantics && widget.properties.label == 'Footnote $letter',
    );

    testWidgets('a footnote mark opens its note and closes it again', (
      tester,
    ) async {
      await read(tester, const Passage(19, 3));
      const note = 'Selah or Interlude is probably a musical or literary term';
      expect(mark('a'), findsOneWidget);
      expect(find.textContaining(note), findsNothing);
      await tester.tap(mark('a'));
      await tester.pumpAndSettle();
      expect(find.textContaining(note), findsOneWidget);
      await tester.tap(find.textContaining(note));
      await tester.pumpAndSettle();
      expect(find.textContaining(note), findsNothing);
    });

    testWidgets('poetry is set in lines', (tester) async {
      await read(tester, const Passage(19, 3));
      expect(find.textContaining('Many say of me,'), findsOneWidget);
      expect(find.textContaining('Many say of me, “God'), findsNothing);
      expect(find.text('Selah', findRichText: true), findsWidgets);
    });

    testWidgets('prose runs on with its number in front', (tester) async {
      await read(tester, const Passage(1, 1));
      expect(
        find.textContaining('3  And God said, “Let there be light,”'),
        findsOneWidget,
      );
    });

    testWidgets('the marks can be switched off in the display sheet', (
      tester,
    ) async {
      final settings = await read(tester, const Passage(19, 3));
      expect(mark('a'), findsOneWidget);
      settings.showNotes = false;
      await tester.pumpAndSettle();
      expect(mark('a'), findsNothing);
      expect(find.textContaining('Many say of me,'), findsOneWidget);
    });
  });
}
