import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/data/user_data.dart';
import 'package:gecko_bible/memory/memory_screen.dart';
import 'package:gecko_bible/settings.dart';
import 'package:gecko_bible/study/mark_bar.dart';
import 'package:gecko_bible/today/today_screen.dart';
import 'package:gecko_bible/ui/backdrop.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart';

import 'test_repository.dart';

void main() {
  late BibleRepository repository;
  setUpAll(() {
    Backdrop.animate = false;
    repository = openTestRepository();
  });
  tearDownAll(() => repository.close());

  const verse = Passage(58, 3, 16);
  final today = DateTime(2026, 12, 5);

  UserData newData() => UserData(sqlite3.openInMemory());

  Future<void> show(WidgetTester tester, Widget screen) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: screen));
    await tester.pumpAndSettle();
  }

  Future<void> press(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  test('words are left out here and there, never short ones', () {
    final text = repository.verseText(verse);
    final gaps = gapsIn(text);
    expect(gaps.length, inInclusiveRange(2, 6));
    for (final gap in gaps) {
      expect(gap[0]!.length, greaterThanOrEqualTo(3));
    }
    for (var i = 1; i < gaps.length; i++) {
      expect(gaps[i].start, greaterThan(gaps[i - 1].end));
    }
    expect(gapsIn('Go on, so it is.'), isEmpty);
    expect(gapsIn('Rejoice.'), hasLength(1));
  });

  test('first letters keep the punctuation', () {
    expect(initials("Jesus wept. “I'm here,” he said."), "J w. “I h,” h s.");
  });

  testWidgets('a verse is learned from first reading to recall', (
    tester,
  ) async {
    final data = newData();
    await show(
      tester,
      MemoryScreen(repository: repository, userData: data, now: today),
    );
    await press(tester, find.widgetWithText(ActionChip, 'John 3:16'));
    expect(find.text('1 verse to practice'), findsOneWidget);
    await press(tester, find.widgetWithText(FilledButton, 'Practice'));

    final text = repository.verseText(data.memories().single.passage);
    expect(find.text(text), findsOneWidget);
    await press(tester, find.text('Test me'));
    final words = [for (final gap in gapsIn(text)) gap[0]!];
    // The last word first is not accepted.
    if (words.first.toLowerCase() != words.last.toLowerCase()) {
      await press(tester, find.widgetWithText(ActionChip, words.last).first);
      expect(find.text('Not that one. Try another.'), findsOneWidget);
    }
    for (final word in words) {
      await press(tester, find.widgetWithText(ActionChip, word).first);
    }
    expect(find.text('All filled.'), findsOneWidget);
    await press(tester, find.text('Say it from memory'));
    expect(find.text(text), findsNothing);
    await press(tester, find.text('Show first letters'));
    expect(find.text(initials(text)), findsOneWidget);
    await press(tester, find.text('Check'));
    expect(find.text(text), findsOneWidget);
    await press(tester, find.text('Got it'));
    expect(find.text('You knew 1 of 1.'), findsOneWidget);
    expect(data.memories().single.box, 1);
    expect(data.memories().single.due, dayNumber(today) + 1);

    await press(tester, find.text('Back'));
    expect(find.text('Nothing is due today'), findsOneWidget);
    expect(find.textContaining('Tomorrow'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a forgotten verse starts over, and a verse can be dropped', (
    tester,
  ) async {
    final data = newData()..learn(verse, now: today);
    for (var i = 0; i < 3; i++) {
      data.practised(data.memories().single, knew: true, now: today);
    }
    await show(
      tester,
      MemoryScreen(repository: repository, userData: data, now: today),
    );
    // Well known verses go straight to recall.
    await press(tester, find.text('Practice anyway'));
    expect(find.text('Test me'), findsNothing);
    await press(tester, find.text('Check'));
    await press(tester, find.text('Not yet'));
    expect(find.text('You knew 0 of 1.'), findsOneWidget);
    expect(data.memories().single.box, 0);
    await press(tester, find.text('Back'));

    await press(tester, find.byTooltip('More for John 3:16'));
    await press(tester, find.text('Stop learning'));
    expect(data.memories(), isEmpty);
    expect(find.byType(ActionChip), findsNWidgets(starterVerses.length));
  });

  testWidgets('a verse is chosen for learning from under it', (tester) async {
    final data = newData();
    await show(
      tester,
      Scaffold(
        body: MarkBar(
          userData: data,
          passage: verse,
          quote: 'For God so loved\n— John 3:16',
        ),
      ),
    );
    await press(tester, find.byTooltip('Learn by heart'));
    expect(data.isLearning(verse), isTrue);
    await press(tester, find.byTooltip('Stop learning this verse'));
    expect(data.isLearning(verse), isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Today shows what there is to study', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final settings = Settings(await SharedPreferences.getInstance());
    final data = newData();
    final passages = <Passage>[];
    await show(
      tester,
      Scaffold(
        body: TodayScreen(
          repository: repository,
          settings: settings,
          userData: data,
          onGo: passages.add,
          onResume: () {},
          now: today,
        ),
      ),
    );
    expect(find.text('STUDY'), findsNothing);
    expect(find.text('Paths'), findsOneWidget);
    expect(find.text('Learn'), findsOneWidget);

    data.learn(verse, now: today);
    settings.activePath = 'david';
    await tester.pumpAndSettle();
    expect(find.text('STUDY'), findsOneWidget);
    expect(find.text('1 verse to practice'), findsOneWidget);
    expect(find.text('David  ·  step 1 of 6'), findsOneWidget);
    await press(tester, find.text('Continue your study'));
    expect(find.text('Step 1 of 6'), findsOneWidget);
    await press(tester, find.text('Open in reader'));
    expect(passages.single.chapter, 16);

    // A finished path is no longer offered.
    for (var i = 0; i < 6; i++) {
      data.saveStep('david', i, done: true);
    }
    await tester.pumpAndSettle();
    expect(find.text('Continue your study'), findsNothing);
    await tester.ensureVisible(find.text('About'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
