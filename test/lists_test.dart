import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/data/progress.dart';
import 'package:gecko_bible/data/user_data.dart';
import 'package:gecko_bible/library/bookshelf_screen.dart';
import 'package:gecko_bible/lists/lists_screen.dart';
import 'package:gecko_bible/plans/plan_builder.dart';
import 'package:gecko_bible/settings.dart';
import 'package:gecko_bible/study/mark_bar.dart';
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

  Future<Settings> newSettings() async {
    SharedPreferences.setMockInitialValues({});
    return Settings(await SharedPreferences.getInstance());
  }

  UserData newData() => UserData(sqlite3.openInMemory());

  /// A small phone, where cramped layouts show themselves.
  Future<void> show(WidgetTester tester, Widget screen) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: screen));
    await tester.pumpAndSettle();
  }

  test('a list becomes things to hear and chapters to plan', () {
    final psalm = repository.reference('Psalm 117')!;
    final items = [
      const ListItem(58, 3, 16),
      const ListItem(58, 3),
      ListItem(psalm.book, psalm.chapter),
      const ListItem(33), // Micah
    ];
    expect(itemName(repository, items.first), 'John 3:16');
    expect(itemName(repository, items.last), repository.book(33).name);
    final heard = listPassages(repository, items);
    expect(heard, hasLength(3 + repository.book(33).chapters));
    expect(heard.first.verse, 16);
    expect(heard[1].verse, isNull);
    // John 3 is read once though the list names it twice.
    expect(
      listChapters(repository, items),
      hasLength(2 + repository.book(33).chapters),
    );
    final text = listText(repository, 'For Mom', items);
    expect(text, startsWith('For Mom\n\nJohn 3:16\n'));
    expect(text, contains(repository.verseText(verse)));
  });

  testWidgets('a verse goes into a list from under the verse', (tester) async {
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
    await tester.tap(find.byTooltip('Add to a list'));
    await tester.pumpAndSettle();
    expect(find.text('Add John 3:16 to a list'), findsOneWidget);
    await tester.tap(find.text('Read later'));
    await tester.pumpAndSettle();
    final list = data.lists().single;
    expect(list.name, 'Read later');
    expect(data.items(list.id), [const ListItem(58, 3, 16)]);

    // Unticking takes it out again.
    await tester.tap(find.widgetWithText(CheckboxListTile, 'Read later'));
    await tester.pumpAndSettle();
    expect(data.items(list.id), isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a list is heard, trimmed and made into a plan', (tester) async {
    final settings = await newSettings();
    final data = newData();
    final list = data.createList('For Mom');
    data.addItem(list, const ListItem(58, 3, 16));
    data.addItem(list, const ListItem(58, 14));
    List<Passage>? heard;
    await show(
      tester,
      ListsScreen(
        repository: repository,
        userData: data,
        settings: settings,
        onListen: (entries) => heard = entries,
      ),
    );
    await tester.tap(find.text('For Mom'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Listen to the list'));
    expect(heard, hasLength(2));

    await tester.tap(find.byTooltip('List options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Make a plan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start this plan'));
    await tester.pumpAndSettle();
    final plan = settings.followed.single;
    expect(plan.title, 'For Mom');
    expect(plan.chapters!.map((p) => p.chapter), [3, 14]);

    await tester.tap(find.byTooltip('Remove John 14'));
    await tester.pumpAndSettle();
    expect(data.items(list), [const ListItem(58, 3, 16)]);

    await tester.tap(find.byTooltip('List options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete list'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(data.lists(), isEmpty);
    expect(find.text('New list'), findsOneWidget);
    // The plan made from it stays.
    expect(settings.followed.single.title, 'For Mom');
    expect(tester.takeException(), isNull);
  });

  testWidgets('a plan of your own: choose books, then a pace', (tester) async {
    final settings = await newSettings();
    final data = newData();
    await show(
      tester,
      PlanBuilderScreen(
        repository: repository,
        settings: settings,
        userData: data,
        now: DateTime(2026, 12, 5),
      ),
    );
    expect(find.text('Choose something to read.'), findsOneWidget);
    final section = repository.book(58).section;
    await tester.scrollUntilVisible(
      find.text(section),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text(section));
    await tester.pumpAndSettle();
    final john = find.widgetWithText(CheckboxListTile, 'John');
    await tester.scrollUntilVisible(
      john,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(john);
    await tester.pumpAndSettle();
    expect(find.textContaining('21 chapters over'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Days'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Days'));
    await tester.pumpAndSettle();
    // Thirty days for 21 chapters would leave days empty.
    expect(find.textContaining('21 chapters over 21 days'), findsOneWidget);
    await tester.tap(find.text('Start this plan'));
    await tester.pumpAndSettle();

    final plan = settings.followed.single;
    expect(plan.title, 'John');
    expect(plan.days, 21);
    expect(settings.currentPlan!.key, plan.key);

    // Reading its first chapter ticks its first day.
    markChapterRead(repository, settings, data, 58, 1);
    expect(settings.daysRead(plan.key), {0});
    expect(tester.takeException(), isNull);
  });

  testWidgets('the bookshelf fills as books are read', (tester) async {
    final settings = await newSettings();
    final data = newData();
    await show(
      tester,
      BookshelfScreen(
        repository: repository,
        settings: settings,
        userData: data,
      ),
    );
    final total = repository.books.fold(0, (sum, b) => sum + b.chapters);
    expect(find.text('0 of $total chapters read'), findsOneWidget);

    final first = repository.books.first;
    await tester.tap(
      find.bySemanticsLabel(
        '${first.name}, 0 of ${first.chapters} chapters read',
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('I have read all of it'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('I have read all of it'));
    await tester.pumpAndSettle();
    expect(data.chaptersRead(), hasLength(first.chapters));
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(
      find.text('${first.chapters} of $total chapters read'),
      findsOneWidget,
    );
    expect(find.text('1 book of 200 finished'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
