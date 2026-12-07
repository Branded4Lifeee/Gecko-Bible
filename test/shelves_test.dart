import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/data/user_data.dart';
import 'package:gecko_bible/library/library_screen.dart';
import 'package:gecko_bible/library/shelves/carousel.dart';
import 'package:gecko_bible/library/shelves/open_book.dart';
import 'package:gecko_bible/library/shelves/page.dart';
import 'package:gecko_bible/library/shelves/shelf_room.dart';
import 'package:gecko_bible/settings.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart';

import 'test_repository.dart';

void main() {
  late BibleRepository repository;
  setUpAll(() => repository = openTestRepository());
  tearDownAll(() => repository.close());

  group('the arrangement of the shelves', () {
    test('puts every book on a shelf once, in order, a section at a time', () {
      for (final width in [320.0, 390.0, 600.0]) {
        final items = arrange(repository.books, width);
        final shelved = [
          for (final item in items)
            if (item is ShelfRow) ...item.shelf.books.map((b) => b.book.id),
        ];
        // Every book once, and in a section they keep their order.
        expect(
          [...shelved]..sort(),
          [for (final book in repository.books) book.id]..sort(),
        );
        for (final section in {for (final b in repository.books) b.section}) {
          expect(
            [
              for (final id in shelved)
                if (repository.book(id).section == section) id,
            ],
            [
              for (final book in repository.books)
                if (book.section == section) book.id,
            ],
          );
        }
        // A heading comes before the first shelf of each section.
        String? heading;
        for (final item in items) {
          switch (item) {
            case SectionHeading(:final section):
              heading = section;
            case ShelfRow(:final shelf):
              expect(shelf.section, heading);
              for (final each in shelf.books) {
                expect(each.book.section, heading);
              }
          }
        }
      }
    });

    test('keeps each shelf inside its width', () {
      const width = 390.0;
      for (final item in arrange(repository.books, width)) {
        if (item is! ShelfRow) continue;
        for (final each in item.shelf.books) {
          expect(each.spine.left, greaterThanOrEqualTo(0));
          expect(each.spine.right, lessThanOrEqualTo(width));
        }
        // Books never overlap.
        final books = item.shelf.books;
        for (var i = 1; i < books.length; i++) {
          expect(books[i].spine.left, greaterThan(books[i - 1].spine.right));
        }
      }
    });

    test('names a shelf by the first and last of its books', () {
      final shelves = [
        for (final item in arrange(repository.books, 390))
          if (item is ShelfRow) item.shelf,
      ];
      expect(shelves.first.label, startsWith('Genesis to '));
      expect(shelves.length, inInclusiveRange(15, 40));
      final one = Shelf('x', [shelves.first.books.first]);
      expect(one.label, 'Genesis');
    });

    test('makes a thicker book of one with more chapters', () {
      final psalms = repository.book(19);
      final ruth = repository.book(8);
      expect(thickness(psalms), greaterThan(thickness(ruth)));
      expect(thickness(ruth), 23);
    });
  });

  group('the pages of a book', () {
    List<BookPage> pages(int book, int chapter, {double height = 752}) {
      return pagesOf(
        repository.book(book),
        chapter,
        repository.chapter(Passage(book, chapter)),
        height: height,
      );
    }

    test('hold every verse once and in order', () {
      for (final (book, chapter) in [
        (1, 1),
        (19, 119),
        (4, 7),
        (17, 8),
        (58, 1),
      ]) {
        final all = repository.chapter(Passage(book, chapter));
        final laid = [for (final page in pages(book, chapter)) ...page.verses];
        expect([for (final v in laid) v.ord], [for (final v in all) v.ord]);
      }
    });

    test('put more verses on a taller page', () {
      // The lettering in a test is not the phone's, so only compare.
      final tall = pages(1, 1, height: 3000);
      final short = pages(1, 1, height: 900);
      final verses = repository.chapter(const Passage(1, 1)).length;
      expect(tall.length, lessThan(verses));
      expect(short.length, greaterThanOrEqualTo(tall.length));
      expect(tall.first.verses.length, greaterThan(1));
    });

    test('shrink one verse that is too long rather than cut it off', () {
      final esther = pages(17, 8, height: 300);
      expect(esther.any((page) => page.scale < 1), isTrue);
      expect(esther.every((page) => page.scale >= .5), isTrue);
    });

    test('say which verses a page holds', () {
      final first = pages(1, 1).first;
      expect(
        first.title,
        first.verses.length == 1
            ? 'Genesis 1:1'
            : 'Genesis 1:1\u2013${first.verses.last.label}',
      );
      expect(first.passage.book, 1);
      expect(first.passage.chapter, 1);
      expect(first.passage.verse, 1);
      final single = pages(19, 119, height: 200).first;
      expect(single.title, 'Psalms 119:${single.verses.first.label}');
    });

    test('light the original only where the book has one', () {
      final genesis = pages(1, 1).first;
      expect(genesis.original, isNotNull);
      expect(genesis.rtl, isTrue);
      final john = pages(58, 1).first;
      expect(john.original, isNotNull);
      expect(john.rtl, isFalse);
      expect(john.language, OriginalLanguage.greek);
      final tobit = pages(40, 1).first;
      expect(tobit.original, isNotNull);
      expect(tobit.language, OriginalLanguage.greek);
      // 2 Esdras has no Greek, so nothing lights gold there.
      final esdras = pages(53, 1).first;
      expect(esdras.original, isNull);
      expect(esdras.goldTime, Duration.zero);
      expect(genesis.goldTime, greaterThan(esdras.goldTime));
      expect(genesis.blueTime.inMilliseconds, greaterThanOrEqualTo(1800));
    });

    test('open the book to its first chapter and go on into the next', () {
      final book = PageBook(repository, repository.book(31), height: 752);
      // Obadiah has one chapter.
      expect(book.has(0), isTrue);
      var count = 0;
      while (book.has(count)) {
        count++;
      }
      expect(count, greaterThan(0));
      expect(book.last(count - 1), isTrue);
      expect(book.last(0), count == 1);
      final psalms = PageBook(repository, repository.book(19), height: 752);
      var chapter = 1;
      var i = 0;
      while (chapter < 3) {
        chapter = psalms[i++].chapter;
      }
      expect(psalms[i - 1].chapter, 3);
    });
  });

  group('the row of covers', () {
    test('puts the front book in the middle and the others to each side', () {
      final front = carouselPose(0, 390, 240);
      expect(front.x, 390 / 2 + 5);
      expect(front.scale, 1.45);
      final left = carouselPose(-1, 390, 240),
          right = carouselPose(1, 390, 240);
      expect(left.x + right.x, closeTo(390, 1e-9));
      expect(left.yaw, closeTo(-right.yaw, 1e-9));
      expect(left.z, lessThan(front.z));
    });

    test('moves smoothly from one place to the next', () {
      var last = carouselPose(0, 390, 240).x;
      for (var i = 1; i <= 20; i++) {
        final x = carouselPose(i / 10, 390, 240).x;
        expect(x, greaterThan(last));
        last = x;
      }
    });

    test('slides a book on out of sight past the last place', () {
      expect(
        carouselPose(2.5, 390, 240).x,
        greaterThan(carouselPose(2, 390, 240).x),
      );
      expect(
        carouselPose(-3, 390, 240).x,
        lessThan(carouselPose(-2, 390, 240).x),
      );
    });
  });

  group('in the Library', () {
    Future<(Settings, List<Passage>, UserData)> open(
      WidgetTester tester, {
      bool shelves = true,
      bool still = false,
    }) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({'shelfLook': shelves});
      final settings = Settings(await SharedPreferences.getInstance());
      final userData = UserData(sqlite3.openInMemory());
      final went = <Passage>[];
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: still),
            child: child!,
          ),
          home: Scaffold(
            body: LibraryScreen(
              repository: repository,
              settings: settings,
              userData: userData,
              onGo: went.add,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return (settings, went, userData);
    }

    /// The rows of shelves, which are what takes a touch.
    final rows = find.byWidgetPredicate(
      (widget) =>
          widget.key is ValueKey &&
          '${(widget.key! as ValueKey).value}'.startsWith('shelf '),
    );

    /// Touches the spine of [id], which stands on the first shelf.
    Future<void> touch(WidgetTester tester, int id) async {
      await tester.ensureVisible(rows.first);
      await tester.pumpAndSettle();
      final first = arrange(repository.books, 390).whereType<ShelfRow>().first;
      final each = first.shelf.books.firstWhere((b) => b.book.id == id);
      await tester.tapAt(tester.getTopLeft(rows.first) + each.spine.center);
      await tester.pumpAndSettle();
    }

    testWidgets('shows the list until the shelves are chosen', (tester) async {
      final (settings, _, _) = await open(tester, shelves: false);
      expect(settings.shelfLook, isFalse);
      expect(find.text('Touch a book to take it down'), findsNothing);
      expect(find.byTooltip('Show books on shelves'), findsOneWidget);
      await tester.tap(find.byTooltip('Show books on shelves'));
      await tester.pumpAndSettle();
      expect(settings.shelfLook, isTrue);
      expect(find.text('Touch a book to take it down'), findsOneWidget);
      expect(find.byTooltip('Show the list'), findsOneWidget);
      await tester.tap(find.byTooltip('Show the list'));
      await tester.pumpAndSettle();
      expect(settings.shelfLook, isFalse);
      expect(find.text('Touch a book to take it down'), findsNothing);
    });

    testWidgets('lays out its shelves as far as they are scrolled', (
      tester,
    ) async {
      await open(tester);
      expect(find.text('Old Testament'), findsOneWidget);
      // A shelf far down is not built until it is near.
      expect(find.text('Sibylline Oracles'), findsNothing);
      await tester.fling(
        find.byType(CustomScrollView),
        const Offset(0, -20000),
        6000,
      );
      await tester.pumpAndSettle();
      expect(find.text('Old Testament'), findsNothing);
    });

    testWidgets('takes a book down, shows its cover and puts it back', (
      tester,
    ) async {
      final (_, went, _) = await open(tester);
      await touch(tester, 2);
      expect(find.text('Read Exodus'), findsOneWidget);
      expect(find.text('Written: ${repository.book(2).date}'), findsOneWidget);
      await tester.tap(find.byTooltip('Put it back'));
      await tester.pumpAndSettle();
      expect(find.text('Read Exodus'), findsNothing);
      expect(went, isEmpty);
      // The book is back, so it can be taken down again.
      await touch(tester, 2);
      expect(find.text('Read Exodus'), findsOneWidget);
    });

    testWidgets('reads a book from its cover', (tester) async {
      final (_, went, _) = await open(tester);
      await touch(tester, 2);
      await tester.tap(find.text('Read Exodus'));
      await tester.pumpAndSettle();
      expect(went.map((p) => (p.book, p.chapter)), [(2, 1)]);
      expect(find.text('Read Exodus'), findsNothing);
    });

    testWidgets('reads a chapter chosen on the cover', (tester) async {
      final (_, went, _) = await open(tester);
      await touch(tester, 2);
      // The cover also holds the book's facts and its introduction, so the
      // chapters may sit below the fold.
      final five = find.text('5').first;
      await tester.ensureVisible(five);
      await tester.pumpAndSettle();
      await tester.tap(five);
      await tester.pumpAndSettle();
      expect(went.map((p) => (p.book, p.chapter)), [(2, 5)]);
    });

    testWidgets('the back button puts the book back first', (tester) async {
      final (_, went, _) = await open(tester);
      await touch(tester, 2);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Read Exodus'), findsNothing);
      expect(went, isEmpty);
    });

    testWidgets('turns the book with a finger', (tester) async {
      await open(tester);
      await touch(tester, 2);
      await tester.dragFrom(const Offset(195, 200), const Offset(120, 0));
      await tester.pumpAndSettle();
      await tester.dragFrom(const Offset(195, 200), const Offset(-400, 0));
      await tester.pumpAndSettle();
      expect(find.text('Read Exodus'), findsOneWidget);
    });

    testWidgets('opens the book to a page and reads from there', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final (_, went, _) = await open(tester);
      await touch(tester, 2);
      expect(find.text('Open the book'), findsOneWidget);
      await tester.tap(find.text('Open the book'));
      await tester.pumpAndSettle();
      expect(find.text('Read from here'), findsOneWidget);
      expect(find.byType(OpenBook), findsOneWidget);
      final first = pagesOf(
        repository.book(2),
        1,
        repository.chapter(const Passage(2, 1)),
        height: 600,
      ).first;
      expect(find.bySemanticsLabel(RegExp('^Exodus 1:1')), findsOneWidget);
      expect(first.verses.first.label, '1');
      await tester.tap(find.text('Read from here'));
      await tester.pumpAndSettle();
      expect(went.map((p) => (p.book, p.chapter, p.verse)), [(2, 1, 1)]);
      handle.dispose();
    });

    testWidgets('turns the pages with a swipe', (tester) async {
      final handle = tester.ensureSemantics();
      final (_, went, _) = await open(tester);
      await touch(tester, 2);
      await tester.tap(find.text('Open the book'));
      await tester.pumpAndSettle();
      Finder page(int verse) =>
          find.bySemanticsLabel(RegExp('^Exodus 1:$verse'));
      expect(page(1), findsOneWidget);
      await tester.fling(find.byType(PageView), const Offset(-400, 0), 2000);
      await tester.pumpAndSettle();
      expect(page(1), findsNothing);
      await tester.tap(find.text('Read from here'));
      await tester.pumpAndSettle();
      expect(went.single.book, 2);
      expect(went.single.verse, greaterThan(1));
      handle.dispose();
    });

    testWidgets('tapping the page skips to the end of the lighting', (
      tester,
    ) async {
      await open(tester);
      await touch(tester, 2);
      await tester.tap(find.text('Open the book'));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 2500));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byType(PageView));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();
      expect(find.text('Read from here'), findsOneWidget);
    });

    testWidgets('the back button closes the book, then puts it away', (
      tester,
    ) async {
      final (_, went, _) = await open(tester);
      await touch(tester, 2);
      await tester.tap(find.text('Open the book'));
      await tester.pumpAndSettle();
      expect(find.text('Read from here'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Read from here'), findsNothing);
      expect(find.text('Open the book'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Open the book'), findsNothing);
      expect(went, isEmpty);
    });

    testWidgets('opens a book with no original, in English alone', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await open(tester);
      // Any book without an original will do; Tobit stands on the Apocrypha
      // shelf, so find its row.
      final all = arrange(repository.books, 390).whereType<ShelfRow>().toList();
      final row = all.firstWhere(
        (r) => r.shelf.books.any((b) => b.book.id == 40),
      );
      final each = row.shelf.books.firstWhere((b) => b.book.id == 40);
      final target = find.byKey(ValueKey('shelf ${row.shelf.label}'));
      final position = tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position;
      while (target.evaluate().isEmpty) {
        position.jumpTo(position.pixels + 400);
        await tester.pump();
      }
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tapAt(tester.getTopLeft(target) + each.spine.center);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open the book'));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel(RegExp('^Tobit 1:1')), findsOneWidget);
      handle.dispose();
    });

    Finder browse(String section) =>
        find.byTooltip('Browse the covers of $section');

    /// Opens the row of covers of a section, scrolling down to its heading.
    Future<void> browseSection(WidgetTester tester, String section) async {
      final position = tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position;
      while (browse(section).evaluate().isEmpty) {
        position.jumpTo(position.pixels + 400);
        await tester.pump();
      }
      await tester.ensureVisible(browse(section));
      await tester.pumpAndSettle();
      await tester.tap(browse(section));
      await tester.pumpAndSettle();
    }

    testWidgets('browses a section as a row of covers', (tester) async {
      await open(tester);
      await browseSection(tester, 'Old Testament');
      expect(find.text('Swipe to turn through the shelf'), findsOneWidget);
      expect(find.text('Genesis'), findsOneWidget);
      await tester.dragFrom(const Offset(195, 300), const Offset(-130, 0));
      await tester.pumpAndSettle();
      expect(find.text('Genesis'), findsNothing);
      expect(find.text('Exodus'), findsOneWidget);
      await tester.dragFrom(const Offset(195, 300), const Offset(130, 0));
      await tester.pumpAndSettle();
      expect(find.text('Genesis'), findsOneWidget);
      // The row does not run off its ends.
      await tester.dragFrom(const Offset(195, 300), const Offset(300, 0));
      await tester.pumpAndSettle();
      expect(find.text('Genesis'), findsOneWidget);
      await tester.tap(find.byTooltip('Back to the shelves'));
      await tester.pumpAndSettle();
      expect(find.text('Swipe to turn through the shelf'), findsNothing);
    });

    testWidgets('brings a book at the side to the front when touched', (
      tester,
    ) async {
      await open(tester);
      await browseSection(tester, 'New Testament');
      expect(find.text('Matthew'), findsOneWidget);
      await tester.tapAt(const Offset(195 + 159, 300));
      await tester.pumpAndSettle();
      expect(find.text('Mark'), findsOneWidget);
    });

    testWidgets('takes the front book down and reads from it', (tester) async {
      final (_, went, _) = await open(tester);
      await browseSection(tester, 'New Testament');
      await tester.tap(find.text('Take it down'));
      await tester.pumpAndSettle();
      expect(find.text('Read Matthew'), findsOneWidget);
      await tester.tap(find.byTooltip('Put it back'));
      await tester.pumpAndSettle();
      // Back to the row, with the book still in front.
      expect(find.text('Matthew'), findsOneWidget);
      await tester.tapAt(const Offset(195, 300));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Read Matthew'));
      await tester.pumpAndSettle();
      expect(went.map((p) => (p.book, p.chapter)), [(55, 1)]);
      // The row closes behind it.
      expect(find.text('Swipe to turn through the shelf'), findsNothing);
    });

    testWidgets('can be turned with a screen reader', (tester) async {
      final handle = tester.ensureSemantics();
      await open(tester);
      await browseSection(tester, 'Old Testament');
      final row = find.bySemanticsLabel('Covers of Old Testament');
      final data = tester.getSemantics(row);
      expect(data.value, 'Genesis');
      expect(data.increasedValue, 'Exodus');
      tester.semantics.increase(
        find.semantics.byLabel('Covers of Old Testament'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Exodus'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('has the book there at once when animations are off', (
      tester,
    ) async {
      final (_, went, _) = await open(tester, still: true);
      await tester.ensureVisible(rows.first);
      await tester.pump();
      final first = arrange(repository.books, 390).whereType<ShelfRow>().first;
      final each = first.shelf.books.firstWhere((b) => b.book.id == 2);
      await tester.tapAt(tester.getTopLeft(rows.first) + each.spine.center);
      await tester.pump();
      await tester.pump();
      expect(find.text('Read Exodus'), findsOneWidget);
      await tester.tap(find.text('Open the book'));
      await tester.pump();
      expect(find.text('Read from here'), findsOneWidget);
      await tester.tap(find.byTooltip('Close the book'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Read from here'), findsNothing);
      await tester.tap(find.byTooltip('Put it back'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Read Exodus'), findsNothing);
      expect(went, isEmpty);
    });

    testWidgets('names each book for a screen reader', (tester) async {
      final handle = tester.ensureSemantics();
      await open(tester);
      await tester.ensureVisible(rows.first);
      await tester.pumpAndSettle();
      expect(find.semantics.byLabel('Deuteronomy'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('shades the books outside a canon and marks what is read', (
      tester,
    ) async {
      final (_, _, userData) = await open(tester);
      userData.markRead(2, 1);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Protestant'));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
      expect(find.text('66 of 181 in the Protestant canon'), findsOneWidget);
      await tester.tap(find.text('All'));
      await tester.pumpAndSettle();
      expect(find.text('181 books'), findsOneWidget);
    });
  });
}
