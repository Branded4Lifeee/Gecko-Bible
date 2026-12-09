import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/data/user_data.dart';
import 'package:gecko_bible/device/device.dart';
import 'package:gecko_bible/home_widgets/widget_look.dart';
import 'package:gecko_bible/settings.dart';
import 'package:gecko_bible/settings_scope.dart';
import 'package:gecko_bible/study/mark_bar.dart';
import 'package:gecko_bible/study/picture_palette.dart';
import 'package:gecko_bible/study/verse_picture.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart';

import 'test_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late BibleRepository repository;
  setUpAll(() => repository = openTestRepository());
  tearDownAll(() => repository.close());
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<Settings> newSettings() async =>
      Settings(await SharedPreferences.getInstance());

  test('the picture colours are the ones the widgets are drawn in', () {
    final script = File('tool/make_widgets.py').readAsStringSync();
    Map<String, Color> colours(String name) {
      final block = RegExp(
        '^$name = \\{(.*?)^\\}',
        multiLine: true,
        dotAll: true,
      ).firstMatch(script)!.group(1)!;
      return {
        for (final m in RegExp(
          r'"(\w+)": "#([0-9A-Fa-f]{8})"',
        ).allMatches(block))
          m[1]!: Color(int.parse(m[2]!, radix: 16)),
      };
    }

    final light = colours('LIGHT');
    final expected = {
      PictureTheme.dark: colours('DARK'),
      PictureTheme.light: light,
      // Sepia is the light colours with a few of its own.
      PictureTheme.sepia: {...light, ...colours('SEPIA')},
      // Woodsy is the dark colours with its own browns and orange.
      PictureTheme.woodsy: {...colours('DARK'), ...colours('WOODSY')},
    };
    for (final MapEntry(key: theme, value: roles) in expected.entries) {
      final palette = PicturePalette.of(theme).colours;
      for (final MapEntry(key: role, value: colour) in palette.entries) {
        expect(colour, roles[role], reason: '${theme.name} $role');
      }
    }
  });

  test('the appearance chooses the colours, the phone only for System', () {
    PictureTheme pick(Appearance a, Brightness b) => PictureTheme.of(a, b);
    expect(pick(Appearance.dark, Brightness.light), PictureTheme.dark);
    expect(pick(Appearance.light, Brightness.dark), PictureTheme.light);
    expect(pick(Appearance.sepia, Brightness.dark), PictureTheme.sepia);
    expect(pick(Appearance.woodsy, Brightness.light), PictureTheme.woodsy);
    expect(pick(Appearance.system, Brightness.dark), PictureTheme.dark);
    expect(pick(Appearance.system, Brightness.light), PictureTheme.light);
  });

  test('every look is drawn in every colour, each its own picture', () async {
    final lamp = repository
        .chapter(repository.reference('Psalm 119')!)
        .firstWhere((verse) => verse.label == '105');
    final seen = <String>{};
    for (final theme in PictureTheme.values) {
      for (final look in WidgetLook.values) {
        for (final original in [lamp.original, null]) {
          final bytes = await versePicture(
            verse: lamp.english,
            reference: 'Psalm 119:105',
            original: original,
            language: lamp.language,
            look: look,
            theme: theme,
          );
          expect(bytes.sublist(1, 4), 'PNG'.codeUnits);
          expect(seen.add(bytes.join(',')), isTrue, reason: '$theme $look');
        }
      }
    }
    expect(seen, hasLength(32));
  });

  test('a very long verse and its original still fit every look', () async {
    final longest = repository
        .chapter(const Passage(17, 8))
        .firstWhere((verse) => verse.label == '9');
    for (final look in WidgetLook.values) {
      final bytes = await versePicture(
        verse: longest.english,
        reference: 'Esther 8:9',
        original: longest.original,
        language: longest.language,
        look: look,
      );
      expect(bytes.length, greaterThan(10000));
    }
  });

  /// The picture is made by work the test clock cannot move on, so the real
  /// clock is given time and the screen a frame, over again, until it is done.
  Future<void> until(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 100 && !done(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
    }
    expect(done(), isTrue);
  }

  bool drawn() => find.byType(CircularProgressIndicator).evaluate().isEmpty;

  group('the screen', () {
    final calls = <MethodCall>[];
    late Directory folder;
    setUp(() {
      calls.clear();
      folder = Directory.systemTemp.createTempSync('picture');
    });
    tearDown(() => folder.deleteSync(recursive: true));

    Future<void> open(
      WidgetTester tester,
      Settings? settings, {
      String? original,
    }) async {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        Device.channel,
        (call) async {
          calls.add(call);
          return null;
        },
      );
      Widget screen = MaterialApp(
        home: VersePictureScreen(
          verse: 'Jesus wept.',
          reference: 'John 11:35',
          original: original,
          language: OriginalLanguage.greek,
          device: const Device(),
          folder: () async => folder,
        ),
      );
      if (settings != null) {
        screen = SettingsScope(settings: settings, child: screen);
      }
      await tester.pumpWidget(screen);
      await until(tester, drawn);
    }

    Future<void> share(WidgetTester tester) async {
      await tester.tap(find.text('Share'));
      await until(tester, () => calls.isNotEmpty);
      expect(calls.single.method, 'sharePicture');
    }

    bool selected(WidgetTester tester, WidgetLook look) => tester
        .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, look.title))
        .selected;

    testWidgets('start in the look of the verse widget, in its colours', (
      tester,
    ) async {
      final settings = await newSettings();
      settings.setWidgetLook(WidgetKind.verse, WidgetLook.engraving);
      settings.setWidgetLook(WidgetKind.resume, WidgetLook.page);
      settings.appearance = Appearance.sepia;
      await open(tester, settings, original: 'ἐδάκρυσεν ὁ Ἰησοῦς');
      expect(selected(tester, WidgetLook.engraving), isTrue);
      expect(selected(tester, WidgetLook.page), isFalse);

      await share(tester);
      final sent = File('${folder.path}/share/verse.png').readAsBytesSync();
      final expected = await tester.runAsync(
        () => versePicture(
          verse: 'Jesus wept.',
          reference: 'John 11:35',
          original: 'ἐδάκρυσεν ὁ Ἰησοῦς',
          language: OriginalLanguage.greek,
          look: WidgetLook.engraving,
          theme: PictureTheme.sepia,
        ),
      );
      expect(sent, expected);
    });

    testWidgets(
      'can try the other looks before sending, and leave the widget alone',
      (tester) async {
        final settings = await newSettings();
        await open(tester, settings);
        // Icon artwork is where every widget starts.
        expect(selected(tester, WidgetLook.art), isTrue);
        await tester.tap(find.text('Original words'));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(seconds: 1)),
        );
        await tester.pumpAndSettle();
        expect(selected(tester, WidgetLook.words), isTrue);
        expect(selected(tester, WidgetLook.art), isFalse);
        expect(settings.widgetLook(WidgetKind.verse), WidgetLook.art);
      },
    );

    testWidgets('open where nothing holds the settings', (tester) async {
      await open(tester, null);
      expect(selected(tester, WidgetLook.art), isTrue);
    });
  });

  testWidgets('the verse tools hand the original to the picture', (
    tester,
  ) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      Device.channel,
      (call) async => null,
    );
    await tester.pumpWidget(
      DeviceScope(
        device: const Device(),
        child: MaterialApp(
          home: Scaffold(
            body: MarkBar(
              userData: UserData(sqlite3.openInMemory()),
              passage: const Passage(42, 3, 16),
              quote: 'For God so loved\n— John 3:16',
              original: 'Οὕτως γὰρ ἠγάπησεν',
              language: OriginalLanguage.greek,
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byTooltip('Share as a picture'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await until(tester, drawn);
    final screen = tester.widget<VersePictureScreen>(
      find.byType(VersePictureScreen),
    );
    expect(screen.original, 'Οὕτως γὰρ ἠγάπησεν');
    expect(screen.language, OriginalLanguage.greek);
    expect(screen.verse, 'For God so loved');
    expect(screen.reference, 'John 3:16');
  });
}
