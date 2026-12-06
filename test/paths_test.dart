import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/data/user_data.dart';
import 'package:gecko_bible/marks_screen.dart';
import 'package:gecko_bible/settings.dart';
import 'package:gecko_bible/study/paths_content.dart';
import 'package:gecko_bible/study/paths_screen.dart';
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

  Future<Settings> newSettings() async {
    SharedPreferences.setMockInitialValues({});
    return Settings(await SharedPreferences.getInstance());
  }

  UserData newData() => UserData(sqlite3.openInMemory());

  /// A small phone, where cramped layouts show themselves. Returns what the
  /// page was closed with.
  Future<List<Passage?>> show(WidgetTester tester, Widget screen) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final closed = <Passage?>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => closed.add(
              await Navigator.of(
                context,
              ).push<Passage>(MaterialPageRoute(builder: (_) => screen)),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return closed;
  }

  Future<void> press(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  test('every reading and thing to look into in a path exists', () {
    expect({
      for (final path in studyPaths) path.id,
    }, hasLength(studyPaths.length));
    for (final path in studyPaths) {
      expect(path.steps, isNotEmpty, reason: path.id);
      for (final step in path.steps) {
        final where = '${path.id}: ${step.title}';
        for (final reading in step.read) {
          expect(
            readingVerses(repository, reading),
            isNotEmpty,
            reason: '$where $reading',
          );
          // The last verse asked for is really there.
          final range = readingRange(repository, reading)!;
          if (range.to < 1000) {
            expect(
              readingVerses(repository, reading).last.number,
              range.to,
              reason: '$where $reading',
            );
          }
        }
        for (final look in step.looks) {
          switch (look) {
            case WordLook(:final strong):
              expect(
                repository.study.lexicon(strong),
                isNotNull,
                reason: '$where $strong',
              );
            case PlaceLook(:final name):
              expect(
                findPlace(repository, name),
                isNotNull,
                reason: '$where $name',
              );
            case CompareLook(:final first, :final second):
              expect(repository.reference(first), isNotNull, reason: where);
              expect(repository.reference(second), isNotNull, reason: where);
            case VerseLook(:final reference):
              expect(
                readingVerses(repository, reference),
                isNotEmpty,
                reason: '$where $reference',
              );
          }
        }
      }
    }
  });

  test('a reading is the verses asked for, with a heading from the start', () {
    final john = readingVerses(repository, 'John 1:1-18');
    expect(john, hasLength(18));
    expect(readingVerses(repository, 'John 3:16').single.number, 16);
    final psalm = readingVerses(repository, 'Psalms 51:1-12');
    expect(psalm.first.english, contains('Nathan'));
    expect(psalm.last.number, 12);
    expect(readingVerses(repository, 'Psalms 51:2-3'), hasLength(2));
    expect(readingVerses(repository, 'Nowhere 1'), isEmpty);
  });

  test('any book can be taken a chapter at a time', () {
    final genesis = findPath(repository, 'book.1')!;
    expect(genesis.title, 'Genesis, chapter by chapter');
    expect(genesis.steps, hasLength(50));
    expect(genesis.steps[2].read, ['Genesis 3']);
    final empty = [
      for (final book in repository.books)
        for (final step in bookPath(book).steps)
          if (readingVerses(repository, step.read.single).isEmpty)
            step.read.single,
    ];
    expect(empty, isEmpty);
    expect(findPath(repository, 'book.9999'), isNull);
    expect(findPath(repository, 'gone'), isNull);
    expect(findPath(repository, null), isNull);
  });

  testWidgets('a path is walked step by step and remembered', (tester) async {
    final settings = await newSettings();
    final data = newData();
    final path = findPath(repository, 'prayer')!;
    await show(
      tester,
      PathScreen(
        repository: repository,
        userData: data,
        settings: settings,
        path: path,
      ),
    );
    expect(find.text('0 of 6 done'), findsOneWidget);
    await press(tester, find.text('Start'));
    expect(settings.activePath, 'prayer');
    expect(find.text('Step 1 of 6'), findsOneWidget);
    expect(
      find.textContaining('Our Father', findRichText: true),
      findsOneWidget,
    );

    await tester.ensureVisible(find.byType(TextField));
    await tester.enterText(find.byType(TextField), 'Asking for forgiveness');
    await press(tester, find.text('Done, next step'));
    expect(find.text('Step 2 of 6'), findsOneWidget);
    expect(find.text('Asking for forgiveness'), findsNothing);
    expect(data.steps('prayer')[0]!.done, isTrue);
    expect(data.steps('prayer')[0]!.answer, 'Asking for forgiveness');
    expect(data.startedPaths(), {'prayer'});

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('1 of 6 done'), findsOneWidget);
    await press(tester, find.text('Continue'));
    expect(find.text('Step 2 of 6'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a related verse is shown without leaving the step', (
    tester,
  ) async {
    final settings = await newSettings();
    final closed = await show(
      tester,
      StepScreen(
        repository: repository,
        userData: newData(),
        settings: settings,
        path: findPath(repository, 'new')!,
        index: 0,
      ),
    );
    await press(tester, find.widgetWithText(ActionChip, 'Genesis 1:1'));
    expect(find.text('Open in the reader'), findsOneWidget);
    await tester.tap(find.text('Open in the reader'));
    await tester.pumpAndSettle();
    expect(closed.single!.book, 1);
    expect(closed.single!.verse, 1);
  });

  testWidgets('a reading opens in the reader through every page', (
    tester,
  ) async {
    final settings = await newSettings();
    final closed = await show(
      tester,
      PathsScreen(
        repository: repository,
        userData: newData(),
        settings: settings,
      ),
    );
    await press(tester, find.text('New to the Bible'));
    await press(tester, find.text('Start'));
    await press(tester, find.text('Open in reader'));
    expect(find.text('open'), findsOneWidget);
    expect(closed.single!.chapter, 1);
    expect(closed.single!.book, repository.reference('John 1')!.book);
  });

  testWidgets('every path page lays out on a small phone', (tester) async {
    final settings = await newSettings();
    final data = newData();
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final path in studyPaths) {
      for (var index = 0; index < path.steps.length; index++) {
        await tester.pumpWidget(
          MaterialApp(
            home: StepScreen(
              key: ValueKey('${path.id}$index'),
              repository: repository,
              userData: data,
              settings: settings,
              path: path,
              index: index,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '${path.id} $index');
      }
    }
  });

  testWidgets('what was written is kept with the notes', (tester) async {
    final settings = await newSettings();
    final data = newData()
      ..saveStep('david', 0, answer: 'Seen from inside')
      ..saveStep('gone', 0, answer: 'From a path no longer here');
    await show(
      tester,
      MarksScreen(repository: repository, userData: data, settings: settings),
    );
    expect(find.text('Study answers'), findsOneWidget);
    expect(find.textContaining('Seen from inside'), findsOneWidget);
    expect(find.textContaining('no longer here'), findsNothing);
    await press(tester, find.text('Chosen from the sheep'));
    expect(find.text('Seen from inside'), findsOneWidget);

    // Backups carry answers along.
    final copy = newData()..restore(data.backup());
    expect(copy.steps('david')[0]!.answer, 'Seen from inside');
  });

  testWidgets('a step fits a small phone with very large words', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final settings = await newSettings();
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: StepScreen(
          repository: repository,
          userData: newData(),
          settings: settings,
          path: studyPaths.first,
          index: 0,
        ),
      ),
    );
    await tester.pumpAndSettle();
    // Anything that ran off the side would fail the test by itself.
    expect(find.text('Open in reader'), findsWidgets);
  });
}
