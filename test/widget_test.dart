import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/app.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/data/user_data.dart';
import 'package:gecko_bible/reader/verse_tile.dart';
import 'package:gecko_bible/settings.dart';
import 'package:gecko_bible/ui/backdrop.dart';
import 'package:gecko_bible/ui/gallery_nav.dart';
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

  /// Opens the app, by default moving on from Today to the reader.
  Future<Settings> pump(WidgetTester tester, {bool read = true}) async {
    SharedPreferences.setMockInitialValues({});
    final settings = Settings(await SharedPreferences.getInstance());
    await tester.pumpWidget(
      GeckoBibleApp(
        repository: repository,
        settings: settings,
        userData: UserData(sqlite3.openInMemory()),
      ),
    );
    if (read) {
      await goTo(tester, 'Read');
    }
    return settings;
  }

  /// The large button on Today.
  final readNow = find.widgetWithText(FilledButton, 'Read');

  testWidgets('today leads on to the reader and back', (tester) async {
    await pump(tester, read: false);
    expect(find.text('Continue in\nGenesis 1'), findsOneWidget);
    await reach(tester, readNow);
    expect(find.text('Genesis 1'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Continue in\nGenesis 1'), findsOneWidget);
  });

  testWidgets('today starts a plan and keeps it moving', (tester) async {
    final settings = await pump(tester, read: false);
    await reach(tester, find.text('Start John'));
    expect(settings.activePlan, 'john');
    await reach(tester, find.text('Mark day read'));
    expect(settings.daysRead('john'), {0});
    expect(find.textContaining('Day 2 of 21'), findsOneWidget);
    await reach(tester, readNow);
    expect(find.textContaining(RegExp(r'^John \d+$')), findsOneWidget);
  });

  testWidgets('four places along the foot, and settings behind a gear', (
    tester,
  ) async {
    await pump(tester);
    for (final tab in ['Today', 'Read', 'Explore', 'Yours']) {
      expect(
        find.descendant(of: find.byType(GalleryNav), matching: find.text(tab)),
        findsOneWidget,
      );
    }
    await goTo(tester, 'Explore');
    for (final room in ['Every book', 'Study', 'Learn', 'Maps and time']) {
      expect(find.text(room), findsOneWidget);
    }
    await openRoom(tester, 'Learn');
    expect(find.text('Reading plans'), findsOneWidget);
    expect(find.text('Learn by heart'), findsOneWidget);
    expect(find.text('Topics'), findsNothing);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await goTo(tester, 'Yours');
    expect(find.text('Sermon notes'), findsOneWidget);
    expect(find.text('Sync between devices'), findsNothing);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Sync between devices'), findsOneWidget);
    expect(find.text('Back up and restore'), findsOneWidget);
  });

  testWidgets('Yours lists what was marked lately', (tester) async {
    await pump(tester);
    await tester.tap(find.textContaining('In the beginning God created'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byTooltip('Bookmark'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Bookmark'));
    await tester.pumpAndSettle();
    await goTo(tester, 'Yours');
    expect(find.text('Marked lately'), findsOneWidget);
    expect(find.text('Genesis 1:1'), findsOneWidget);
  });

  testWidgets('original text can be switched off and back on', (tester) async {
    final settings = await pump(tester);
    final english = find.textContaining('In the beginning God created');
    final original = find.text(
      repository.chapter(const Passage(1, 1)).first.original!,
    );
    expect(original, findsOneWidget);

    settings.showOriginal = false;
    await tester.pump();
    expect(original, findsNothing);
    expect(english, findsOneWidget);

    settings.showOriginal = true;
    await tester.pump();
    expect(original, findsOneWidget);
  });

  testWidgets('reading focus shows only the words', (tester) async {
    final settings = await pump(tester);
    final original = find.text(
      repository.chapter(const Passage(1, 1)).first.original!,
    );
    expect(original, findsOneWidget);

    settings.focusReading = true;
    await tester.pump();
    // The original line goes, but the words stay.
    expect(original, findsNothing);
    expect(find.textContaining('In the beginning God created'), findsOneWidget);
    // What was chosen before is kept and comes back.
    expect(settings.showOriginal, isTrue);

    settings.focusReading = false;
    await tester.pump();
    expect(original, findsOneWidget);
  });

  testWidgets('wider letters and the reading ruler', (tester) async {
    final settings = await pump(tester);
    TextStyle? words() => tester
        .widget<RichText>(
          find
              .byWidgetPredicate(
                (w) =>
                    w is RichText &&
                    w.text.toPlainText().contains('In the beginning God'),
              )
              .first,
        )
        .text
        .style;
    final letters = words()?.letterSpacing ?? 0;
    settings.widerLetters = true;
    await tester.pump();
    expect(words()!.letterSpacing, greaterThan(letters));
    expect(words()!.wordSpacing, greaterThan(0));

    expect(find.byKey(const ValueKey('reading-ruler')), findsNothing);
    settings.readingRuler = true;
    await tester.pump();
    // The band appears where the page is touched.
    await tester.tap(find.textContaining('In the beginning God created'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('reading-ruler')), findsOneWidget);
  });

  testWidgets('a chosen word is lit where the chapter uses it again', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.textContaining('In the beginning God created'));
    await tester.pumpAndSettle();
    final god = repository
        .wordsAt(const Passage(1, 1, 1))
        .firstWhere((w) => w.gloss.toLowerCase().contains('god'));
    final uses = repository.study.occurrences(god.strong);
    final again = {
      for (final use in uses)
        if (use.book == 1 && use.chapter == 1 && use.verse != 1) use.verse!,
    };
    expect(again, isNotEmpty);
    await tester.tap(find.text(god.text).first);
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Also in this chapter, lit in the text'),
      findsOneWidget,
    );
    final lit = tester
        .widgetList<VerseTile>(find.byType(VerseTile, skipOffstage: false))
        .where((tile) => tile.lit)
        .map((tile) => tile.verse.number)
        .toSet();
    expect(lit, isNotEmpty);
    expect(again.containsAll(lit), isTrue);
  });

  testWidgets('next chapter is shown and remembered', (tester) async {
    final settings = await pump(tester);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byTooltip('Next chapter'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Next chapter'));
    await tester.pumpAndSettle();
    expect(find.text('Genesis 2'), findsOneWidget);
    expect(settings.lastPassage.chapter, 2);
  });

  testWidgets('a bookmarked, highlighted verse is listed', (tester) async {
    await pump(tester);
    await tester.tap(find.textContaining('In the beginning God created'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byTooltip('Bookmark'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Bookmark'));
    await tester.ensureVisible(find.byTooltip('Green highlight'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Green highlight'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Notes and highlights'));
    await tester.pumpAndSettle();
    expect(find.text('Genesis 1:1'), findsOneWidget);
  });

  testWidgets('search opens the chosen verse', (tester) async {
    await pump(tester);
    await tester.tap(find.byTooltip('Search'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Jesus wept');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    // The verse may sit below the groups of suggestions, so scroll to it.
    await tester.scrollUntilVisible(
      find.text('John 11:35'),
      300,
      // The first is the list; a row of chips further down scrolls sideways.
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('John 11:35'));
    await tester.pumpAndSettle();
    expect(find.text('John 11'), findsOneWidget);
  });

  testWidgets('a typed reference jumps to the verse', (tester) async {
    await pump(tester);
    await tester.tap(find.byTooltip('Search'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Rom 8:28');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('Romans 8'), findsOneWidget);
  });

  testWidgets('a reading plan day can be ticked and opened', (tester) async {
    final settings = await pump(tester, read: false);
    await openMine(tester, 'Reading plans');
    await reach(tester, find.text('New Testament in 90 days'));
    await tester.tap(find.text('Mark read'));
    await tester.pumpAndSettle();
    expect(settings.daysRead('nt'), {0});
    expect(find.textContaining('Day 2 '), findsOneWidget);
    await tester.tap(find.text('1').last); // the square, not the ring
    await tester.pumpAndSettle();
    expect(find.text('Mark unread'), findsOneWidget);
    await tester.tap(find.textContaining(RegExp(r'^Matthew 1\D')).first);
    await tester.pumpAndSettle();
    expect(find.text('Matthew 1'), findsOneWidget);
  });

  testWidgets('books can be filtered by tradition', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Genesis 1'));
    await tester.pumpAndSettle();
    expect(find.text('Apostolic Fathers'), findsOneWidget);

    await tester.tap(find.byTooltip('Filter by tradition'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Protestant'));
    await tester.pumpAndSettle();
    expect(find.text('Apostolic Fathers'), findsNothing);
    expect(find.text('New Testament'), findsOneWidget);
  });

  testWidgets('a verse unfolds in place and a word opens its entry', (
    tester,
  ) async {
    await pump(tester);
    final verse = find.textContaining('In the beginning God created');
    await tester.tap(verse);
    await tester.pumpAndSettle();
    await tester.tap(find.text('he created'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Every use'));
    await tester.tap(find.text('Every use'));
    await tester.pumpAndSettle();
    expect(find.textContaining('used in'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.ensureVisible(verse);
    await tester.tap(verse);
    await tester.pumpAndSettle();
    expect(find.text('Every use'), findsNothing);
  });

  testWidgets('the guide finds a verse for a typed feeling', (tester) async {
    await pump(tester);
    await openStudy(tester, 'How are you?');
    await tester.enterText(find.byType(TextField), "I'm so anxious");
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.textContaining('988'), findsNothing);
    await tester.ensureVisible(find.text('Philippians 4:6'));
    await tester.tap(find.text('Philippians 4:6'));
    await tester.pumpAndSettle();
    expect(find.text('Philippians 4'), findsOneWidget);
  });

  testWidgets('the guide offers urgent help first', (tester) async {
    await pump(tester);
    await openStudy(tester, 'How are you?');
    await tester.enterText(find.byType(TextField), 'I want to die');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('Call 988'), findsOneWidget);
  });

  testWidgets('urgent help follows the country the phone is set to', (
    tester,
  ) async {
    tester.platformDispatcher.localeTestValue = const Locale('en', 'AU');
    addTearDown(tester.platformDispatcher.clearLocaleTestValue);
    await pump(tester);
    await openStudy(tester, 'How are you?');
    await tester.enterText(find.byType(TextField), 'I want to die');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('Call 13 11 14'), findsOneWidget);
    expect(find.text('Call 988'), findsNothing);

    await tester.ensureVisible(find.text('Lines in other countries'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lines in other countries'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Another country'), findsOneWidget);
  });

  testWidgets('an unlisted country is sent to local emergency help', (
    tester,
  ) async {
    tester.platformDispatcher.localeTestValue = const Locale('en', 'KE');
    addTearDown(tester.platformDispatcher.clearLocaleTestValue);
    await pump(tester);
    await openStudy(tester, 'How are you?');
    await tester.enterText(find.byType(TextField), 'I want to die');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('Call your local emergency number.'), findsOneWidget);
    expect(find.textContaining('988'), findsNothing);
  });

  testWidgets('compare shows Jude beside 1 Enoch', (tester) async {
    await pump(tester);
    await openStudy(tester, 'How are you?');
    await tester.ensureVisible(find.text("Why isn't Enoch in most Bibles?"));
    await tester.pumpAndSettle();
    await tester.tap(find.text("Why isn't Enoch in most Bibles?"));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Compare Jude and 1 Enoch'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Compare Jude and 1 Enoch'));
    await tester.pumpAndSettle();
    expect(find.text('Jude 1'), findsOneWidget);
    expect(find.textContaining('ten thousands of'), findsOneWidget);
    await tester.tap(find.text('Creation and Jubilees'));
    await tester.pumpAndSettle();
    expect(find.text('Jubilees 2'), findsOneWidget);
  });

  testWidgets('connect travels along a link and reads it', (tester) async {
    await pump(tester);
    await openStudy(tester, 'Connections');
    final first = repository.crossReferences(const Passage(1, 1, 1)).first;
    await tester.tap(find.text(first.label));
    await tester.pumpAndSettle();
    expect(find.text('Genesis 1:1'), findsWidgets); // the way back
    await tester.ensureVisible(find.text('Read in context'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Read in context'));
    await tester.pumpAndSettle();
    final book = repository.book(first.target.book).name;
    expect(find.text('$book ${first.target.chapter}'), findsOneWidget);
  });

  testWidgets('the library counts a canon and opens a book', (tester) async {
    await pump(tester);
    await openRoom(tester, 'Every book');
    await reach(tester, find.text('Protestant'));
    expect(find.text('66 of 232 in the Protestant canon'), findsOneWidget);
    await reach(tester, find.text('Exodus'));
    await tester.tap(find.text('3'));
    await tester.pumpAndSettle();
    expect(find.text('Exodus 3'), findsOneWidget);
  });
}
