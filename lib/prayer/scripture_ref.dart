/// Readings of the Daily Office, as the lectionary writes them ("Isa 59:15b–21",
/// "Gal 3:23–29; 4:4–7", "Wis 1:16–2:1, 12–22"), found in the Bible.
library;

import '../data/bible_repository.dart';

/// A run of verses in one chapter. [last] is large for "to the end".
class VerseRange {
  const VerseRange(this.book, this.chapter, this.first, this.last);

  final int book;
  final int chapter;
  final int first;
  final int last;

  static const end = 9999;

  @override
  String toString() => '$book:$chapter:$first-$last';
}

/// How the lectionary writes the books, by the codes the app keeps.
const _codes = {
  'Gen': 'GEN',
  'Exod': 'EXO',
  'Lev': 'LEV',
  'Num': 'NUM',
  'Deut': 'DEU',
  'Josh': 'JOS',
  'Judg': 'JDG',
  'Ruth': 'RUT',
  '1 Sam': '1SA',
  '2 Sam': '2SA',
  '1 Kgs': '1KI',
  '1 Kings': '1KI',
  '2 Kgs': '2KI',
  '1 Chr': '1CH',
  '2 Chr': '2CH',
  'Ezra': 'EZR',
  'Neh': 'NEH',
  'Esth': 'EST',
  'Job': 'JOB',
  'Ps': 'PSA',
  'Prov': 'PRO',
  'Eccles': 'ECC',
  'Song': 'SNG',
  'Isa': 'ISA',
  'Jer': 'JER',
  'Lam': 'LAM',
  'Ezek': 'EZK',
  'Dan': 'DAN',
  'Hos': 'HOS',
  'Joel': 'JOL',
  'Amos': 'AMO',
  'Obad': 'OBA',
  'Jonah': 'JON',
  'Mic': 'MIC',
  'Nah': 'NAM',
  'Hab': 'HAB',
  'Zeph': 'ZEP',
  'Hag': 'HAG',
  'Zech': 'ZEC',
  'Mal': 'MAL',
  'Matt': 'MAT',
  'Mark': 'MRK',
  'Luke': 'LUK',
  'John': 'JHN',
  'Acts': 'ACT',
  'Rom': 'ROM',
  '1 Cor': '1CO',
  '2 Cor': '2CO',
  'Gal': 'GAL',
  'Eph': 'EPH',
  'Phil': 'PHP',
  'Col': 'COL',
  '1 Thess': '1TH',
  '2 Thess': '2TH',
  '1 Tim': '1TI',
  '2 Tim': '2TI',
  'Titus': 'TIT',
  'Phlm': 'PHM',
  'Heb': 'HEB',
  'Jas': 'JAS',
  'James': 'JAS',
  '1 Pet': '1PE',
  '2 Pet': '2PE',
  '1 John': '1JN',
  '2 John': '2JN',
  '3 John': '3JN',
  'Jude': 'JUD',
  'Rev': 'REV',
  'Tob': 'TOB',
  'Jdt': 'JDT',
  'Wis': 'WIS',
  'Sir': 'SIR',
  'Bar': 'BAR',
  'Baruch': 'BAR',
  '1 Macc': '1MA',
  '2 Macc': '2MA',
  '2 Esd': '2ES',
};

/// The verses a citation names, or null where it cannot be read.
List<VerseRange>? parseCitation(String citation, List<Book> books) {
  final split = RegExp(
    r'^((?:[123] )?[A-Za-z]+)\s*(.*)$',
  ).firstMatch(citation.trim());
  if (split == null) return null;
  final code = _codes[split.group(1)!];
  if (code == null) return null;
  final book = books.where((book) => book.code == code).firstOrNull;
  if (book == null) return null;

  var rest = split
      .group(2)!
      .replaceAll(RegExp('[–—]+'), '-')
      // A part of a verse (12a, 15b) is the verse.
      .replaceAllMapped(RegExp(r'(\d)[a-z]\b'), (match) => match.group(1)!)
      // "42:(1–9)10–17": the part in brackets may be left out, and is read here.
      .replaceAll(':(', ':')
      .replaceAll(RegExp(r'[()]'), ' ')
      .trim();
  if (rest.isEmpty) return null;

  final ranges = <VerseRange>[];
  int? chapter;
  void add(int c, int first, int last) =>
      ranges.add(VerseRange(book.id, c, first, last));

  for (final piece in rest.split(RegExp(r'[,;\s]+'))) {
    if (piece.isEmpty) continue;
    final both = RegExp(r'^(\d+):(\d+)-(\d+):(\d+)$').firstMatch(piece);
    final toChapter = RegExp(r'^(\d+)-(\d+):(\d+)$').firstMatch(piece);
    final same = RegExp(r'^(\d+):(\d+)(?:-(\d+))?$').firstMatch(piece);
    final bare = RegExp(r'^(\d+)(?:-(\d+))?$').firstMatch(piece);
    if (both != null) {
      final c1 = int.parse(both.group(1)!);
      final v1 = int.parse(both.group(2)!);
      final c2 = int.parse(both.group(3)!);
      final v2 = int.parse(both.group(4)!);
      if (c2 < c1) return null;
      add(c1, v1, VerseRange.end);
      for (var middle = c1 + 1; middle < c2; middle++) {
        add(middle, 1, VerseRange.end);
      }
      add(c2, 1, v2);
      chapter = c2;
    } else if (toChapter != null && chapter != null) {
      // "12–2:1" after a verse in chapter 1: on into the next chapter.
      final first = int.parse(toChapter.group(1)!);
      final c2 = int.parse(toChapter.group(2)!);
      final v2 = int.parse(toChapter.group(3)!);
      if (c2 < chapter) return null;
      add(chapter, first, VerseRange.end);
      for (var middle = chapter + 1; middle < c2; middle++) {
        add(middle, 1, VerseRange.end);
      }
      add(c2, 1, v2);
      chapter = c2;
    } else if (same != null) {
      final c = int.parse(same.group(1)!);
      final first = int.parse(same.group(2)!);
      final last = int.tryParse(same.group(3) ?? '') ?? first;
      add(c, first, last);
      chapter = c;
    } else if (bare != null) {
      final first = int.parse(bare.group(1)!);
      final last = int.tryParse(bare.group(2) ?? '') ?? first;
      if (chapter != null) {
        add(chapter, first, last);
      } else if (book.chapters == 1) {
        add(1, first, last);
        chapter = 1;
      } else {
        // Whole chapters.
        for (var c = first; c <= last; c++) {
          add(c, 1, VerseRange.end);
        }
      }
    } else {
      return null;
    }
  }
  if (ranges.isEmpty) return null;
  for (final range in ranges) {
    if (range.chapter < 1 || range.chapter > book.chapters) return null;
  }
  return ranges;
}

/// A verse found for a reading.
class FoundVerse {
  const FoundVerse(this.passage, this.number, this.text);

  final Passage passage;
  final int number;
  final String text;
}

/// The verses of [ranges], in order, from the Bible's text.
List<FoundVerse> versesOf(BibleRepository repository, List<VerseRange> ranges) {
  final found = <FoundVerse>[];
  for (final range in ranges) {
    for (final verse in repository.chapter(
      Passage(range.book, range.chapter),
    )) {
      // A label such as "15-16" is two verses printed as one; verse 0 is a
      // psalm title.
      final number = verse.number;
      final through = int.tryParse(
        RegExp(r'-(\d+)$').firstMatch(verse.label)?.group(1) ?? '',
      );
      if (number <= range.last &&
          (through ?? number) >= range.first &&
          verse.english.trim().isNotEmpty) {
        found.add(
          FoundVerse(
            Passage(range.book, range.chapter, number),
            number,
            verse.english.trim(),
          ),
        );
      }
    }
  }
  return found;
}
