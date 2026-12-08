import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/connect/arc_data.dart';
import 'package:gecko_bible/connect/web_screen.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:sqlite3/sqlite3.dart';

import 'test_repository.dart';

void main() {
  late ArcData data;
  setUpAll(() {
    data = ArcData.parse(File('assets/arcs.bin.gz').readAsBytesSync());
  });

  test('the file holds every cross-reference of the database', () {
    final directory = Directory.systemTemp.createTempSync('arcs');
    final file = File('${directory.path}/bible.db')
      ..writeAsBytesSync(
        gzip.decode(File('assets/bible.db.gz').readAsBytesSync()),
      );
    final db = sqlite3.open(file.path, mode: OpenMode.readOnly);
    final stored = db.select('SELECT COUNT(*) AS n FROM xref').first['n'];
    db.dispose();
    expect(data.links, stored);
    expect(data.links, greaterThan(216000));
  });

  test('the website carries the same file', () {
    expect(
      File('docs/site/arcs.bin.gz').readAsBytesSync(),
      File('assets/arcs.bin.gz').readAsBytesSync(),
    );
  });

  test('every link starts and ends on the line, in order', () {
    expect(data.books, hasLength(66));
    expect(data.books.first.code, 'GEN');
    expect(data.books.last.code, 'REV');
    expect(data.books.any((book) => book.section == 'Apocrypha'), isFalse);
    var covered = 0;
    for (final book in data.books) {
      expect(book.start, covered, reason: book.name);
      expect(book.chapters.fold<int>(0, (sum, n) => sum + n), book.count);
      covered = book.end;
    }
    expect(covered, data.verses);
    for (var i = 0; i < data.links; i++) {
      expect(data.from[i] <= data.to[i] && data.to[i] < data.verses, isTrue);
      expect(data.weight[i], inInclusiveRange(1, 255));
    }
  });

  test('kinds add up and books are told apart', () {
    final counts = data.kindCounts;
    expect(counts.values.fold<int>(0, (sum, n) => sum + n), data.links);
    expect(counts[ArcKind.apocrypha], 0);
    expect(counts[ArcKind.mixed], greaterThan(0));
    final matthew = data.books.indexWhere((book) => book.code == 'MAT');
    final (total, others) = data.partners(matthew);
    expect(total, others.fold<int>(0, (sum, n) => sum + n));
    final top = [for (var i = 0; i < others.length; i++) i]
      ..sort((a, b) => others[b].compareTo(others[a]));
    expect(data.books[top.first].section, isNotEmpty);
  });

  test('drawing fills the picture and a highlight changes it', () {
    final whole = drawArcs(ArcDrawing(data, 240, 80));
    expect(whole, hasLength(240 * 80 * 4));
    for (var p = 3; p < whole.length; p += 4) {
      expect(whole[p], 255);
    }
    final isaiah = data.books.indexWhere((book) => book.code == 'ISA');
    final lit = drawArcs(ArcDrawing(data, 240, 80, highlight: isaiah));
    expect(lit, isNot(equals(whole)));
    // Some places hold arcs: they are not all the sky's color.
    final sky = Uint8List.fromList([
      (arcBackground >> 16) & 255,
      (arcBackground >> 8) & 255,
      arcBackground & 255,
    ]);
    var drawn = 0;
    for (var p = 0; p < whole.length; p += 4) {
      if (whole[p] != sky[0] || whole[p + 1] != sky[1]) drawn++;
    }
    expect(drawn, greaterThan(1000));
  });

  testWidgets('the screen draws the links and tells about the book touched', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final BibleRepository repository = openTestRepository();
    addTearDown(repository.close);
    Passage? went;
    await tester.pumpWidget(
      MaterialApp(
        home: WebScreen(repository: repository, onGo: (p) => went = p),
      ),
    );
    Future<void> until(Finder finder) async {
      for (var i = 0; i < 400 && finder.evaluate().isEmpty; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
      }
      expect(finder, findsWidgets);
    }

    await until(find.textContaining('All 216,365 links'));
    await until(find.textContaining('Old Testament to New Testament'));
    expect(
      find.textContaining('Old Testament to New Testament'),
      findsOneWidget,
    );
    expect(find.textContaining('Apocrypha, either end'), findsNothing);
    final arcs = find.byWidgetPredicate(
      (widget) => widget is Semantics && widget.properties.image == true,
    );
    await until(arcs);
    await tester.tapAt(tester.getCenter(arcs.first));
    await until(find.textContaining('links begin or end in'));
    await tester.pump();
    await tester.ensureVisible(find.textContaining('Open '));
    await tester.pump();
    await tester.tap(find.textContaining('Open '));
    expect(went, isNotNull);
  });
}
