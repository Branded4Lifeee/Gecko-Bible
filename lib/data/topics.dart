/// Nave's Topical Bible: subjects and the passages that speak of them. The data
/// is made by tool/build_topics.py into assets/topics.db.gz.
library;

import 'package:sqlite3/sqlite3.dart';

import 'bible_repository.dart';

/// A subject, such as "Faith" or "Aaron".
class Topic {
  const Topic(this.id, this.term);

  final int id;
  final String term;
}

/// A stretch of verses a topic points to. A verse of 0 means a whole chapter.
class TopicPassage {
  const TopicPassage(
    this.book,
    this.chapter,
    this.verse,
    this.endChapter,
    this.endVerse,
  );

  /// Reads "7.12.13-15" style text as the database keeps it: the book, the
  /// chapter and verse, then "-" and the end of the stretch when there is one.
  factory TopicPassage.parse(String text) {
    final ends = text.split('-');
    final start = ends.first.split('.').map(int.parse).toList();
    final end = ends.length > 1
        ? ends.last.split('.').map(int.parse).toList()
        : [start[1], start[2]];
    return TopicPassage(start[0], start[1], start[2], end[0], end[1]);
  }

  final int book;
  final int chapter;
  final int verse;
  final int endChapter;
  final int endVerse;

  /// Where reading starts: the verse, or the chapter when it is whole.
  Passage get target =>
      verse == 0 ? Passage(book, chapter) : Passage(book, chapter, verse);

  /// "Genesis 6:14-22", written the way people say it.
  String label(String bookName) {
    if (verse == 0) {
      return endChapter == chapter
          ? '$bookName $chapter'
          : '$bookName $chapter-$endChapter';
    }
    if (endChapter != chapter) {
      return endVerse == 0
          ? '$bookName $chapter:$verse-$endChapter'
          : '$bookName $chapter:$verse-$endChapter:$endVerse';
    }
    return endVerse == verse || endVerse == 0
        ? '$bookName $chapter:$verse'
        : '$bookName $chapter:$verse-$endVerse';
  }
}

/// Follow a theme: every passage of a topic once, in the order of [order]
/// (book ids as the books are listed), then by chapter and verse. Verses next
/// to each other are read as one passage. The website does the same
/// (web/src/lib/theme.ts).
List<TopicPassage> themeSteps(List<TopicPart> parts, List<int> order) {
  final rank = {for (final (i, id) in order.indexed) id: i};
  int at(int id) => rank[id] ?? order.length + id;
  final seen = <String>{};
  final steps = <TopicPassage>[];
  for (final part in parts) {
    for (final p in part.passages) {
      final key =
          '${p.book}.${p.chapter}.${p.verse}-${p.endChapter}.${p.endVerse}';
      if (seen.add(key)) steps.add(p);
    }
  }
  steps.sort(
    (a, b) => at(a.book) != at(b.book)
        ? at(a.book) - at(b.book)
        : a.chapter != b.chapter
        ? a.chapter - b.chapter
        : a.verse != b.verse
        ? a.verse - b.verse
        : a.endChapter != b.endChapter
        ? a.endChapter - b.endChapter
        : a.endVerse - b.endVerse,
  );
  bool single(TopicPassage p) =>
      p.verse > 0 && p.endChapter == p.chapter && p.endVerse > 0;
  final joined = <TopicPassage>[];
  for (final s in steps) {
    final last = joined.isEmpty ? null : joined.last;
    if (last != null &&
        single(last) &&
        single(s) &&
        last.book == s.book &&
        last.chapter == s.chapter &&
        s.verse <= last.endVerse + 1) {
      joined.last = TopicPassage(
        last.book,
        last.chapter,
        last.verse,
        last.endChapter,
        s.endVerse > last.endVerse ? s.endVerse : last.endVerse,
      );
    } else {
      joined.add(s);
    }
  }
  return joined;
}

/// The verse numbers of a step to show inside its first chapter of [last]
/// verses: a whole chapter, or one running on, shows its first [most].
List<int> stepVerses(TopicPassage s, int last, {int most = 8}) {
  final from = s.verse == 0 ? 1 : s.verse;
  final to = s.verse == 0 || s.endChapter != s.chapter
      ? last
      : (s.endVerse > from ? s.endVerse : from);
  return [for (var v = from; v <= to && v <= last && v < from + most; v++) v];
}

/// One line of a topic: a heading or a note, with the passages that go with it.
class TopicPart {
  const TopicPart({
    required this.depth,
    required this.text,
    required this.see,
    required this.passages,
  });

  /// 0 for a main line and 1 for one under it.
  final int depth;
  final String text;

  /// Other topics to look at, by name.
  final List<String> see;
  final List<TopicPassage> passages;
}

/// Looks up topics. Without the database everything comes back empty.
class TopicRepository {
  TopicRepository(this._db);

  final Database? _db;

  bool get available => _db != null;

  List<Topic>? _all;

  /// Every topic, in alphabetical order.
  List<Topic> get all => _all ??= [
    for (final row
        in _db?.select(
              'SELECT id, term FROM topic ORDER BY term COLLATE NOCASE',
            ) ??
            const <Row>[])
      Topic(row['id'] as int, row['term'] as String),
  ];

  /// Topics matching what was typed: those that begin with it, then those with
  /// a word that does, then those that hold it anywhere.
  List<Topic> search(String typed) {
    final wanted = typed.trim().toLowerCase();
    if (wanted.isEmpty) return all;
    final first = <Topic>[], word = <Topic>[], inside = <Topic>[];
    for (final topic in all) {
      final term = topic.term.toLowerCase();
      if (term.startsWith(wanted)) {
        first.add(topic);
      } else if (term.contains(' $wanted') || term.contains('-$wanted')) {
        word.add(topic);
      } else if (term.contains(wanted)) {
        inside.add(topic);
      }
    }
    return [...first, ...word, ...inside];
  }

  /// The topic called [term], or null where there is none.
  Topic? named(String term) {
    final wanted = term.trim().toLowerCase();
    for (final topic in all) {
      if (topic.term.toLowerCase() == wanted) return topic;
    }
    return null;
  }

  /// The lines of a topic, in order.
  List<TopicPart> parts(Topic topic) => [
    for (final row
        in _db?.select(
              'SELECT depth, text, see, refs FROM part WHERE topic = ? '
              'ORDER BY ord',
              [topic.id],
            ) ??
            const <Row>[])
      TopicPart(
        depth: row['depth'] as int,
        text: row['text'] as String,
        see: [if (row['see'] case final String see) ...see.split('; ')],
        passages: [
          if (row['refs'] case final String refs)
            for (final each in refs.split(' ')) TopicPassage.parse(each),
        ],
      ),
  ];

  /// The topics that speak of this verse, or of its chapter as a whole.
  List<Topic> about(Passage passage) {
    final db = _db;
    if (db == null) return const [];
    final verse = passage.verse ?? 0;
    final chapter = passage.chapter;
    final rows = db.select(
      'SELECT DISTINCT topic FROM ref WHERE book = ? AND c1 <= ? AND c2 >= ? '
      'AND (c1 < ? OR v1 <= ? OR v1 = 0 OR ? = 0) '
      'AND (c2 > ? OR v2 >= ? OR v2 = 0 OR ? = 0)',
      [
        passage.book,
        chapter,
        chapter,
        chapter,
        verse,
        verse,
        chapter,
        verse,
        verse,
      ],
    );
    final found = {for (final row in rows) row['topic'] as int};
    return [
      for (final topic in all)
        if (found.contains(topic.id)) topic,
    ];
  }
}
