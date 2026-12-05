import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/app.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/data/user_data.dart';
import 'package:gecko_bible/home_widgets/home_widgets.dart';
import 'package:gecko_bible/settings.dart';
import 'package:gecko_bible/study/living_panel.dart';
import 'package:gecko_bible/tour/tour_steps.dart';
import 'package:gecko_bible/ui/backdrop.dart';
import 'package:gecko_bible/ui/glass_nav.dart';
import 'package:gecko_bible/ui/urgent_help.dart';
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

  final card = find.byKey(const ValueKey('tour-card'));

  Finder onCard(String text) =>
      find.descendant(of: card, matching: find.text(text));

  Future<Settings> open(
    WidgetTester tester, {
    bool seen = false,
    bool widgets = false,
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    SharedPreferences.setMockInitialValues({if (seen) 'tourSeen': true});
    final settings = Settings(await SharedPreferences.getInstance());
    await tester.pumpWidget(
      GeckoBibleApp(
        repository: repository,
        settings: settings,
        userData: UserData(sqlite3.openInMemory()),
        homeWidgets: widgets ? HomeWidgets(repository, settings) : null,
        showTour: true,
      ),
    );
    await tester.pumpAndSettle();
    return settings;
  }

  /// Presses a button of the tour and waits for the app to catch up.
  Future<void> press(WidgetTester tester, String label) async {
    await tester.tap(onCard(label));
    await tester.pumpAndSettle();
  }

  /// Gives the tour time to notice what was done.
  Future<void> noticed(WidgetTester tester) async {
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
  }

  testWidgets('a newcomer is greeted once, and can skip', (tester) async {
    final settings = await open(tester);
    expect(onCard('Welcome to Gecko Bible'), findsOneWidget);
    await press(tester, 'Skip');
    expect(card, findsNothing);
    expect(settings.tourSeen, isTrue);
  });

  testWidgets('it stays away once seen', (tester) async {
    await open(tester, seen: true);
    expect(card, findsNothing);
  });

  testWidgets('only the lit part answers', (tester) async {
    await open(tester);
    await press(tester, 'Start the tour');
    expect(onCard('Search everything'), findsOneWidget);
    // Neither the bar at the foot nor the search box, which is only shown.
    await tester.tap(find.text('Library'), warnIfMissed: false);
    await tester.tap(
      find.text('Verse, name, word or feeling'),
      warnIfMissed: false,
    );
    await noticed(tester);
    expect(onCard('Search everything'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);

    await press(tester, 'Next');
    await tester.tap(find.text('Chapter 1 of 50'));
    await noticed(tester);
    expect(onCard('Go anywhere'), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Genesis 1'), findsOneWidget);
  });

  testWidgets('doing as asked walks through the whole app', (tester) async {
    final settings = await open(tester, widgets: true);
    final steps = tourSteps(widgets: true);
    final tabs = ['Today', 'Read', 'Library', 'Connect', 'Guide'];
    await press(tester, 'Start the tour');
    for (var i = 1; i < steps.length - 1; i++) {
      final step = steps[i];
      expect(onCard(step.title), findsOneWidget, reason: 'step $i');
      expect(onCard('$i of ${steps.length - 2}'), findsOneWidget);
      switch (step.action) {
        case TourAction.look || TourAction.tryIt:
          await press(tester, 'Next');
        case TourAction.swipe:
          await tester.flingFrom(
            const Offset(330, 250),
            const Offset(-220, 0),
            900,
          );
          await noticed(tester);
          expect(find.widgetWithText(TextButton, 'Genesis 2'), findsOneWidget);
        case TourAction.tap:
          final target = switch (step.target!) {
            'continue' => find.text('Chapter 1 of 50'),
            'verse' => find.textContaining('Thus the heavens'),
            'layers' => find.widgetWithText(ChoiceChip, 'Links'),
            // The card names the place too, so look only along the bar.
            final nav => find.descendant(
              of: find.byType(GlassNav),
              matching: find.text(
                tabs.firstWhere((tab) => nav == 'nav-${tab.toLowerCase()}'),
              ),
            ),
          };
          await tester.tap(target.last);
          await noticed(tester);
      }
      expect(tester.takeException(), isNull, reason: 'step $i');
    }
    expect(onCard("You're ready"), findsOneWidget);
    await press(tester, 'Done');
    expect(card, findsNothing);
    expect(settings.tourSeen, isTrue);
  });

  testWidgets('Next alone gets through, opening what it describes', (
    tester,
  ) async {
    // A small phone with large writing.
    await open(
      tester,
      widgets: true,
      size: const Size(320, 640),
      textScale: 1.3,
    );
    final steps = tourSteps(widgets: true);
    await press(tester, 'Start the tour');
    for (var i = 1; i < steps.length - 1; i++) {
      final step = steps[i];
      expect(onCard(step.title), findsOneWidget, reason: 'step $i');
      if (step.target == 'marks') {
        expect(find.byType(LivingPanel), findsOneWidget);
        final bookmark = tester.getRect(find.byTooltip('Bookmark'));
        expect(bookmark.top, greaterThan(0));
        expect(bookmark.bottom, lessThan(640));
      }
      final next = onCard('Next');
      await tester.ensureVisible(next);
      await tester.pumpAndSettle();
      await press(tester, 'Next');
      expect(tester.takeException(), isNull, reason: 'step $i');
    }
    expect(onCard("You're ready"), findsOneWidget);
  });

  testWidgets('the back button steps back, then leaves', (tester) async {
    final settings = await open(tester);
    await press(tester, 'Start the tour');
    await press(tester, 'Next');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(onCard('Search everything'), findsOneWidget);
    await press(tester, 'Back');
    expect(onCard('Welcome to Gecko Bible'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(card, findsNothing);
    expect(settings.tourSeen, isTrue);
  });

  testWidgets('it gets out of the way of urgent help', (tester) async {
    await open(tester);
    await press(tester, 'Start the tour');
    final steps = tourSteps(widgets: false);
    final guide = steps.indexWhere((step) => step.target == 'feelings');
    for (var i = 1; i < guide; i++) {
      await press(tester, 'Next');
    }
    await tester.tap(find.widgetWithText(ChoiceChip, 'Hopeless'));
    await tester.pumpAndSettle();
    expect(card, findsNothing);
    expect(find.byType(UrgentHelpCard), findsOneWidget);
  });

  testWidgets('it can be taken again from Today', (tester) async {
    await open(tester, seen: true);
    final again = find.text('How to use the app');
    await tester.ensureVisible(again);
    await tester.pumpAndSettle();
    await tester.tap(again);
    await tester.pumpAndSettle();
    expect(onCard('Welcome to Gecko Bible'), findsOneWidget);
    // No widgets here, so none are spoken of.
    expect(find.text('Home screen widgets'), findsNothing);
  });
}
