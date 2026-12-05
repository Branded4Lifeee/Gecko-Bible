import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/data/user_data.dart';
import 'package:gecko_bible/study/study_screen.dart';
import 'package:sqlite3/sqlite3.dart';

import 'test_repository.dart';

void main() {
  late BibleRepository repository;
  setUpAll(() => repository = openTestRepository());
  tearDownAll(() => repository.close());

  int count(bool Function(Passage) has) =>
      repository.books.where((b) => b.id >= 84).where((b) {
        for (var c = 1; c <= b.chapters; c++) {
          for (final v in repository.chapter(Passage(b.id, c))) {
            if (v.label != '0' && has(Passage(b.id, c, v.number))) return true;
          }
        }
        return false;
      }).length;

  test('most later books now have notes and names', () {
    expect(count((p) => repository.notes(p).isNotEmpty), greaterThan(55));
    expect(
      count((p) => repository.matchedNames(p).isNotEmpty),
      greaterThan(85),
    );
  });

  test('the second commentary and dictionary answer', () {
    expect(repository.study.fuller(const Passage(58, 3, 16)), isNotEmpty);
    expect(
      repository.study.define('Aaron').map((e) => e.source),
      containsAll(['Easton', 'Smith']),
    );
    expect(repository.study.definable('And Aaron said'), ['Aaron']);
  });

  testWidgets('an extra book offers notes and dictionary words', (
    tester,
  ) async {
    final book = repository.books.firstWhere(
      (b) => b.name == 'Protevangelium of James',
    );
    final passage = [
      for (var v = 1; v < 30; v++) Passage(book.id, 1, v),
    ].firstWhere((p) => repository.notes(p).isNotEmpty);
    await tester.pumpWidget(
      MaterialApp(
        home: StudyScreen(
          repository: repository,
          passage: passage,
          userData: UserData(sqlite3.openInMemory()),
        ),
      ),
    );
    expect(find.text("Translators' notes"), findsOneWidget);
    expect(find.text('Dictionary'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
