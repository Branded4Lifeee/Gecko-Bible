/// The Syriac New Testament and James Murdock's English of it, made by
/// tool/build_peshitta.py into assets/peshitta.db.gz.
///
/// The Syriac is the Peshitta as the British and Foreign Bible Society printed
/// it in 1905 (public domain), and the English is Murdock's literal
/// translation of that Syriac, published in 1852 (public domain). Both came
/// from the CrossWire Bible Society's modules.
library;

import 'package:sqlite3/sqlite3.dart';

/// The line that goes with the Syriac text wherever it is shown.
const peshittaCredit =
    'Syriac text: the Peshitta New Testament as printed by the British and '
    'Foreign Bible Society in 1905, public domain, from the CrossWire Bible '
    'Society (courtesy John Richards). English: James Murdock, The New '
    'Testament, a literal translation from the Syriac Peshito version (1852), '
    'public domain. Syriac letters: Noto Sans Syriac, SIL Open Font License.';

/// One verse of the Syriac New Testament.
class SyriacVerse {
  const SyriacVerse(this.number, this.syriac, this.english);

  final int number;

  /// The Syriac, with no vowel marks, to be set right to left.
  final String syriac;

  /// Murdock's English. Null where he reads the verse with the one before it.
  final String? english;
}

class PeshittaRepository {
  PeshittaRepository(this._db);

  /// Null where the database was not unpacked, and then nothing is offered.
  final Database? _db;

  bool get available => _db != null;

  void close() => _db?.close();

  /// The ids of the books that have Syriac text.
  Set<int> get books => {
    for (final row
        in _db?.select('SELECT DISTINCT book FROM verse') ?? const <Row>[])
      row['book'] as int,
  };

  /// The number of chapters the Syriac has for a book, or 0.
  int chapters(int book) =>
      (_db?.select('SELECT MAX(chapter) AS last FROM verse WHERE book = ?', [
            book,
          ]).first['last']
          as int?) ??
      0;

  List<SyriacVerse> chapter(int book, int chapter) => [
    for (final row
        in _db?.select(
              'SELECT verse, syriac, english FROM verse '
              'WHERE book = ? AND chapter = ? ORDER BY verse',
              [book, chapter],
            ) ??
            const <Row>[])
      SyriacVerse(
        row['verse'] as int,
        row['syriac'] as String,
        row['english'] as String?,
      ),
  ];
}
