import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';

import 'study_repository.dart';

class Book {
  const Book({
    required this.id,
    required this.name,
    required this.section,
    required this.chapters,
  });

  final int id;
  final String name;
  final String section;
  final int chapters;
}

/// A chapter, optionally pointing at one verse in it.
class Passage {
  const Passage(this.book, this.chapter, [this.verse]);

  final int book;
  final int chapter;
  final int? verse;
}

enum OriginalLanguage {
  hebrew('he', TextDirection.rtl),
  aramaic('arc', TextDirection.rtl),
  greek('el', TextDirection.ltr);

  const OriginalLanguage(this.code, this.direction);

  final String code;
  final TextDirection direction;
}

class Verse {
  const Verse({
    required this.label,
    required this.english,
    this.heading,
    this.original,
    this.language,
  });

  /// Printed verse number. "0" is a psalm title; ranges look like "15-16".
  final String label;
  final String english;
  final String? heading;
  final String? original;
  final OriginalLanguage? language;

  int get number => int.parse(label.split(RegExp(r'\D')).first);
}

class CrossReference {
  const CrossReference(this.target, this.label, this.preview);

  final Passage target;
  final String label;
  final String preview;
}

class BibleRepository {
  BibleRepository(this._db)
    : books = _loadBooks(_db),
      study = StudyRepository(_db);

  /// Bump when assets/bible.db.gz changes so devices unpack the new copy.
  static const contentVersion = 2;

  final Database _db;
  final List<Book> books;
  final StudyRepository study;

  static Future<BibleRepository> openBundled() async {
    final directory = await getApplicationSupportDirectory();
    final file = File('${directory.path}/bible-$contentVersion.db');
    if (!file.existsSync()) {
      final packed = await rootBundle.load('assets/bible.db.gz');
      final partial = File('${file.path}.partial');
      await partial.writeAsBytes(
        gzip.decode(
          packed.buffer.asUint8List(packed.offsetInBytes, packed.lengthInBytes),
        ),
      );
      await partial.rename(file.path);
    }
    return BibleRepository(sqlite3.open(file.path, mode: OpenMode.readOnly));
  }

  static List<Book> _loadBooks(Database db) => [
    for (final row in db.select(
      'SELECT id, name, section, MAX(chapter) AS chapters '
      'FROM book JOIN verse ON verse.book = book.id '
      'GROUP BY id ORDER BY id',
    ))
      Book(
        id: row['id'] as int,
        name: row['name'] as String,
        section: row['section'] as String,
        chapters: row['chapters'] as int,
      ),
  ];

  Book book(int id) => books.firstWhere((book) => book.id == id);

  List<Verse> chapter(Passage passage) => [
    for (final row in _query(
      'SELECT label, heading, english, original, lang FROM verse '
      'WHERE book = ? AND chapter = ? ORDER BY ord',
      [passage.book, passage.chapter],
    ))
      Verse(
        label: row['label'] as String,
        heading: row['heading'] as String?,
        english: row['english'] as String,
        original: row['original'] as String?,
        language: OriginalLanguage.values
            .where((language) => language.code == row['lang'])
            .firstOrNull,
      ),
  ];

  /// Related passages for one verse, strongest first.
  List<CrossReference> crossReferences(Passage passage, {int limit = 30}) => [
    for (final row in _query(
      'SELECT to_book, to_chapter, to_verse, to_end, english '
      'FROM xref JOIN verse ON verse.book = to_book '
      'AND verse.chapter = to_chapter '
      'AND verse.label = CAST(to_verse AS TEXT) '
      'WHERE xref.book = ? AND xref.chapter = ? AND xref.verse = ? '
      'ORDER BY votes DESC LIMIT ?',
      [passage.book, passage.chapter, passage.verse, limit],
    ))
      _crossReference(row),
  ];

  CrossReference _crossReference(Row row) {
    final target = Passage(
      row['to_book'] as int,
      row['to_chapter'] as int,
      row['to_verse'] as int,
    );
    final end = row['to_end'] as String?;
    return CrossReference(
      target,
      '${book(target.book).name} ${target.chapter}:${target.verse}'
      '${end == null ? '' : '–$end'}',
      row['english'] as String,
    );
  }

  /// The chapter before (-1) or after (+1), crossing book boundaries.
  Passage? adjacent(Passage passage, int step) {
    final index = books.indexWhere((book) => book.id == passage.book);
    final chapter = passage.chapter + step;
    if (chapter >= 1 && chapter <= books[index].chapters) {
      return Passage(passage.book, chapter);
    }
    final next = index + step;
    if (next < 0 || next >= books.length) return null;
    return Passage(books[next].id, step > 0 ? 1 : books[next].chapters);
  }

  ResultSet _query(String sql, List<Object?> parameters) =>
      _db.select(sql, parameters);

  void close() => _db.close();
}
