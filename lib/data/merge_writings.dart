import 'package:sqlite3/sqlite3.dart';

/// Copies the smaller databases into [biblePath].
///
/// They ship separately so that adding to them does not mean replacing the much
/// larger main database in the repository.
void mergeWritings(String biblePath, String writingsPath, String studyPath) {
  final db = sqlite3.open(biblePath);
  try {
    db.execute('ATTACH DATABASE ? AS extra', [writingsPath]);
    db.execute('ATTACH DATABASE ? AS study', [studyPath]);
    db.execute('BEGIN');
    db.execute('INSERT INTO book SELECT * FROM extra.book');
    // The smaller database carries newer copies of a few of the main books.
    db.execute(
      'DELETE FROM verse WHERE book IN (SELECT DISTINCT book FROM extra.verse)',
    );
    db.execute('INSERT INTO verse SELECT * FROM extra.verse');
    db.execute('CREATE TABLE book_info AS SELECT * FROM extra.book_info');
    for (final table in ['name', 'mention', 'link', 'note', 'guess']) {
      db.execute('CREATE TABLE $table AS SELECT * FROM extra.$table');
    }
    for (final table in ['jfb', 'smith']) {
      db.execute('CREATE TABLE $table AS SELECT * FROM study.$table');
    }
    db.execute('CREATE INDEX mention_verse ON mention(book, chapter, verse)');
    db.execute('CREATE INDEX mention_name ON mention(name)');
    db.execute('CREATE INDEX link_from ON link(book, chapter, verse)');
    db.execute('CREATE INDEX link_to ON link(to_book, to_chapter, to_verse)');
    db.execute('CREATE INDEX note_verse ON note(book, chapter, verse)');
    db.execute('CREATE INDEX guess_verse ON guess(book, chapter, verse)');
    db.execute('CREATE INDEX jfb_verse ON jfb(book, chapter, verse)');
    db.execute('CREATE INDEX smith_term ON smith(term COLLATE NOCASE)');
    db.execute('COMMIT');
    db.execute('DETACH DATABASE extra');
    db.execute('DETACH DATABASE study');
  } finally {
    db.close();
  }
}
