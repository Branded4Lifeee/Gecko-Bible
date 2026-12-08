import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/data/charts.dart';
import 'package:gecko_bible/study/charts_screen.dart';

import 'test_repository.dart';

void main() {
  late BibleRepository repository;
  late Charts charts;

  setUpAll(() {
    repository = openTestRepository();
    charts = Charts.parse(File('assets/charts.json.gz').readAsBytesSync());
  });
  tearDownAll(() => repository.close());

  test('the file holds the family trees and the tables', () {
    expect(charts.trees.length, 7);
    expect(charts.tables.length, 10);
    for (final tree in charts.trees) {
      expect(tree.people, greaterThan(2), reason: tree.title);
      expect(tree.intro, isNotEmpty, reason: tree.title);
    }
    for (final table in charts.tables) {
      expect(table.rows, greaterThan(5), reason: table.title);
      for (final group in table.groups) {
        for (final row in group.rows) {
          expect(
            row.length,
            table.columns.length,
            reason: '${table.title}: ${row.first.text}',
          );
        }
      }
    }
  });

  test('every place points at a real verse', () {
    void check(ChartPlace? place, String where) {
      if (place == null) return;
      final passage = chartPassage(repository, place);
      expect(passage, isNotNull, reason: '$where: ${place.code}');
      expect(
        repository.verseText(passage!),
        isNotEmpty,
        reason: '$where: ${chartReference(repository, place)}',
      );
    }

    for (final tree in charts.trees) {
      for (final row in tree.rows) {
        check(row.place, '${tree.title}/${row.name}');
      }
    }
    for (final table in charts.tables) {
      for (final group in table.groups) {
        for (final row in group.rows) {
          for (final cell in row) {
            check(cell.place, '${table.title}/${row.first.text}');
          }
        }
      }
    }
  });

  test('the two lines of Jesus run from the right people to him', () {
    final matthew = charts.tree('matthew-line')!;
    final names = [
      for (final row in matthew.rows)
        if (row.heading == null) row.name,
    ];
    expect(names.first, 'Abraham');
    expect(names.last, 'Jesus');
    expect(names, containsAll(['David', 'Solomon', 'Jeconiah', 'Joseph']));
    expect(matthew.rows.where((row) => row.heading != null).length, 3);

    final luke = charts.tree('luke-line')!;
    final lukeNames = [
      for (final row in luke.rows)
        if (row.heading == null) row.name,
    ];
    expect(lukeNames.first, 'God');
    expect(lukeNames[1], 'Adam');
    expect(lukeNames.last, 'Jesus');
    expect(lukeNames.indexOf('Adam'), lessThan(lukeNames.indexOf('Abraham')));
    expect(lukeNames.indexOf('Abraham'), lessThan(lukeNames.indexOf('David')));
    expect(lukeNames, contains('Nathan'));
    expect(lukeNames, isNot(contains('Solomon')));
    // Luke names 76 people from God to Jesus, counting each time.
    expect(lukeNames.length, 78);
  });

  test('a branch indents and a single line does not', () {
    final abraham = charts.tree('abraham')!;
    expect(abraham.rows.first.name, 'Abraham');
    expect(abraham.rows.first.depth, 0);
    final isaac = abraham.rows.firstWhere((row) => row.name == 'Isaac');
    expect(isaac.depth, 1);
    final jacob = abraham.rows.firstWhere((row) => row.name == 'Jacob');
    expect(jacob.depth, 2);
    final joseph = abraham.rows.firstWhere((row) => row.name == 'Joseph');
    expect(joseph.depth, 3);
    final adam = charts.tree('adam')!;
    final deepest = adam.rows
        .map((row) => row.depth)
        .reduce((a, b) => a > b ? a : b);
    expect(deepest, lessThan(6), reason: 'long single lines stay narrow');
  });

  test('the Gospels side by side has the four Gospels', () {
    final harmony = charts.table('harmony')!;
    expect(harmony.columns, ['Event', 'Matthew', 'Mark', 'Luke', 'John']);
    expect(harmony.chips, isTrue);
    final empty = harmony.groups.first.rows.firstWhere(
      (row) => row.first.text == 'The empty tomb',
    );
    expect(empty.skip(1).every((cell) => cell.place != null), isTrue);
    final cana = harmony.groups.first.rows.firstWhere(
      (row) => row.first.text == 'The wedding at Cana',
    );
    expect(cana[1].isEmpty, isTrue);
    expect(cana[4].place?.code, 'JHN');
  });

  test('the kings run in order and every king has a verdict', () {
    final kings = charts.table('kings')!;
    expect(kings.groups.length, 3);
    final judah = kings.groups[1].rows.map((row) => row.first.text).toList();
    expect(judah.first, 'Rehoboam');
    expect(judah.last, 'Zedekiah');
    expect(judah.length, 20);
    final israel = kings.groups[2].rows.map((row) => row.first.text).toList();
    expect(israel.first, 'Jeroboam I');
    expect(israel.last, 'Hoshea');
    expect(israel.length, 19);
    for (final group in kings.groups) {
      for (final row in group.rows) {
        expect(row[2].text, isNotEmpty, reason: row.first.text);
      }
    }
  });

  test('the charts keep to plain words', () {
    final banned = RegExp(
      r'\b(kids?|adults?|children)\b',
      caseSensitive: false,
    );
    for (final tree in charts.trees) {
      final words = [
        tree.title,
        tree.under,
        tree.intro,
        for (final row in tree.rows) ...[row.name, row.note, row.heading ?? ''],
      ].join(' ');
      expect(banned.hasMatch(words), isFalse, reason: tree.title);
    }
    for (final table in charts.tables) {
      final words = [
        table.title,
        table.under,
        table.intro,
        for (final group in table.groups)
          for (final row in group.rows)
            for (final cell in row) cell.text,
      ].join(' ');
      expect(banned.hasMatch(words), isFalse, reason: table.title);
    }
  });

  Future<void> until(WidgetTester tester, Finder finder) async {
    for (var i = 0; i < 200 && finder.evaluate().isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
      await tester.pump();
    }
    expect(finder, findsWidgets);
  }

  testWidgets('a family tree opens and a person leads to the text', (
    tester,
  ) async {
    Passage? went;
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async =>
                  went = await Navigator.of(context).push<Passage>(
                    MaterialPageRoute(
                      builder: (_) => ChartsScreen(repository: repository),
                    ),
                  ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pump();
    await until(tester, find.text('Family trees'));
    final tile = find.text("Matthew's line from Abraham");
    await tester.ensureVisible(tile);
    await tester.pumpAndSettle();
    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(find.text('From Abraham to David'), findsOneWidget);
    final jesus = find.text('Jesus');
    await tester.ensureVisible(jesus);
    await tester.pumpAndSettle();
    await tester.tap(jesus);
    await tester.pumpAndSettle();
    expect(went?.chapter, 1);
    expect(went?.verse, 16);
    expect(repository.book(went!.book).name, 'Matthew');
  });

  testWidgets('a table opens and a place leads to the text', (tester) async {
    Passage? went;
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async =>
                  went = await Navigator.of(context).push<Passage>(
                    MaterialPageRoute(
                      builder: (_) => ChartsScreen(repository: repository),
                    ),
                  ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pump();
    await until(tester, find.text('Charts'));
    final tile = find.text('The Gospels side by side');
    await tester.ensureVisible(tile);
    await tester.pumpAndSettle();
    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(find.text('The Gospels side by side'), findsWidgets);
    final link = find.text('Luke 2:1');
    await tester.ensureVisible(link);
    await tester.pumpAndSettle();
    await tester.tap(link);
    await tester.pumpAndSettle();
    expect(repository.book(went!.book).name, 'Luke');
    expect(went?.chapter, 2);
    expect(went?.verse, 1);
  });
}
