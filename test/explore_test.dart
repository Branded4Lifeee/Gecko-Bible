import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/app_info_screen.dart';
import 'package:gecko_bible/compare/parallels.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/library/timeline_screen.dart';
import 'package:gecko_bible/study/bible_map.dart';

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
      contains('version: $appVersion+'),
    );
  });

  testWidgets('the About page names the maker and source', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: AppInfoScreen()));
    expect(find.textContaining('Made by GhostKrampus'), findsOneWidget);
    expect(find.text(sourceAddress), findsOneWidget);
  });

  testWidgets('the timeline starts with the oldest books', (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: TimelineScreen(repository: repository)),
    );
    expect(find.text('Before 500 BC'), findsOneWidget);
  });
}
