/// Tyndale Open Study Notes: notes on the verses, an introduction to each book, and
/// articles on people and themes. Made by tool/build_tyndale.py into
/// assets/tyndale.db.gz.
///
/// Adapted from Tyndale Open Study Notes. The original work by Tyndale House
/// Publishers is available for free at http://www.tyndaleopenresources.com.
/// Copyright 2022 Tyndale House Publishers, CC BY-SA 4.0.
library;

import 'package:sqlite3/sqlite3.dart';

import 'bible_repository.dart';

/// The line that goes with every use of the notes.
const tyndaleCredit =
    'Adapted from Tyndale Open Study Notes. The original work by Tyndale House '
    'Publishers is available for free at tyndaleopenresources.com. '
    '© 2022 Tyndale House Publishers, CC BY-SA 4.0. Formatting changed; the '
    'words are as published.';

/// A note on a verse, or on a stretch of them.
class StudyNote {
  const StudyNote({
    required this.chapter,
    required this.verse,
    required this.endChapter,
    required this.endVerse,
    required this.body,
  });

  final int chapter;
  final int verse;
  final int endChapter;
  final int endVerse;

  /// In the markup of tool/build_tyndale.py, one block to a line.
  final String body;

  /// Whether it is about more than one verse.
  bool get isRange => endChapter != chapter || endVerse != verse;

  /// Whether the note is about [passage]'s verse (or begins in its chapter, when
  /// no verse is named).
  bool covers(Passage passage) {
    final at = passage.verse ?? 1;
    final afterStart =
        passage.chapter > chapter ||
        (passage.chapter == chapter && at >= verse);
    final beforeEnd =
        passage.chapter < endChapter ||
        (passage.chapter == endChapter && at <= endVerse);
    return afterStart && beforeEnd;
  }

  /// Whether it begins at [passage]'s verse.
  bool startsAt(Passage passage) =>
      passage.chapter == chapter && (passage.verse ?? 1) == verse;

  /// "1:1", "1:1-3" or "1:1–2:3".
  String get label {
    if (endChapter != chapter) return '$chapter:$verse–$endChapter:$endVerse';
    return endVerse == verse ? '$chapter:$verse' : '$chapter:$verse–$endVerse';
  }
}

/// What to know about a book, in a few lines, and the longer introduction.
class BookIntro {
  const BookIntro({
    required this.purpose,
    required this.author,
    required this.date,
    required this.setting,
    required this.body,
  });

  final String purpose;
  final String author;
  final String date;
  final String setting;
  final String body;

  /// The four facts, with their names, leaving out any that is empty.
  List<(String, String)> get facts => [
    for (final (name, text) in [
      ('Purpose', purpose),
      ('Author', author),
      ('Date', date),
      ('Setting', setting),
    ])
      if (text.isNotEmpty) (name, text),
  ];
}

/// An article on a person or a theme.
class Article {
  const Article({
    required this.id,
    required this.isPerson,
    required this.title,
  });

  final int id;
  final bool isPerson;
  final String title;
}

class TyndaleRepository {
  TyndaleRepository(this._db);

  /// Null where the database was not unpacked, and then nothing is offered.
  final Database? _db;

  bool get available => _db != null;

  void close() => _db?.close();

  /// Every note about [passage]'s verse: first the notes on that verse alone,
  /// then those on a wider passage, first the ones that begin there and then the
  /// ones that begin earlier, each in the order of the book.
  List<StudyNote> notesAt(Passage passage) {
    final db = _db;
    if (db == null) return const [];
    final found = [
      for (final row in db.select(
        'SELECT c1, v1, c2, v2, body FROM note '
        'WHERE book = ? AND c1 <= ? AND c2 >= ? ORDER BY seq',
        [passage.book, passage.chapter, passage.chapter],
      ))
        StudyNote(
          chapter: row['c1'] as int,
          verse: row['v1'] as int,
          endChapter: row['c2'] as int,
          endVerse: row['v2'] as int,
          body: row['body'] as String,
        ),
    ].where((note) => note.covers(passage)).toList();
    return [
      ...found.where((note) => !note.isRange),
      ...found.where((note) => note.isRange && note.startsAt(passage)),
      ...found.where((note) => note.isRange && !note.startsAt(passage)),
    ];
  }

  /// How many notes begin in the chapter, to say what is there.
  int countIn(Passage passage) =>
      _db?.select('SELECT COUNT(*) AS n FROM note WHERE book = ? AND c1 = ?', [
            passage.book,
            passage.chapter,
          ]).first['n']
          as int? ??
      0;

  /// The introduction to a book, or null.
  BookIntro? intro(int book) {
    final rows =
        _db?.select(
          'SELECT purpose, author, date, setting, body FROM intro WHERE book = ?',
          [book],
        ) ??
        const <Row>[];
    if (rows.isEmpty) return null;
    final row = rows.first;
    return BookIntro(
      purpose: row['purpose'] as String,
      author: row['author'] as String,
      date: row['date'] as String,
      setting: row['setting'] as String,
      body: row['body'] as String,
    );
  }

  /// Every article, in the order of their titles.
  List<Article> articles() => [
    for (final row
        in _db?.select('SELECT id, kind, title FROM article ORDER BY id') ??
            const <Row>[])
      Article(
        id: row['id'] as int,
        isPerson: row['kind'] == 'person',
        title: row['title'] as String,
      ),
  ];

  /// The words of an article.
  String body(Article article) =>
      _db?.select('SELECT body FROM article WHERE id = ?', [
            article.id,
          ]).firstOrNull?['body']
          as String? ??
      '';
}
