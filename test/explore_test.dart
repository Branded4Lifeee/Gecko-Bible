import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/app_info_screen.dart';
import 'package:gecko_bible/compare/parallels.dart';
import 'package:gecko_bible/compare/parallels_screen.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/library/timeline_screen.dart';
import 'package:gecko_bible/study/bible_map.dart';
import 'package:gecko_bible/ui/backdrop.dart';

import 'test_repository.dart';

void main() {
  late BibleRepository repository;
  setUpAll(() => repository = openTestRepository());
  tearDownAll(() => repository.close());

  test('every parallel account exists', () {
    for (final (title, references) in parallels) {
      expect(references.length, greaterThan(1), reason: title);
      for (final reference in references) {
        final passage = repository.reference(reference);
        expect(passage, isNotNull, reason: reference);
        expect(repository.verseText(passage!), isNotEmpty, reason: reference);
      }
    }
  });

  test('years are in order and places are on the map', () {
    for (final book in repository.books.where((b) => b.from != null)) {
      expect(book.from, lessThanOrEqualTo(book.to!), reason: book.name);
    }
    final bethlehem = repository
        .names(const Passage(55, 2, 1))
        .firstWhere((name) => name.name == 'Bethlehem');
    expect(bethlehem.place!.latitude, closeTo(31.7, 0.2));
    final map = decodeMap(File('assets/map.json.gz').readAsBytesSync());
    expect(map.keys, containsAll(['coast', 'river', 'lake']));
    expect(map['coast']!.length, greaterThan(100));
  });

  test('the shown version matches the package', () {
    expect(
      File('pubspec.yaml').readAsStringSync(),
      contains('version: $appVersion+$appBuild'),
    );
  });

  testWidgets('the About page names the maker and source', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: AppInfoScreen()));
    expect(find.textContaining('Made by GhostKrampus'), findsOneWidget);
    expect(find.text(sourceAddress), findsOneWidget);
  });

  testWidgets('the timeline starts with the oldest books and jumps by chart', (
    tester,
  ) async {
    Backdrop.animate = false;
    await tester.pumpWidget(
      MaterialApp(home: TimelineScreen(repository: repository)),
    );
    final first = find.text('Before 500 BC');
    expect(first, findsOneWidget);
    final before = tester.getTopLeft(first).dy;

    // The right-hand end of the chart is the latest books.
    final chart = find.bySemanticsLabel(RegExp('When the books were written'));
    final area = tester.getRect(chart);
    await tester.tapAt(Offset(area.right - 4, area.center.dy));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(first).dy, lessThan(before));
    expect(
      tester.getTopLeft(find.text('Later')).dy,
      lessThan(tester.view.physicalSize.height / tester.view.devicePixelRatio),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('an account touched side by side opens beside the first', (
    tester,
  ) async {
    Backdrop.animate = false;
    await tester.pumpWidget(
      MaterialApp(home: ParallelsScreen(repository: repository)),
    );
    await tester.tap(find.textContaining(RegExp(r'^Luke 3:')).first);
    await tester.pumpAndSettle();
    expect(find.text('Matthew 3'), findsOneWidget);
    expect(find.text('Luke 3'), findsOneWidget);
  });
}
