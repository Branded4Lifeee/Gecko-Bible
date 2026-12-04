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
    db.execute('COMMIT');
    db.execute('DETACH DATABASE extra');
  } finally {
    db.close();
  }
}
