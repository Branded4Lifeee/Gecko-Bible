import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/data/sections.dart';
import 'package:gecko_bible/data/user_data.dart';
import 'package:gecko_bible/study/study_screen.dart';
import 'package:sqlite3/sqlite3.dart';

import 'test_repository.dart';

void main() {
  late BibleRepository repository;
  setUpAll(() => repository = openTestRepository());
  tearDownAll(() => repository.close());

  test('every book has a date and its section is explained', () {
    for (final book in repository.books) {
      expect(book.date, isNotEmpty, reason: book.name);
      expect(sectionNotes[book.section], isNotNull, reason: book.section);
    }
  });

  testWidgets('the study view gathers a verse onto one page', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: StudyScreen(
          repository: repository,
          passage: const Passage(1, 1, 1),
          userData: UserData(sqlite3.openInMemory()),
        ),
      ),
    );
    for (final title in [
      'About Genesis',
      'Words',
      'Linked passages',
      'Commentary',
    ]) {
      expect(find.text(title), findsOneWidget);
    }
  });

  testWidgets('a book without study data says so', (tester) async {
    final book = repository.books.firstWhere(
      (b) => b.name == 'Gospel of Thomas',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: StudyScreen(
          repository: repository,
          passage: Passage(
            book.id,
            1,
            repository.chapter(Passage(book.id, 1)).first.number,
          ),
          userData: UserData(sqlite3.openInMemory()),
        ),
      ),
    );
    expect(find.textContaining('available for this verse yet'), findsOneWidget);
  });
}
