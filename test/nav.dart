import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/ui/gallery_nav.dart';

/// Taps a place in the bar at the foot.
Future<void> goTo(WidgetTester tester, String tab) async {
  await tester.tap(
    find.descendant(of: find.byType(GalleryNav), matching: find.text(tab)),
  );
  await tester.pumpAndSettle();
}

/// Scrolls [target] into view, then taps it.
Future<void> reach(WidgetTester tester, Finder target) async {
  // Long lists are only built as far as they have been scrolled.
  if (target.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      target,
      300,
      scrollable: find.byType(Scrollable).last,
    );
  }
  await Scrollable.ensureVisible(tester.element(target), alignment: 0.5);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

/// The Explore room each way of studying is in, by its title.
const _rooms = {
  'Topics': 'Study',
  'Connections': 'Study',
  'How are you?': 'Pray',
};

/// Opens one of the ways of studying from its room in Explore.
Future<void> openStudy(WidgetTester tester, String band) async {
  await openRoom(tester, _rooms[band] ?? 'Study');
  await reach(tester, find.text(band));
}

/// Opens one of the rooms of Explore.
Future<void> openRoom(WidgetTester tester, String room) async {
  await goTo(tester, 'Explore');
  await reach(tester, find.text(room));
}

/// The pages behind the gear on Yours.
const _behindGear = {
  'Home screen widgets',
  'Offline downloads',
  'Back up and restore',
  'Sync between devices',
  'How to use the app',
  'About',
};

/// Opens one of the pages listed on Yours, or behind its gear.
Future<void> openMine(WidgetTester tester, String row) async {
  await goTo(tester, 'Yours');
  if (_behindGear.contains(row)) {
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
  }
  await reach(tester, find.text(row));
}
