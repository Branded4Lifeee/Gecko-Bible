import 'package:sqlite3/sqlite3.dart';

import 'bible_repository.dart';

/// One Hebrew, Aramaic or Greek word in a verse.
class Word {
  const Word({
    required this.text,
    required this.translit,
    required this.gloss,
    required this.strong,
    required this.morph,
  });

  final String text;
  final String translit;
  final String gloss;
  final String strong;
  final String morph;
}

class LexiconEntry {
  const LexiconEntry({
    required this.lemma,
    required this.translit,
    required this.gloss,
    required this.definition,
  });

  final String lemma;
  final String translit;
  final String gloss;
  final String definition;
}

class DictionaryEntry {
  const DictionaryEntry(this.term, this.body);

  final String term;
  final String body;
}

/// Word study, commentary and dictionary lookups.
class StudyRepository {
  const StudyRepository(this._db);

  final Database _db;

  List<Word> words(Passage passage) => [
    for (final row in _db.select(
      'SELECT text, translit, gloss, strong, morph FROM word '
      'WHERE book = ? AND chapter = ? AND verse = ? ORDER BY pos',
      [passage.book, passage.chapter, passage.verse],
    ))
      Word(
        text: row['text'] as String,
        translit: row['translit'] as String,
        gloss: row['gloss'] as String,
        strong: row['strong'] as String,
        morph: row['morph'] as String,
      ),
  ];

  LexiconEntry? lexicon(String strong) {
    final rows = _db.select(
      'SELECT lemma, translit, gloss, definition FROM lexicon '
      'WHERE strong = ?',
      [strong],
    );
    if (rows.isEmpty) return null;
    final row = rows.first;
    return LexiconEntry(
      lemma: row['lemma'] as String,
      translit: row['translit'] as String,
      gloss: row['gloss'] as String,
      definition: row['definition'] as String,
    );
  }

  /// Verses that use a word, in Bible order.
  List<Passage> occurrences(String strong) => [
    for (final row in _db.select(
      'SELECT DISTINCT book, chapter, verse FROM word '
      'WHERE strong = ? ORDER BY book, chapter, verse',
      [strong],
    ))
      Passage(row['book'] as int, row['chapter'] as int, row['verse'] as int),
  ];

  /// The comment covering a verse: the nearest one starting at or before it.
  String? commentary(Passage passage) {
    final rows = _db.select(
      'SELECT body FROM commentary WHERE book = ? AND chapter = ? '
      'AND verse <= ? ORDER BY verse DESC LIMIT 1',
      [passage.book, passage.chapter, passage.verse],
    );
    return rows.isEmpty ? null : rows.first['body'] as String;
  }

  List<DictionaryEntry> dictionary(String prefix, {int limit = 50}) => [
    for (final row in _db.select(
      'SELECT term, body FROM dictionary WHERE term LIKE ? '
      'ORDER BY term COLLATE NOCASE LIMIT ?',
      ['${prefix.trim()}%', limit],
    ))
      DictionaryEntry(row['term'] as String, row['body'] as String),
  ];
}
