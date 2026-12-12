import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/app.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/data/user_data.dart';
import 'package:gecko_bible/home_widgets/daily_verses.dart';
import 'package:gecko_bible/home_widgets/home_widgets.dart';
import 'package:gecko_bible/home_widgets/widget_look.dart';
import 'package:gecko_bible/search_screen.dart';
import 'package:gecko_bible/settings.dart';
import 'package:gecko_bible/theme.dart';
import 'package:gecko_bible/ui/backdrop.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart';

import 'nav.dart';
import 'test_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late BibleRepository repository;
  setUpAll(() {
    Backdrop.animate = false;
    repository = openTestRepository();
  });
  tearDownAll(() => repository.close());
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<Settings> newSettings() async =>
      Settings(await SharedPreferences.getInstance());

  test('every daily verse is found and reads on its own', () {
    final cards = verseCards(repository);
    expect(cards.length, dailyVerses.length);
    expect({for (final card in cards) card['ref']}.length, cards.length);
    for (final card in cards) {
      final text = card['text']! as String;
      final reason = '${card['ref']}: $text';
      expect(text.length, inInclusiveRange(15, 300), reason: reason);
      expect(RegExp('^[a-z]').hasMatch(text), isFalse, reason: reason);
      expect('“'.allMatches(text).length, '”'.allMatches(text).length);
    }
    // Neighbouring days come from different books.
    for (var day = 1; day < cards.length; day++) {
      expect(cards[day]['book'], isNot(cards[day - 1]['book']));
    }
  });

  test('stray quotation marks are dropped, apostrophes kept', () {
    expect(standAlone('only be still.”'), '…only be still.');
    expect(standAlone('He said, “Go.'), 'He said, Go.');
    expect(standAlone('“Come,” says God’s word.'), '“Come,” says God’s word.');
    expect(standAlone('“‘Love him.’ Then more.'), '‘Love him.’ Then more.');
    expect(standAlone('Peace be yours.’'), 'Peace be yours.');
  });

  test('the content follows the theme, the place and the plan', () async {
    final settings = await newSettings();
    final widgets = HomeWidgets(repository, settings);
    expect(widgets.content()['theme'], 'dark');
    expect(widgets.content()['plan'], isNull);

    settings.appearance = Appearance.sepia;
    settings.rememberPassage(const Passage(58, 3));
    settings.activePlan = 'john';
    settings.setDayRead('john', 0, true);
    final content = widgets.content();
    expect(content['theme'], 'sepia');
    final resume = content['resume']! as Map;
    expect(resume['title'], 'John');
    expect(resume['detail'], 'Chapter 3 of 21');
    expect(resume['text'], startsWith('Now there was a man'));
    expect(resume['percent'], 14);
    final plan = content['plan']! as Map;
    expect((plan['key'], plan['done'], plan['total']), ('john', 1, 21));
    final upcoming = (plan['upcoming'] as List).cast<Map>();
    expect(upcoming, hasLength(20));
    final today = upcoming.first;
    expect(today['day'], 1);
    expect(today['detail'], startsWith('Day 2 of 21, about '));
    expect(today['readings'], 'John 2');
    expect(today['seals'], 'dtooooo');
    expect((today['book'], today['chapter']), (58, 2));
    // The days after it count the ones before as read by then.
    expect(upcoming[1]['seals'], 'ddtoooo');
    expect(upcoming.last['seals'], 'ddddddt');

    for (var day = 0; day < 21; day++) {
      settings.setDayRead('john', day, true);
    }
    final done = widgets.content()['plan']! as Map;
    expect(done['done'], 21);
    expect(done['upcoming'], isEmpty);
  });

  test('a long plan hands over a month at a time', () async {
    final settings = await newSettings();
    settings.activePlan = 'bible';
    final plan = HomeWidgets(repository, settings).content()['plan']! as Map;
    expect(plan['upcoming'], hasLength(30));
  });

  test('a verse is split for its first letter only at a sentence', () {
    expect(illuminate('For God so loved'), (
      initial: 'F',
      rest: 'or God so loved',
    ));
    expect(illuminate('“Come to me.”'), (initial: 'C', rest: 'ome to me.”'));
    expect(illuminate('I am the way'), (initial: 'I', rest: 'am the way'));
    expect(illuminate('…only be still.'), (
      initial: '',
      rest: '…only be still.',
    ));
  });

  test('the verses being learned are handed over soonest due first', () async {
    final settings = await newSettings();
    final userData = UserData(sqlite3.openInMemory());
    final widgets = HomeWidgets(repository, settings, userData: userData);
    // Nothing is learned yet, and without a store of them nothing is sent.
    expect(widgets.content()['memory'], isEmpty);
    expect(HomeWidgets(repository, settings).content()['memory'], isEmpty);

    final day = DateTime(2026, 12, 8);
    userData.learn(const Passage(58, 3, 16), now: day);
    userData.learn(
      const Passage(19, 23, 1),
      now: day.add(const Duration(days: 2)),
    );
    final cards = widgets.content()['memory']! as List;
    expect(cards, hasLength(2));
    final first = cards.first as Map;
    expect(first['ref'], 'John 3:16');
    expect(first['text'], contains('For God so loved the world'));
    expect(first['book'], 58);
    expect(first['chapter'], 3);
    expect(first['verse'], 16);
    // The day it is due is a plain day number, as the widget compares it.
    expect(first['due'], dayNumber(day));
    expect((cards.last as Map)['due'], dayNumber(day) + 2);
    expect((first['initial'] as String) + (first['rest'] as String), isNot(''));
    // Only so many go to the widget.
    for (var verse = 1; verse <= 20; verse++) {
      userData.learn(Passage(19, 119, verse), now: day);
    }
    expect(widgets.content()['memory']! as List, hasLength(12));
  });

  test('each widget keeps its own look and the words it needs', () async {
    final settings = await newSettings();
    final widgets = HomeWidgets(repository, settings);
    expect(widgets.content()['looks'], {
      'verse': 'art',
      'continue': 'art',
      'plan': 'art',
      'memory': 'art',
    });
    settings.setWidgetLook(WidgetKind.resume, WidgetLook.words);
    settings.rememberPassage(const Passage(1, 1));
    final content = widgets.content();
    expect((content['looks'] as Map)['continue'], 'words');
    expect((content['looks'] as Map)['verse'], 'art');
    final resume = content['resume']! as Map;
    expect(resume['short'], 'Genesis 1');
    expect(resume['of'], 'of 50 chapters');
    expect((resume['original'] as String).split(' '), hasLength(3));
    final verses = (content['verses']! as List).cast<Map>();
    for (final verse in verses) {
      expect('${verse['initial']}'.length, lessThanOrEqualTo(1));
    }
    expect(verses.where((verse) => verse['original'] != ''), isNotEmpty);
  });

  test('days ticked on the widget are recorded', () async {
    final settings = await newSettings();
    final widgets = HomeWidgets(repository, settings);
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(HomeWidgets.channel, (call) async {
      if (call.method != 'ticks') return null;
      return [
        {'plan': 'john', 'day': 0},
        {'plan': 'john', 'day': 99},
        {'plan': 'nothing', 'day': 1},
        'noise',
      ];
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(HomeWidgets.channel, null),
    );
    await widgets.collectTicks();
    expect(settings.activePlan, 'john');
    expect(settings.daysRead('john'), {0});
  });

  test('asking for a widget says whether it could be asked', () async {
    final widgets = HomeWidgets(repository, await newSettings());
    // Nothing is listening, as on a phone that cannot.
    expect(await widgets.pin(WidgetKind.plan), isFalse);
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final asked = <Object?>[];
    messenger.setMockMethodCallHandler(HomeWidgets.channel, (call) async {
      asked.add(call.arguments);
      return true;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(HomeWidgets.channel, null),
    );
    expect(await widgets.pin(WidgetKind.resume), isTrue);
    expect(asked, ['continue']);
  });

  test('only sensible taps are believed', () {
    WidgetTarget? read(Object? from) => WidgetTarget.read(from, repository);
    final verse = read({
      'open': 'passage',
      'book': 58,
      'chapter': 3,
      'verse': 16,
    })!;
    expect((verse.passage!.book, verse.passage!.verse), (58, 16));
    // Android passes zero for a verse nobody set.
    final chapter = {'open': 'passage', 'book': 58, 'chapter': 3, 'verse': 0};
    expect(read(chapter)!.passage!.verse, isNull);
    expect(read({'open': 'resume'})!.open, WidgetOpen.resume);
    expect(read({'open': 'passage', 'book': 58, 'chapter': 99}), isNull);
    expect(read({'open': 'passage', 'book': 9999, 'chapter': 1}), isNull);
    expect(read({'open': 'elsewhere'}), isNull);
    expect(read(null), isNull);
  });

  test('shortcuts and shared words are believed', () {
    WidgetTarget? read(Object? from) => WidgetTarget.read(from, repository);
    expect(read({'open': 'search'})!.open, WidgetOpen.search);
    expect(read({'open': 'today'})!.open, WidgetOpen.today);
    final shared = read({'open': 'shared', 'text': 'Read Rom 8:28 tonight'})!;
    expect(shared.open, WidgetOpen.shared);
    expect(shared.text, 'Read Rom 8:28 tonight');
    expect(read({'open': 'shared', 'text': '  '}), isNull);
    expect(read({'open': 'shared'}), isNull);
  });

  group('in the app', () {
    late List<Map<String, dynamic>> sent;
    Object? launch;

    void native(WidgetTester tester) {
      sent = [];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        HomeWidgets.channel,
        (call) async {
          if (call.method == 'launch') return launch;
          if (call.method == 'ticks') return const <Object?>[];
          if (call.method == 'pin') return false;
          sent.add(
            jsonDecode(call.arguments as String) as Map<String, dynamic>,
          );
          return null;
        },
      );
    }

    Future<Settings> open(WidgetTester tester, [UserData? kept]) async {
      final settings = await newSettings();
      final userData = kept ?? UserData(sqlite3.openInMemory());
      await tester.pumpWidget(
        GeckoBibleApp(
          repository: repository,
          settings: settings,
          userData: userData,
          homeWidgets: HomeWidgets(repository, settings, userData: userData),
        ),
      );
      await tester.pumpAndSettle();
      return settings;
    }

    Future<void> tapped(WidgetTester tester, Map<String, Object> target) async {
      await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        HomeWidgets.channel.name,
        const StandardMethodCodec().encodeMethodCall(
          MethodCall('open', target),
        ),
        (_) {},
      );
      await tester.pumpAndSettle();
    }

    testWidgets('hands over on opening, on change and on leaving', (
      tester,
    ) async {
      launch = null;
      native(tester);
      final settings = await open(tester);
      expect(sent, hasLength(1));

      settings.appearance = Appearance.light;
      await tester.pumpAndSettle();
      expect(sent.last['theme'], 'light');
      // Nothing the widgets show has changed.
      settings.textSize = 24;
      await tester.pumpAndSettle();
      expect(sent, hasLength(2));

      settings.rememberPassage(const Passage(19, 23));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pumpAndSettle();
      expect((sent.last['resume'] as Map)['title'], 'Psalms');
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    });

    testWidgets('a tap that starts the app opens its verse', (tester) async {
      launch = {'open': 'passage', 'book': 58, 'chapter': 3, 'verse': 16};
      native(tester);
      await open(tester);
      expect(find.widgetWithText(TextButton, 'John 3'), findsOneWidget);
    });

    testWidgets('shared words open the verse they name', (tester) async {
      launch = null;
      native(tester);
      await open(tester);
      await tapped(tester, {
        'open': 'shared',
        'text': 'Our verse tonight is John 3:16, see you there',
      });
      expect(find.widgetWithText(TextButton, 'John 3'), findsOneWidget);
    });

    testWidgets('shared words with no verse are searched for', (tester) async {
      launch = null;
      native(tester);
      await open(tester);
      await tapped(tester, {'open': 'shared', 'text': 'living water'});
      expect(find.byType(SearchScreen), findsOneWidget);
      expect(find.widgetWithText(TextField, 'living water'), findsOneWidget);
    });

    testWidgets('the Search shortcut opens search', (tester) async {
      launch = {'open': 'search'};
      native(tester);
      await open(tester);
      expect(find.byType(SearchScreen), findsOneWidget);
    });

    testWidgets('a verse to learn is handed over and its tap opens practice', (
      tester,
    ) async {
      launch = null;
      native(tester);
      final userData = UserData(sqlite3.openInMemory());
      await open(tester, userData);
      expect(sent.last['memory'], isEmpty);

      // Learning a verse brings it to the widget without leaving the app.
      userData.learn(const Passage(58, 3, 16));
      await tester.pumpAndSettle();
      expect((sent.last['memory'] as List).single['ref'], 'John 3:16');

      await tapped(tester, {'open': 'memory'});
      expect(find.text('Learn by heart'), findsWidgets);
    });

    testWidgets('taps while running close other pages first', (tester) async {
      launch = null;
      native(tester);
      await open(tester);
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      navigator.push(MaterialPageRoute<void>(builder: (_) => const Scaffold()));
      await tester.pumpAndSettle();

      await tapped(tester, {'open': 'resume'});
      expect(navigator.canPop(), isFalse);
      expect(find.widgetWithText(TextButton, 'Genesis 1'), findsOneWidget);

      await tapped(tester, {'open': 'today'});
      expect(find.widgetWithText(TextButton, 'Genesis 1'), findsNothing);
    });

    testWidgets('a look can be chosen and a widget asked for', (tester) async {
      launch = null;
      native(tester);
      final settings = await open(tester);
      await openMine(tester, 'Home screen widgets');

      await tester.tap(find.text('Plan'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add to home screen'));
      await tester.pumpAndSettle();
      expect(find.textContaining('cannot be asked'), findsOneWidget);

      final manuscript = find.text('Manuscript page');
      await tester.ensureVisible(manuscript);
      await tester.pumpAndSettle();
      await tester.tap(manuscript);
      await tester.pumpAndSettle();
      expect(settings.widgetLook(WidgetKind.plan), WidgetLook.page);
      expect(settings.widgetLook(WidgetKind.verse), WidgetLook.art);
      expect((sent.last['looks'] as Map)['plan'], 'page');

      // The newest look is one more to choose; none of the others is chosen
      // for anyone.
      final engraving = find.text('Doré engraving');
      await tester.scrollUntilVisible(
        engraving,
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      await tester.tap(engraving);
      await tester.pumpAndSettle();
      expect((sent.last['looks'] as Map)['plan'], 'engraving');
      expect((sent.last['looks'] as Map)['verse'], 'art');
    });
  });

  test('every look of every widget has its picture', () async {
    for (final kind in WidgetKind.values) {
      for (final look in WidgetLook.values) {
        final picture = await rootBundle.load(
          'assets/widget_looks/${kind.id}_${look.name}.webp',
        );
        expect(picture.lengthInBytes, greaterThan(1000));
      }
    }
  });

  group('Android resources', () {
    final files = {
      for (final file in Directory(
        'android_res',
      ).listSync(recursive: true).whereType<File>())
        file.path.substring('android_res/'.length): file,
    };
    String xml(String path) => files[path]!.readAsStringSync();

    /// Names defined for a kind of resource, such as "layout" or "color".
    Set<String> defined(String kind) => {
      for (final MapEntry(key: path, value: file) in files.entries) ...[
        if (path.split('/').first.split('-').first == kind)
          path.split('/').last.split('.').first,
        if (path.endsWith('.xml'))
          for (final match in RegExp(
            '<$kind name="([^"]+)"',
          ).allMatches(file.readAsStringSync()))
            match[1]!,
      ],
    };

    test('the colours of each look stay as they are meant to be', () {
      final night = xml('values-night/gw_colors.xml');
      final day = xml('values/gw_colors.xml');
      Color colour(String from, String name) => Color(
        int.parse(
          RegExp('name="$name">#([0-9A-F]{8})<').firstMatch(from)![1]!,
          radix: 16,
        ),
      );
      // The art, page and words looks keep the colours people already have on
      // their home screens, whatever the app's pages do.
      const dark = {
        'start': 0xFF1E2D60,
        'end': 0xFF15214A,
        'text': 0xFFF4F0E4,
        'muted': 0xFFB3BCD9,
        'accent': 0xFFE2B65C,
        'track': 0xFF33447D,
      };
      const light = {
        'start': 0xFFDDE1F9,
        'end': 0xFFF4F3FA,
        'text': 0xFF1A1B21,
        'muted': 0xFF45464F,
        'accent': 0xFF4B5C92,
        'track': 0xFFC5C6D0,
      };
      final sepia = {...light, 'start': 0xFFF4ECD8, 'end': 0xFFF4ECD8};
      // Bark, birch cream and the orange of a hot iron.
      const woodsy = {
        'start': 0xFF3A2B1E,
        'end': 0xFF241A12,
        'text': 0xFFF1E7D3,
        'muted': 0xFFCDBD9F,
        'accent': 0xFFE48B45,
        'track': 0xFF55422F,
      };
      for (final (from, theme, kept) in [
        (day, 'dark', dark),
        (night, 'system', dark),
        (day, 'light', light),
        (day, 'system', light),
        (day, 'sepia', sepia),
        (day, 'woodsy', woodsy),
      ]) {
        for (final MapEntry(key: role, value: value) in kept.entries) {
          expect(
            colour(from, 'gw_${theme}_$role'),
            Color(value),
            reason: '$theme $role',
          );
        }
      }

      // The engraving look is in the colours of the app's own pages.
      void check(String from, String theme, ColorScheme scheme) {
        Color of(String role) => colour(from, 'gw_${theme}_eng_$role');
        expect(of('page'), scheme.surface, reason: theme);
        expect(of('text'), scheme.onSurface, reason: theme);
        expect(of('muted'), scheme.onSurfaceVariant, reason: theme);
        expect(of('accent'), scheme.primary, reason: theme);
        expect(of('rule'), scheme.outlineVariant, reason: theme);
      }

      final paper = appTheme(Brightness.light).colorScheme;
      final lapis = appTheme(Brightness.dark).colorScheme;
      check(day, 'dark', lapis);
      check(night, 'system', lapis);
      check(day, 'light', paper);
      check(day, 'system', paper);
      check(
        day,
        'sepia',
        appTheme(Brightness.light, paper: sepiaPaper).colorScheme,
      );
      check(day, 'woodsy', appTheme(Brightness.dark, woodsy: true).colorScheme);
    });

    test('layouts use only what a widget may hold', () {
      final layouts = files.keys.where((path) => path.startsWith('layout/'));
      // Four widgets in four looks and five themes, and the four previews.
      expect(layouts, hasLength(84));
      for (final path in layouts) {
        final tags = RegExp(r'<([A-Za-z][\w.]*)').allMatches(xml(path));
        expect(
          {for (final tag in tags) tag[1]},
          everyElement(
            isIn([
              'FrameLayout',
              'LinearLayout',
              'TextView',
              'ImageView',
              'ProgressBar',
            ]),
          ),
          reason: path,
        );
      }
    });

    test('nothing refers to a resource that is missing', () {
      for (final path in files.keys.where((path) => path.contains('gw_'))) {
        if (!path.endsWith('.xml')) continue;
        for (final match in RegExp(
          r'@(color|drawable|string|layout|font)/(\w+)',
        ).allMatches(xml(path))) {
          expect(defined(match[1]!), contains(match[2]), reason: path);
        }
      }
      final kotlin = [
        for (final file in Directory(
          'android_kotlin',
        ).listSync().whereType<File>())
          file.readAsStringSync(),
      ].join();
      final layoutXml = [
        for (final path in files.keys)
          if (path.startsWith('layout/')) xml(path),
      ].join();
      for (final match in RegExp(
        r'(?<![\w.])R\.(\w+)\.(\w+)',
      ).allMatches(kotlin)) {
        final (kind, name) = (match[1]!, match[2]!);
        kind == 'id'
            ? expect(layoutXml, contains('@+id/$name"'))
            : expect(defined(kind), contains(name));
      }
      // The names Android is told about exist as classes and files.
      final script = File('tool/make_widgets.py').readAsStringSync();
      for (final name in [
        'VerseWidget',
        'ContinueWidget',
        'PlanWidget',
        'MemoryWidget',
      ]) {
        expect(kotlin, contains('class $name : GeckoWidget()'));
        expect(script, contains('"$name"'));
      }
      for (final kind in ['verse', 'continue', 'plan', 'memory']) {
        expect(files, contains('xml/gw_${kind}_info.xml'));
      }
    });
  });
}
