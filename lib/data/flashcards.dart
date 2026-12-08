import 'dart:math' as math;

/// Where one word stands: which box it is in, and the day it is next due.
class CardState {
  const CardState(this.box, this.due);

  /// 1 for a word just met or missed, up to [Flashcards.top].
  final int box;

  /// The day number it is next due; see [Flashcards.dayOf].
  final int due;
}

/// A simple spaced-practice schedule, as with paper cards in boxes. A word
/// you know moves up a box and comes back after a longer wait; a word you
/// miss goes back to the first box and comes back tomorrow.
class Flashcards {
  Flashcards([Map<String, CardState>? states]) : _states = {...?states};

  /// The days to wait after a right answer, by box. Box 0 is not used.
  static const gaps = [0, 1, 3, 7, 16, 35];

  /// The highest box.
  static const top = 5;

  /// From this box up a word counts as learned.
  static const learnedFrom = 4;

  final Map<String, CardState> _states;

  /// Whole days since the start of 2000 for a date, by the calendar where the
  /// reader is, so that "tomorrow" begins at midnight.
  static int dayOf(DateTime when) => DateTime.utc(
    when.year,
    when.month,
    when.day,
  ).difference(DateTime.utc(2000)).inDays;

  CardState? of(String strong) => _states[strong];

  bool isNew(String strong) => !_states.containsKey(strong);

  /// How many of [words] have been met.
  int met(Iterable<String> words) => words.where(_states.containsKey).length;

  /// How many of [words] are known well enough to count as learned.
  int learned(Iterable<String> words) =>
      words.where((w) => (_states[w]?.box ?? 0) >= learnedFrom).length;

  /// The words already met that are due on or before [today], the longest
  /// overdue first.
  List<String> due(Iterable<String> words, int today) {
    final due = [
      for (final word in words)
        if (_states[word] case final state? when state.due <= today) word,
    ];
    due.sort((a, b) => _states[a]!.due.compareTo(_states[b]!.due));
    return due;
  }

  /// Up to [limit] words not met yet, in the order given.
  List<String> fresh(Iterable<String> words, int limit) => [
    for (final word in words)
      if (!_states.containsKey(word)) word,
  ].take(limit).toList();

  /// Notes an answer. Right moves the word up a box; wrong sends it back to
  /// the first, due tomorrow.
  void answer(String strong, {required bool knew, required int today}) {
    final box = knew ? math.min((_states[strong]?.box ?? 0) + 1, top) : 1;
    _states[strong] = CardState(box, today + gaps[box]);
  }

  /// The schedule as one line of text to keep.
  String save() => [
    for (final entry in _states.entries)
      '${entry.key},${entry.value.box},${entry.value.due}',
  ].join(';');

  /// Reads what [save] wrote. Pieces that do not make sense are skipped.
  factory Flashcards.parse(String saved) {
    final states = <String, CardState>{};
    for (final piece in saved.split(';')) {
      final parts = piece.split(',');
      if (parts.length != 3) continue;
      final box = int.tryParse(parts[1]);
      final due = int.tryParse(parts[2]);
      if (parts[0].isEmpty || box == null || due == null) continue;
      if (box < 1 || box > top) continue;
      states[parts[0]] = CardState(box, due);
    }
    return Flashcards(states);
  }

  /// This schedule joined with [other]: for a word in both, the one that has
  /// come further is kept.
  Flashcards merged(Flashcards other) {
    final states = {..._states};
    for (final entry in other._states.entries) {
      final mine = states[entry.key];
      if (mine == null || entry.value.box > mine.box) {
        states[entry.key] = entry.value;
      }
    }
    return Flashcards(states);
  }
}
