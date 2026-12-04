import 'package:sqlite3/sqlite3.dart';

/// Copies the books and introductions in [writingsPath] into [biblePath].
///
/// They ship separately so that adding books does not mean replacing the much
/// larger main database in the repository.
void mergeWritings(String biblePath, String writingsPath) {
  final db = sqlite3.open(biblePath);
  try {
    db.execute('ATTACH DATABASE ? AS extra', [writingsPath]);
    db.execute('BEGIN');
    db.execute('INSERT INTO book SELECT * FROM extra.book');
    db.execute('INSERT INTO verse SELECT * FROM extra.verse');
    db.execute('CREATE TABLE book_info AS SELECT * FROM extra.book_info');
    for (final table in ['name', 'mention', 'link']) {
      db.execute('CREATE TABLE $table AS SELECT * FROM extra.$table');
    }
    db.execute('CREATE INDEX mention_verse ON mention(book, chapter, verse)');
    db.execute('CREATE INDEX mention_name ON mention(name)');
    db.execute('CREATE INDEX link_from ON link(book, chapter, verse)');
    db.execute('CREATE INDEX link_to ON link(to_book, to_chapter, to_verse)');
    db.execute('COMMIT');
    db.execute('DETACH DATABASE extra');
  } finally {
    db.close();
  }
}
