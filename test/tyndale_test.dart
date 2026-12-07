import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/data/tyndale.dart';
import 'package:gecko_bible/data/user_data.dart';
import 'package:gecko_bible/study/living_panel.dart';
import 'package:gecko_bible/study/tyndale_text.dart';
import 'package:gecko_bible/study/tyndale_views.dart';
import 'package:sqlite3/sqlite3.dart';

import 'test_repository.dart';

void main() {
  late BibleRepository repository;
  setUpAll(() => repository = openTestRepository());
  tearDownAll(() => repository.close());

  TyndaleRepository tyndale() => repository.tyndale;

  group('the markup', () {
    test('splits a body into its blocks', () {
      final blocks = blocksOf('# Heading\nA line\n\n- one\n> said');
      expect(blocks.map((block) => block.kind), [
        BlockKind.heading,
        BlockKind.paragraph,
        BlockKind.item,
        BlockKind.quotation,
      ]);
      expect(blocks.first.text, 'Heading');
    });

    test('keeps the style of each run of words', () {
      final pieces = piecesOf(
        '<b>1:1</b> <q>In the beginning</q> and <i>more</i>',
      );
      expect(pieces.first.bold, isTrue);
      expect(
        pieces.firstWhere((p) => p.text == 'In the beginning').quoted,
        isTrue,
      );
      expect(pieces.last.italic, isTrue);
      expect(pieces.last.bold, isFalse);
    });

    test('turns a reference into a passage', () {
      final pieces = piecesOf('see <a r="2.6.20">Exod 6:20</a> and more');
      final link = pieces.singleWhere((piece) => piece.link != null);
      expect(link.text, 'Exod 6:20');
      expect(link.link!.book, 2);
      expect(link.link!.chapter, 6);
      expect(link.link!.verse, 20);
      expect(pieces.first.link, isNull);
      expect(pieces.last.link, isNull);
    });

    test('reads the escapes and the plain words', () {
      expect(plainOf('a &amp; b &lt;c&gt; <b>d</b>'), 'a & b <c> d');
    });
  });

  group('the data', () {
    test('is there, with the notes, introductions and articles', () {
      expect(tyndale().available, isTrue);
      expect(tyndale().articles(), hasLength(423));
      expect(tyndale().articles().where((a) => a.isPerson), hasLength(125));
    });

    test('every book of the Old and New Testaments has an introduction', () {
      for (final book in repository.books) {
        final intro = tyndale().intro(book.id);
        if (book.id >= 40 && book.id <= 54 || book.id > 81) {
          expect(intro, isNull, reason: book.name);
        } else {
          expect(intro, isNotNull, reason: book.name);
          expect(intro!.purpose, isNotEmpty, reason: book.name);
          expect(intro.body, isNotEmpty, reason: book.name);
        }
      }
    });

    test('finds the notes on Genesis 1:1, the verse alone first', () {
      final notes = tyndale().notesAt(const Passage(1, 1, 1));
      expect(notes, hasLength(2));
      expect(notes.first.isRange, isFalse);
      expect(notes.first.startsAt(const Passage(1, 1, 1)), isTrue);
      expect(notes.first.body, contains('In the beginning'));
      // The note on the wider stretch comes after, and says how far it goes.
      expect(notes.last.isRange, isTrue);
      expect(notes.last.label, '1:1–2:3');
    });

    test('a note covers only the verses it is about', () {
      final notes = tyndale().notesAt(const Passage(1, 1, 1));
      for (final note in notes) {
        expect(note.covers(const Passage(1, 1, 1)), isTrue);
      }
      expect(notes.first.covers(const Passage(1, 1, 2)), isFalse);
      expect(tyndale().notesAt(const Passage(1, 1, 3)).first.verse, 3);
    });

    test('a chapter on its own reads as its first verse', () {
      expect(
        tyndale().notesAt(const Passage(1, 1)).map((note) => note.body),
        tyndale().notesAt(const Passage(1, 1, 1)).map((note) => note.body),
      );
    });

    test('counts the notes that begin in a chapter', () {
      expect(tyndale().countIn(const Passage(58, 3)), greaterThan(10));
      expect(tyndale().countIn(const Passage(40, 1)), 0);
    });

    test('gives nothing for the Apocrypha', () {
      expect(tyndale().notesAt(const Passage(41, 1, 1)), isEmpty);
    });

    test('every reference in a note or an article leads to a real chapter', () {
      var checked = 0;
      void check(String body, String where) {
        for (final block in blocksOf(body)) {
          for (final piece in piecesOf(block.text)) {
            final link = piece.link;
            if (link == null) continue;
            checked++;
            final book = repository.book(link.book);
            expect(
              link.chapter,
              inInclusiveRange(1, book.chapters),
              reason: '$where: ${piece.text}',
            );
          }
        }
      }

      for (final book in repository.books) {
        final intro = tyndale().intro(book.id);
        if (intro != null) check(intro.body, 'intro ${book.name}');
      }
      for (final article in tyndale().articles()) {
        check(tyndale().body(article), article.title);
      }
      for (final id in [1, 19, 23, 40, 58, 60]) {
        for (
          var chapter = 1;
          chapter <= repository.book(id).chapters;
          chapter++
        ) {
          for (final note in tyndale().notesAt(Passage(id, chapter, 1))) {
            check(note.body, '${repository.book(id).name} $chapter');
          }
        }
      }
      expect(checked, greaterThan(500));
    });

    test('the credit gives the work, its makers and its licence', () {
      expect(
        tyndaleCredit,
        startsWith('Adapted from Tyndale Open Study Notes'),
      );
      expect(tyndaleCredit, contains('Tyndale House Publishers'));
      expect(tyndaleCredit, contains('CC BY-SA 4.0'));
      expect(tyndaleCredit, contains('tyndaleopenresources.com'));
    });
  });

  group('on the screen', () {
    Widget panel(Passage passage, List<Passage> picked) => MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: LivingPanel(
            repository: repository,
            passage: passage,
            userData: UserData(sqlite3.openInMemory()),
            onGo: picked.add,
          ),
        ),
      ),
    );

    testWidgets('a verse with notes has a Notes tab that shows them', (
      tester,
    ) async {
      await tester.pumpWidget(panel(const Passage(1, 1, 1), []));
      await tester.tap(find.widgetWithText(ChoiceChip, 'Notes'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('In the beginning God created', findRichText: true),
        findsOneWidget,
      );
      expect(find.textContaining('Tyndale House Publishers'), findsOneWidget);
      // The note on the wider stretch is folded away until it is asked for.
      final wider = find.text('On Genesis 1:1–2:3');
      expect(wider, findsOneWidget);
      const intro = 'These verses introduce the Pentateuch';
      expect(find.textContaining(intro, findRichText: true), findsNothing);
      await tester.ensureVisible(wider);
      await tester.pumpAndSettle();
      await tester.tap(wider);
      await tester.pumpAndSettle();
      expect(find.textContaining(intro, findRichText: true), findsOneWidget);
    });

    testWidgets('a reference in a note takes the reader there', (tester) async {
      final picked = <Passage>[];
      await tester.pumpWidget(panel(const Passage(1, 1, 1), picked));
      await tester.tap(find.widgetWithText(ChoiceChip, 'Notes'));
      await tester.pumpAndSettle();
      final target = piecesOf(
        tyndale().notesAt(const Passage(1, 1, 1)).first.body,
      ).firstWhere((piece) => piece.link != null);
      await tester.tapOnText(find.textRange.ofSubstring(target.text));
      await tester.pumpAndSettle();
      expect(picked, hasLength(1));
      expect(picked.single.book, target.link!.book);
      expect(picked.single.chapter, target.link!.chapter);
    });

    testWidgets('a verse with no note has no Notes tab', (tester) async {
      const passage = Passage(41, 1, 1);
      expect(tyndale().notesAt(passage), isEmpty);
      await tester.pumpWidget(panel(passage, []));
      expect(find.widgetWithText(ChoiceChip, 'Notes'), findsNothing);
    });

    testWidgets('the introduction shows its facts and the credit', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: TyndaleIntroScreen(
            repository: repository,
            book: repository.book(1),
          ),
        ),
      );
      expect(find.text('About Genesis'), findsOneWidget);
      expect(find.text('Purpose'), findsOneWidget);
      expect(find.text('Author'), findsOneWidget);
      expect(
        find.textContaining('Moses, according to tradition'),
        findsOneWidget,
      );
      await tester.dragUntilVisible(
        find.textContaining('Tyndale House Publishers'),
        find.byType(ListView),
        const Offset(0, -300),
      );
      expect(find.textContaining('CC BY-SA 4.0'), findsOneWidget);
    });

    testWidgets('the articles can be searched and read', (tester) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      Passage? popped;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async =>
                  popped = await Navigator.of(context).push<Passage>(
                    MaterialPageRoute(
                      builder: (_) => ArticlesScreen(repository: repository),
                    ),
                  ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('Themes and people'), findsWidgets);
      await tester.enterText(find.byType(TextField), 'aaron');
      await tester.pumpAndSettle();
      expect(find.text('Aaron'), findsOneWidget);
      expect(find.text('Person'), findsOneWidget);
      await tester.tap(find.text('Aaron'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Moses’ older brother'), findsOneWidget);
      await tester.tapOnText(find.textRange.ofSubstring('Exod 6:20'));
      await tester.pumpAndSettle();
      // Back through both screens, with the passage that was chosen.
      expect(popped?.book, 2);
      expect(popped?.chapter, 6);
      expect(popped?.verse, 20);
    });

    testWidgets('the filter keeps people or themes apart', (tester) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(home: ArticlesScreen(repository: repository)),
      );
      await tester.tap(find.widgetWithText(ChoiceChip, 'People'));
      await tester.pumpAndSettle();
      expect(find.text('Person'), findsWidgets);
      expect(find.text('Theme'), findsNothing);
      await tester.tap(find.widgetWithText(ChoiceChip, 'Themes'));
      await tester.pumpAndSettle();
      expect(find.text('Person'), findsNothing);
    });
  });
}
