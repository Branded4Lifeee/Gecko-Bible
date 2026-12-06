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

/// Opens one of the ways of studying from the Study tab.
Future<void> openStudy(WidgetTester tester, String band) async {
  await goTo(tester, 'Study');
  await reach(tester, find.text(band));
}

/// Opens one of the pages listed on Mine.
Future<void> openMine(WidgetTester tester, String row) async {
  await goTo(tester, 'Mine');
  await reach(tester, find.text(row));
}
