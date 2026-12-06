import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/data/user_data.dart';
import 'package:gecko_bible/library/library_screen.dart';
import 'package:gecko_bible/library/shelves/page.dart';
import 'package:gecko_bible/library/shelves/shelf_room.dart';
import 'package:gecko_bible/settings.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart';

import 'test_repository.dart';

/// The shelf features on a small screen with the largest text, which is where
/// a layout that is too tight shows.
void main() {
  late BibleRepository repository;
  setUpAll(() => repository = openTestRepository());
  tearDownAll(() => repository.close());

  const width = 320.0;

  Future<void> open(WidgetTester tester, {double text = 2}) async {
    tester.view.physicalSize = const Size(width, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({'shelfLook': true});
    final settings = Settings(await SharedPreferences.getInstance());
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(text)),
          child: child!,
        ),
        home: Scaffold(
          body: LibraryScreen(
            repository: repository,
            settings: settings,
            userData: UserData(sqlite3.openInMemory()),
            onGo: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> touch(WidgetTester tester, int id) async {
    final rows = find.byWidgetPredicate(
      (widget) =>
          widget.key is ValueKey &&
          '${(widget.key! as ValueKey).value}'.startsWith('shelf '),
    );
    final position = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position;
    while (rows.evaluate().isEmpty) {
      position.jumpTo(position.pixels + 200);
      await tester.pump();
    }
    await tester.ensureVisible(rows.first);
    await tester.pumpAndSettle();
    final first = arrange(repository.books, width).whereType<ShelfRow>().first;
    final each = first.shelf.books.firstWhere((b) => b.book.id == id);
    await tester.tapAt(tester.getTopLeft(rows.first) + each.spine.center);
    await tester.pumpAndSettle();
  }

  for (final text in [1.0, 2.0]) {
    testWidgets('shelves, cover, open book and row at ${text}x text', (
      tester,
    ) async {
      await open(tester, text: text);
      // The shelves, with the heading buttons.
      await touch(tester, 1);
      // The cover, with its buttons and the chapter list below.
      expect(find.text('Open the book'), findsOneWidget);
      await tester.dragFrom(const Offset(160, 500), const Offset(0, -300));
      await tester.pumpAndSettle();
      await tester.dragFrom(const Offset(160, 400), const Offset(0, 300));
      await tester.pumpAndSettle();
      // The book open to a page.
      await tester.tap(find.text('Open the book'));
      await tester.pumpAndSettle();
      expect(find.text('Read from here'), findsOneWidget);
      await tester.fling(find.byType(PageView), const Offset(-300, 0), 2000);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Close the book'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Put it back'));
      await tester.pumpAndSettle();
      // The row of covers.
      final browse = find.byTooltip('Browse the covers of Old Testament');
      final position = tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position;
      position.jumpTo(0);
      await tester.pump();
      while (browse.evaluate().isEmpty) {
        position.jumpTo(position.pixels + 150);
        await tester.pump();
      }
      await tester.ensureVisible(browse);
      await tester.pumpAndSettle();
      await tester.tap(browse);
      await tester.pumpAndSettle();
      expect(find.text('Swipe to turn through the shelf'), findsOneWidget);
      await tester.dragFrom(const Offset(160, 250), const Offset(-130, 0));
      await tester.pumpAndSettle();
      // The words under the row are reached by scrolling the page.
      final take = find.text('Take it down', skipOffstage: false);
      await tester.ensureVisible(take);
      await tester.pumpAndSettle();
      await tester.tap(take);
      await tester.pumpAndSettle();
      expect(find.text('Open the book'), findsOneWidget);
    });
  }

  test('every page fits whole on a small screen', () {
    // A 320 wide screen leaves a page 292 wide, and a page is drawn at 362.
    const scale = 292 / pageWidth;
    final height = (568 - 24 - 56 - 76) / scale;
    for (final id in [1, 19, 58, 40, 17]) {
      final book = repository.book(id);
      for (var chapter = 1; chapter <= book.chapters.clamp(1, 3); chapter++) {
        final pages = pagesOf(
          book,
          chapter,
          repository.chapter(Passage(id, chapter)),
          height: height,
        );
        expect(pages, isNotEmpty);
        expect(
          pages.every((p) => p.verses.isNotEmpty && p.scale >= .5),
          isTrue,
        );
      }
    }
  });
}
