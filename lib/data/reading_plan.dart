import 'bible_repository.dart';
import 'mccheyne_days.dart';

/// Whole chapters spread over a number of days so that each day is about the
/// same amount of reading, not just the same number of chapters.
class ReadingPlan {
  const ReadingPlan(
    this.key,
    this.title,
    this.tracks,
    this.days, {
    this.chapters,
  }) : listing = null;

  /// A plan the reader made, reading [chapters] in order.
  const ReadingPlan.own(this.key, this.title, this.chapters, this.days)
    : tracks = const [],
      listing = null;

  /// A plan with its readings set out day by day, one line a day such as
  /// "1.9,10 55.3": the book, then the chapters, for each reading.
  const ReadingPlan.listed(this.key, this.title, this.listing, this.days)
    : tracks = const [],
      chapters = null;

  /// Used to save progress; never change it.
  final String key;
  final String title;

  /// Each track is read alongside the others. A track is a list of runs of
  /// books, given as first and last book id.
  final List<List<(int, int)>> tracks;
  final int days;

  /// For a plan the reader made, what to read, in order; otherwise null.
  final List<Passage>? chapters;

  /// For a plan set out day by day, what to read each day; otherwise null.
  final List<String>? listing;

  bool get isOwn => chapters != null;

  // Ids 40-54 are the Apocrypha, so the New Testament is 55-81.
  static const all = [
    ReadingPlan('john', 'Start here: John in 21 days', [
      [(58, 58)],
    ], 21),
    ReadingPlan('gospels', 'The four Gospels in 30 days', [
      [(55, 58)],
    ], 30),
    ReadingPlan('nt', 'New Testament in 90 days', [
      [(55, 81)],
    ], 90),
    ReadingPlan('bible', 'Old and New Testament in a year', [
      [(1, 39), (55, 81)],
    ], 365),
    ReadingPlan('mix', 'Old and New side by side, one year', [
      [(1, 39)],
      [(55, 81)],
    ], 365),
    ReadingPlan.listed(
      'mccheyne',
      'M’Cheyne: the Bible in a year, four chapters a day',
      mcCheyneDays,
      365,
    ),
    ReadingPlan('torah', 'The five books of Moses in 60 days', [
      [(1, 5)],
    ], 60),
    ReadingPlan('wisdom', 'Job to Song of Songs in 60 days', [
      [(18, 22)],
    ], 60),
    ReadingPlan('psalms', 'Psalms and Proverbs in 60 days', [
      [(19, 20)],
    ], 60),
    ReadingPlan('apocrypha', 'The Apocrypha in 90 days', [
      [(40, 54)],
    ], 90),
  ];

  /// The chapters to read on each day. [lengths] gives the size of each
  /// chapter; without it every chapter counts the same.
  List<List<Passage>> schedule(
    List<Book> library, [
    Map<(int, int), int> lengths = const {},
  ]) {
    final set = listing;
    if (set != null) {
      return [
        for (final day in set)
          [
            for (final reading in day.split(' '))
              for (final chapter in reading.split('.').last.split(','))
                Passage(
                  int.parse(reading.split('.').first),
                  int.parse(chapter),
                ),
          ],
      ];
    }
    final result = List.generate(days, (_) => <Passage>[]);
    final lists = [
      ?this.chapters,
      for (final runs in tracks)
        [
          for (final book in library)
            if (runs.any((run) => book.id >= run.$1 && book.id <= run.$2))
              for (var chapter = 1; chapter <= book.chapters; chapter++)
                Passage(book.id, chapter),
        ],
    ];
    for (final chapters in lists) {
      int size(Passage p) => lengths[(p.book, p.chapter)] ?? 1;
      final total = chapters.fold(0, (sum, p) => sum + size(p));
      var done = 0;
      var next = 0;
      for (var day = 0; day < days; day++) {
        final target = total * (day + 1) / days;
        // A track shorter than the plan cannot fill every day.
        final daysAfter = days - day - 1;
        final fills = chapters.length >= days;
        var taken = 0;
        while (next < chapters.length) {
          if (fills && taken > 0 && chapters.length - next <= daysAfter) break;
          final length = size(chapters[next]);
          // Stop when adding this chapter would overshoot more than it helps.
          final wanted = done + length / 2 <= target;
          if (!wanted && !(fills && taken == 0) && daysAfter > 0) break;
          result[day].add(chapters[next++]);
          done += length;
          taken++;
        }
      }
    }
    return result;
  }
}
