/// How a verse is set on the page, kept apart from its words so that search,
/// voice timings and everything else that reads the text stay exactly as they
/// were. tool/build_layout.py writes assets/layout.db.gz.
library;

/// One line of a verse set in lines.
class VerseLine {
  const VerseLine(this.level, this.from, this.to);

  /// How far in it is, 1 to 4. 0 is a line that runs from the margin, 7 is set
  /// at the right ("Selah") and 8 is centered.
  final int level;

  /// The line is `english.substring(from, to)`, without the space at its end.
  final int from;
  final int to;

  bool get atRight => level == 7;
  bool get centered => level == 8;

  /// How many steps in, for the lines that are indented.
  int get indent => level >= 1 && level <= 4 ? level - 1 : 0;
}

/// A note that stands after the character before [at].
class Footnote {
  const Footnote(this.at, this.text);

  final int at;
  final String text;
}

/// What is special about one verse.
class VerseSetting {
  const VerseSetting({
    this.gap = false,
    this.starts = const [],
    this.notes = const [],
  });

  static const plain = VerseSetting();

  /// A paragraph or stanza begins here, so there is room above.
  final bool gap;

  /// Where each line starts and its level, as `(start, level)`. Empty for
  /// running text.
  final List<(int, int)> starts;
  final List<Footnote> notes;

  /// The lines of [text], or none where it runs on.
  List<VerseLine> lines(String text) {
    if (starts.isEmpty) return const [];
    return [
      for (var i = 0; i < starts.length; i++)
        () {
          final from = starts[i].$1.clamp(0, text.length);
          final next = i + 1 < starts.length
              ? starts[i + 1].$1.clamp(0, text.length)
              : text.length;
          var to = next;
          while (to > from && text[to - 1] == ' ') {
            to--;
          }
          return VerseLine(starts[i].$2, from, to);
        }(),
    ];
  }

  /// The letter that marks note [index]: a to z, then aa, ab and so on.
  static String letter(int index) => index < 26
      ? String.fromCharCode(97 + index)
      : '${String.fromCharCode(97 + index ~/ 26 - 1)}'
            '${String.fromCharCode(97 + index % 26)}';
}

/// The setting of every verse in a chapter that has one, by the verse's place
/// in the chapter (`Verse.ord`).
class ChapterSetting {
  ChapterSetting(this._verses);

  static final none = ChapterSetting(const {});

  final Map<int, VerseSetting> _verses;

  VerseSetting of(int ord) => _verses[ord] ?? VerseSetting.plain;

  /// Whether the chapter is poetry or a list, so that its verses are set in
  /// lines. A chapter of prose with a single indented line here and there is
  /// not.
  late final bool inLines = _verses.values.any(
    (verse) =>
        verse.starts.length > 1 ||
        verse.starts.any((start) => start.$2 >= 2 && start.$2 <= 4),
  );
}
