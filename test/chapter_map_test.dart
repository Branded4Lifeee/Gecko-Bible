import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/app.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/data/user_data.dart';
import 'package:gecko_bible/settings.dart';
import 'package:gecko_bible/study/chapter_map.dart';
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

  test('a chapter lists its places with the verses naming them', () {
    final places = repository.placesIn(const Passage(55, 2));
    final bethlehem = places.firstWhere((p) => p.name.name == 'Bethlehem');
    expect(bethlehem.verses, contains(1));
    expect(bethlehem.matched, isFalse);
    // Every place has somewhere to be drawn, inside the view.
    final view = mapView(places);
    for (final place in places) {
      expect(place.name.place, isNotNull);
      expect(view.width, greaterThanOrEqualTo(2.4));
    }
  });

  testWidgets('the map follows the chapter and can be put away', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'book': 55, 'chapter': 2});
    final settings = Settings(await SharedPreferences.getInstance());
    await tester.pumpWidget(
      GeckoBibleApp(
        repository: repository,
        settings: settings,
        userData: UserData(sqlite3.openInMemory()),
      ),
    );
    await goTo(tester, 'Read');
    expect(find.byType(ChapterMap), findsNothing);

    // Reading focus keeps the map out of the way, then gives it back.
    settings.focusReading = true;
    await tester.pumpAndSettle();
    expect(find.textContaining('places on the map'), findsNothing);
    settings.focusReading = false;
    await tester.pumpAndSettle();

    await tester.tap(find.textContaining('places on the map'));
    await tester.pumpAndSettle();
    expect(settings.showMap, isTrue);
    // The places in the opening verses are offered under the map.
    final bethlehem = find.widgetWithText(ActionChip, 'Bethlehem');
    expect(bethlehem, findsOneWidget);
    await tester.tap(bethlehem);
    await tester.pumpAndSettle();
    expect(find.textContaining('Place ·'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Hide map'));
    await tester.pumpAndSettle();
    expect(find.byType(ChapterMap), findsNothing);
    expect(settings.showMap, isFalse);
  });
}
