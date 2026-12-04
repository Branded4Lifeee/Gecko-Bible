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
