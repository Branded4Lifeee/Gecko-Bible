import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/data/user_data.dart';
import 'package:gecko_bible/library/library_screen.dart';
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
      await tester.tap(find.text('5').first);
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
