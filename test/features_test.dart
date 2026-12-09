import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/app.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/data/user_data.dart';
import 'package:gecko_bible/device/device.dart';
import 'package:gecko_bible/settings.dart';
import 'package:gecko_bible/home_widgets/widget_look.dart';
import 'package:gecko_bible/study/verse_picture.dart';
import 'package:gecko_bible/ui/backdrop.dart';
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

  UserData newData() => UserData(sqlite3.openInMemory());

  Future<(Settings, UserData)> pump(
    WidgetTester tester, {
    Map<String, Object> stored = const {},
    UserData? data,
    Device? device,
  }) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(stored);
    final settings = Settings(await SharedPreferences.getInstance());
    final userData = data ?? newData();
    await tester.pumpWidget(
      GeckoBibleApp(
        repository: repository,
        settings: settings,
        userData: userData,
        device: device,
      ),
    );
    await tester.pumpAndSettle();
    return (settings, userData);
  }

  Future<void> back(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  testWidgets('Back returns to where a link was followed from', (tester) async {
    await pump(tester);
    await goTo(tester, 'Read');
    await tester.tap(find.textContaining('In the beginning God created'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Links'));
    await tester.pumpAndSettle();
    final link = find.descendant(
      of: find.byType(ListTile),
      matching: find.textContaining('John 1:'),
    );
    await tester.ensureVisible(link.first);
    await tester.pumpAndSettle();
    await tester.tap(link.first);
    await tester.pumpAndSettle();
    expect(find.text('John 1'), findsOneWidget);
    expect(find.text('Back to Genesis 1:1'), findsOneWidget);

    await back(tester);
    expect(find.text('Genesis 1'), findsOneWidget);
    expect(find.textContaining('Back to '), findsNothing);
    // The study panel is open again, as it was left.
    expect(find.widgetWithText(ChoiceChip, 'Links'), findsOneWidget);

    await back(tester);
    expect(find.text('Continue in\nGenesis 1'), findsOneWidget);
  });

  testWidgets('a chapter read to its end is marked and ticks the plan', (
    tester,
  ) async {
    final (settings, data) = await pump(tester);
    settings.activePlan = 'john';
    await tester.pumpAndSettle();
    expect(find.text('Today:\nJohn 1'), findsOneWidget);
    await reach(tester, find.widgetWithText(FilledButton, 'Read'));
    expect(find.text('John 1'), findsOneWidget);
    expect(data.isRead(58, 1), isFalse);

    // Time alone is not enough: the end has not been seen.
    await tester.pump(const Duration(minutes: 2));
    expect(data.isRead(58, 1), isFalse);
    await tester.dragUntilVisible(
      find.byTooltip('Next chapter'),
      find.byType(SingleChildScrollView).first,
      const Offset(0, -600),
    );
    await tester.pumpAndSettle();
    await tester.drag(
      find.byType(SingleChildScrollView).first,
      const Offset(0, -400),
    );
    await tester.pumpAndSettle();
    expect(data.isRead(58, 1), isTrue);
    expect(settings.daysRead('john'), {0});
    expect(find.text('Read'), findsWidgets);
    expect(settings.recentPlaces.single.book, 58);
  });

  testWidgets('a chapter glanced at is not marked, but can be by hand', (
    tester,
  ) async {
    final (_, data) = await pump(tester);
    await goTo(tester, 'Read');
    await tester.pump(const Duration(seconds: 2));
    expect(data.isRead(1, 1), isFalse);
    await tester.dragUntilVisible(
      find.text('Mark as read'),
      find.byType(SingleChildScrollView).first,
      const Offset(0, -600),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark as read'));
    await tester.pumpAndSettle();
    expect(data.isRead(1, 1), isTrue);
  });

  testWidgets('another translation shows under each verse', (tester) async {
    await pump(tester, stored: {'beside': 'asv'});
    await goTo(tester, 'Read');
    expect(find.textContaining('waste and void'), findsOneWidget);
  });

  testWidgets('a note can be kept in a folder', (tester) async {
    final (settings, data) = await pump(tester);
    data.save(const Passage(58, 3, 16), const Mark(note: 'love'));
    await goTo(tester, 'Read');
    await tester.tap(find.textContaining('In the beginning God created'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byTooltip('Note'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Note'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'beginnings');
    await tester.enterText(find.byType(TextField).last, 'Creation');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(data.mark(const Passage(1, 1, 1)).folder, 'Creation');
    // A later highlight keeps the folder.
    await tester.tap(find.byTooltip('Yellow highlight'));
    await tester.pumpAndSettle();
    expect(data.mark(const Passage(1, 1, 1)).folder, 'Creation');

    final copy = newData()..restore(data.backup());
    expect(copy.mark(const Passage(1, 1, 1)).folder, 'Creation');
  });

  testWidgets('enough notes bring a reminder to back up, once a month', (
    tester,
  ) async {
    final data = newData();
    for (var verse = 1; verse <= 5; verse++) {
      data.save(Passage(1, 1, verse), const Mark(bookmarked: true));
    }
    final (settings, _) = await pump(tester, data: data);
    expect(find.text('Keep your notes safe'), findsOneWidget);
    await tester.ensureVisible(find.text('Not now'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();
    expect(find.text('Keep your notes safe'), findsNothing);
    expect(settings.backupQuiet, dayNumber(DateTime.now()) + 30);
  });

  testWidgets('a verse is drawn as a picture and handed to the phone', (
    tester,
  ) async {
    final folder = Directory.systemTemp.createTempSync('picture');
    addTearDown(() => folder.deleteSync(recursive: true));
    final sent = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      Device.channel,
      (call) async {
        sent.add(call);
        return null;
      },
    );
    await tester.pumpWidget(
      MaterialApp(
        home: VersePictureScreen(
          verse: 'Jesus wept.',
          reference: 'John 11:35',
          device: const Device(),
          folder: () async => folder,
        ),
      ),
    );
    await tester.tap(find.text('Share'));
    // The picture is made by work the test clock cannot move on: give the real
    // clock time, and the screen a frame, until the phone has been asked.
    for (var i = 0; i < 100 && sent.isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
    }
    final file = File('${folder.path}/share/verse.png');
    expect(file.readAsBytesSync().sublist(1, 4), 'PNG'.codeUnits);
    expect(sent.single.method, 'sharePicture');
  });

  test('a very long verse still fits its picture', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final longest = repository.verseText(const Passage(17, 8, 9));
    final bytes = await versePicture(
      verse: longest,
      reference: 'Esther 8:9',
      look: WidgetLook.page,
    );
    expect(bytes.length, greaterThan(10000));
  });
}
