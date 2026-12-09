import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/app.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/data/user_data.dart';
import 'package:gecko_bible/reader/reader_screen.dart';
import 'package:gecko_bible/settings.dart';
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

  Future<void> openReader(WidgetTester tester, Size size) async {
    SharedPreferences.setMockInitialValues({});
    final settings = Settings(await SharedPreferences.getInstance());
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GeckoBibleApp(
        repository: repository,
        settings: settings,
        userData: UserData(sqlite3.openInMemory()),
      ),
    );
    await goTo(tester, 'Read');
  }

  final verse = find.textContaining('In the beginning God created');

  testWidgets('a wide screen keeps the verse study beside the chapter', (
    tester,
  ) async {
    await openReader(tester, const Size(1280, 800));
    expect(find.text('Tap a verse'), findsOneWidget);
    await tester.tap(verse);
    await tester.pumpAndSettle();
    expect(find.text('Tap a verse'), findsNothing);
    expect(find.text('Genesis 1:1'), findsOneWidget);
    // One study panel, in the pane, with the chapter still showing.
    expect(find.text('Study view'), findsOneWidget);
    expect(verse, findsOneWidget);
    final pane = tester.getRect(find.byKey(const ValueKey('study-pane')));
    final text = tester.getRect(verse);
    expect(pane.left, greaterThan(text.right));
    expect(pane.width, 420);

    // Another verse changes the pane without closing it.
    await tester.tap(find.textContaining('formless and void'));
    await tester.pumpAndSettle();
    expect(find.text('Genesis 1:2'), findsOneWidget);
    expect(find.text('Study view'), findsOneWidget);

    // Tapping it again puts the pane away.
    await tester.tap(find.textContaining('formless and void'));
    await tester.pumpAndSettle();
    expect(find.text('Tap a verse'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the text is set in a column that is not too wide', (
    tester,
  ) async {
    await openReader(tester, const Size(1280, 800));
    final left = tester.getTopLeft(verse).dx;
    final right = tester.getTopRight(verse).dx;
    expect(right - left, lessThanOrEqualTo(720));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a tablet held upright is one pane, with the text held in', (
    tester,
  ) async {
    await openReader(tester, const Size(800, 1280));
    expect(find.text('Tap a verse'), findsNothing);
    final left = tester.getTopLeft(verse).dx;
    final right = tester.getTopRight(verse).dx;
    expect(right - left, lessThanOrEqualTo(720));
    await tester.tap(verse);
    await tester.pumpAndSettle();
    // The study opens under the verse, as on a phone.
    expect(find.text('Study view'), findsOneWidget);
    expect(find.byKey(const ValueKey('study-pane')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a phone is as it was', (tester) async {
    await openReader(tester, const Size(400, 800));
    expect(find.text('Tap a verse'), findsNothing);
    await tester.tap(verse);
    await tester.pumpAndSettle();
    expect(find.text('Study view'), findsOneWidget);
    expect(find.byKey(const ValueKey('study-pane')), findsNothing);
    expect(ReaderScreenState.twoPanes, 900);
    expect(tester.takeException(), isNull);
  });
}
