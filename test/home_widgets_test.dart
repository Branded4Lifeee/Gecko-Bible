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
import 'package:gecko_bible/settings.dart';
import 'package:gecko_bible/theme.dart';
import 'package:gecko_bible/ui/backdrop.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart';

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
    expect(plan['detail'], startsWith('Day 2 of 21'));
    expect(plan['readings'], 'John 2');
    expect((plan['book'], plan['chapter']), (58, 2));

    for (var day = 0; day < 21; day++) {
      settings.setDayRead('john', day, true);
    }
    final done = widgets.content()['plan']! as Map;
    expect(done['readings'], 'Finished');
    expect(done['percent'], 100);
    expect(done.containsKey('book'), isFalse);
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

  group('in the app', () {
    late List<Map<String, dynamic>> sent;
    Object? launch;

    void native(WidgetTester tester) {
      sent = [];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        HomeWidgets.channel,
        (call) async {
          if (call.method == 'launch') return launch;
          sent.add(
            jsonDecode(call.arguments as String) as Map<String, dynamic>,
          );
          return null;
        },
      );
    }

    Future<Settings> open(WidgetTester tester) async {
      final settings = await newSettings();
      await tester.pumpWidget(
        GeckoBibleApp(
          repository: repository,
          settings: settings,
          userData: UserData(sqlite3.openInMemory()),
          homeWidgets: HomeWidgets(repository, settings),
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

    test('the colours are the app\'s own', () {
      final night = xml('values-night/gw_colors.xml');
      final day = xml('values/gw_colors.xml');
      Color colour(String from, String name) => Color(
        int.parse(
          RegExp('name="$name">#([0-9A-F]{8})<').firstMatch(from)![1]!,
          radix: 16,
        ),
      );
      void check(String from, String theme, ColorScheme scheme) {
        Color of(String role) => colour(from, 'gw_${theme}_$role');
        expect(of('text'), scheme.onSurface, reason: theme);
        expect(of('muted'), scheme.onSurfaceVariant, reason: theme);
        expect(of('accent'), scheme.primary, reason: theme);
        expect(of('track'), scheme.outlineVariant, reason: theme);
        expect(of('edge').withAlpha(255), scheme.primary, reason: theme);
      }

      final light = appTheme(Brightness.light).colorScheme;
      final dark = appTheme(Brightness.dark).colorScheme;
      check(day, 'dark', dark);
      check(day, 'light', light);
      check(day, 'sepia', light);
      check(day, 'system', light);
      check(night, 'system', dark);
      for (final (from, theme) in [(day, 'dark'), (night, 'system')]) {
        expect(colour(from, 'gw_${theme}_start'), Lapis.high);
        expect(colour(from, 'gw_${theme}_end'), Lapis.raised);
      }
      for (final theme in ['light', 'system']) {
        expect(colour(day, 'gw_${theme}_start'), light.secondaryContainer);
        expect(colour(day, 'gw_${theme}_end'), light.surfaceContainerLow);
      }
      expect(colour(day, 'gw_sepia_start'), sepiaPaper);
      expect(colour(day, 'gw_sepia_end'), sepiaPaper);
    });

    test('layouts use only what a widget may hold', () {
      final layouts = files.keys.where((path) => path.startsWith('layout/'));
      expect(layouts, hasLength(15));
      for (final path in layouts) {
        final tags = RegExp(r'<([A-Za-z][\w.]*)').allMatches(xml(path));
        expect(
          {for (final tag in tags) tag[1]},
          everyElement(isIn(['LinearLayout', 'TextView', 'ProgressBar'])),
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
      for (final name in ['VerseWidget', 'ContinueWidget', 'PlanWidget']) {
        expect(kotlin, contains('class $name : GeckoWidget()'));
        expect(script, contains('"$name"'));
      }
      for (final kind in ['verse', 'continue', 'plan']) {
        expect(files, contains('xml/gw_${kind}_info.xml'));
      }
    });
  });
}
