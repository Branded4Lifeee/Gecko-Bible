import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:sqlite3/sqlite3.dart';

import 'bible_repository.dart';

/// What the reader has attached to one verse.
class Mark {
  const Mark({this.highlight, this.bookmarked = false, this.note = ''});

  /// Index into the highlight colours, or null when not highlighted.
  final int? highlight;
  final bool bookmarked;
  final String note;

  bool get isEmpty => highlight == null && !bookmarked && note.isEmpty;
}

/// Highlights, bookmarks and notes, kept in their own database so that content
/// updates never touch them.
class UserData extends ChangeNotifier {
  UserData(this._db) {
    _db.execute(
      'CREATE TABLE IF NOT EXISTS mark('
      'book INTEGER, chapter INTEGER, verse INTEGER, highlight INTEGER, '
      'bookmarked INTEGER NOT NULL, note TEXT NOT NULL, '
      'PRIMARY KEY(book, chapter, verse))',
    );
  }

  final Database _db;

  Mark mark(Passage passage) {
    final rows = _db.select(
      'SELECT * FROM mark WHERE book = ? AND chapter = ? AND verse = ?',
      [passage.book, passage.chapter, passage.verse],
    );
    return rows.isEmpty ? const Mark() : _mark(rows.first);
  }

  /// Marks in one chapter, by verse number.
  Map<int, Mark> chapter(Passage passage) => {
    for (final row in _db.select(
      'SELECT * FROM mark WHERE book = ? AND chapter = ?',
      [passage.book, passage.chapter],
    ))
      row['verse'] as int: _mark(row),
  };

  List<(Passage, Mark)> all() => [
    for (final row in _db.select(
      'SELECT * FROM mark ORDER BY book, chapter, verse',
    ))
      (
        Passage(row['book'] as int, row['chapter'] as int, row['verse'] as int),
        _mark(row),
      ),
  ];

  /// The marks changed most recently, newest first.
  List<(Passage, Mark)> recent(int limit) => [
    // Saving replaces the row, which gives it the highest row number.
    for (final row in _db.select(
      'SELECT * FROM mark ORDER BY rowid DESC LIMIT ?',
      [limit],
    ))
      (
        Passage(row['book'] as int, row['chapter'] as int, row['verse'] as int),
        _mark(row),
      ),
  ];

  void save(Passage passage, Mark mark) {
    final key = [passage.book, passage.chapter, passage.verse];
    if (mark.isEmpty) {
      _db.execute(
        'DELETE FROM mark WHERE book = ? AND chapter = ? AND verse = ?',
        key,
      );
    } else {
      _db.execute('INSERT OR REPLACE INTO mark VALUES(?, ?, ?, ?, ?, ?)', [
        ...key,
        mark.highlight,
        mark.bookmarked ? 1 : 0,
        mark.note,
      ]);
    }
    notifyListeners();
  }

  /// Every mark as text that [restore] can read back.
  String backup() => jsonEncode({
    'geckoBible': 1,
    'marks': [
      for (final (passage, mark) in all())
        [
          passage.book,
          passage.chapter,
          passage.verse,
          mark.highlight,
          mark.bookmarked,
          mark.note,
        ],
    ],
  });

  /// Adds the marks in a backup, replacing any on the same verses. Returns how
  /// many were read; throws [FormatException] without changing anything if the
  /// text is not a backup.
  int restore(String text) {
    final data = jsonDecode(text);
    if (data is! Map || data['geckoBible'] != 1 || data['marks'] is! List) {
      throw const FormatException('Not a Gecko Bible backup');
    }
    final marks = <(Passage, Mark)>[];
    for (final entry in data['marks'] as List) {
      if (entry case [
        int book,
        int chapter,
        int verse,
        int? highlight,
        bool bookmarked,
        String note,
      ] when highlight == null || (highlight >= 0 && highlight < 4)) {
        marks.add((
          Passage(book, chapter, verse),
          Mark(highlight: highlight, bookmarked: bookmarked, note: note),
        ));
      } else {
        throw const FormatException('Damaged backup');
      }
    }
    for (final (passage, mark) in marks) {
      save(passage, mark);
    }
    return marks.length;
  }

  Mark _mark(Row row) => Mark(
    highlight: row['highlight'] as int?,
    bookmarked: row['bookmarked'] == 1,
    note: row['note'] as String,
  );

  void close() {
    _db.close();
    super.dispose();
  }
}
