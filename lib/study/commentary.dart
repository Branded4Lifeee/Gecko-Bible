/// Breaks the commentary, which is stored as one run of text, into parts that
/// can be read: introduction, chapter outline, verse heading and paragraphs.
/// No wording is changed.
class Commentary {
  const Commentary({
    this.introduction = '',
    this.outline = const [],
    this.verses,
    this.paragraphs = const [],
  });

  final String introduction;

  /// What each part of the chapter is about, with its verse numbers.
  final List<(String, String)> outline;

  /// The verses the paragraphs discuss, such as "3-5".
  final String? verses;
  final List<String> paragraphs;

  static final _outlineStart = RegExp(r'(Chapter \d+ )?Chapter Outline ');
  static final _heading = RegExp(
    r'''\bVerses? (\d+(?:\s?[-,]\s?\d+)*) (?=["'(\[]?[A-Z0-9])''',
  );
  static final _outlineItem = RegExp(r'(.*?)\((\d+(?:\s?[-,]\s?\d+)*)\)\s*');

  factory Commentary.parse(String body) {
    var rest = body.trim();
    var introduction = '';
    final outline = <(String, String)>[];
    final start = _outlineStart.firstMatch(rest);
    if (start != null) {
      introduction = rest.substring(0, start.start).trim();
      rest = rest.substring(start.end);
      final heading = _heading.firstMatch(rest);
      var list = heading == null ? rest : rest.substring(0, heading.start);
      var used = 0;
      for (final item in _outlineItem.allMatches(list)) {
        if (item.start != used) break;
        outline.add((item[1]!.trim(), item[2]!));
        used = item.end;
      }
      rest = rest.substring(used);
    }
    String? verses;
    final heading = _heading.firstMatch(rest);
    if (heading != null && rest.substring(0, heading.start).trim().isEmpty) {
      verses = heading[1];
      rest = rest.substring(heading.end);
    }
    return Commentary(
      introduction: introduction,
      outline: outline,
      verses: verses,
      paragraphs: paragraphsOf(rest),
    );
  }

  /// Groups sentences into paragraphs of a comfortable length.
  static List<String> paragraphsOf(String text, {int target = 320}) {
    final result = <String>[];
    var current = '';
    for (final sentence in text.trim().split(
      RegExp(r'''(?<=[.!?]["']?)\s+(?=["']?[A-Z])'''),
    )) {
      current = current.isEmpty ? sentence : '$current $sentence';
      if (current.length >= target) {
        result.add(current);
        current = '';
      }
    }
    if (current.isNotEmpty) result.add(current);
    return result;
  }
}

/// The short book names used inside the commentary.
const _books = {
  'Ge': 'Genesis',
  'Ex': 'Exodus',
  'Le': 'Leviticus',
  'Nu': 'Numbers',
  'De': 'Deuteronomy',
  'Deut': 'Deuteronomy',
  'Jos': 'Joshua',
  'Jdg': 'Judges',
  '1Sa': '1 Samuel',
  '2Sa': '2 Samuel',
  '1Ki': '1 Kings',
  '2Ki': '2 Kings',
  '1Ch': '1 Chronicles',
  '2Ch': '2 Chronicles',
  'Ezr': 'Ezra',
  'Job': 'Job',
  'Ps': 'Psalms',
  'Psa': 'Psalms',
  'Pr': 'Proverbs',
  'Ec': 'Ecclesiastes',
  'Eccl': 'Ecclesiastes',
  'So': 'Song',
  'Song': 'Song',
  'Is': 'Isaiah',
  'Jr': 'Jeremiah',
  'Jer': 'Jeremiah',
  'La': 'Lamentations',
  'Eze': 'Ezekiel',
  'Ezek': 'Ezekiel',
  'Da': 'Daniel',
  'Dn': 'Daniel',
  'Ho': 'Hosea',
  'Hos': 'Hosea',
  'Joel': 'Joel',
  'Am': 'Amos',
  'Mi': 'Micah',
  'Ha': 'Habakkuk',
  'Zep': 'Zephaniah',
  'Zec': 'Zechariah',
  'Mal': 'Malachi',
  'Mt': 'Matthew',
  'Matt': 'Matthew',
  'Mr': 'Mark',
  'Lu': 'Luke',
  'Luke': 'Luke',
  'Joh': 'John',
  'John': 'John',
  'Ac': 'Acts',
  'Ro': 'Romans',
  'Rom': 'Romans',
  '1Co': '1 Corinthians',
  '2Co': '2 Corinthians',
  'Ga': 'Galatians',
  'Gal': 'Galatians',
  'Ep': 'Ephesians',
  'Eph': 'Ephesians',
  'Php': 'Philippians',
  'Col': 'Colossians',
  '1Th': '1 Thessalonians',
  '2Th': '2 Thessalonians',
  '1Ti': '1 Timothy',
  '2Ti': '2 Timothy',
  'Tit': 'Titus',
  'Heb': 'Hebrews',
  'He': 'Hebrews',
  'Jas': 'James',
  'James': 'James',
  '1Pe': '1 Peter',
  '2Pe': '2 Peter',
  '1Jo': '1 John',
  '2Jo': '2 John',
  'Jude': 'Jude',
  'Re': 'Revelation',
  'Rev': 'Revelation',
};

/// The Bible references mentioned in [text], written out in full.
List<String> referencesIn(String text) => {
  for (final match in RegExp(
    r'\b((?:[1-3] ?)?[A-Z][a-z]{1,4})\.? (\d+):(\d+)',
  ).allMatches(text))
    if (_books[match[1]!.replaceAll(' ', '')] case final book?)
      '$book ${match[2]}:${match[3]}',
}.toList();
