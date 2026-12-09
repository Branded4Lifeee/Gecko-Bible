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
    this.group = '',
  }) : listing = null;

  /// A plan the reader made, reading [chapters] in order.
  const ReadingPlan.own(this.key, this.title, this.chapters, this.days)
    : tracks = const [],
      listing = null,
      group = '';

  /// A plan with its readings set out day by day, one line a day such as
  /// "1.9,10 55.3": the book, then the chapters, for each reading.
  const ReadingPlan.listed(
    this.key,
    this.title,
    this.listing,
    this.days, {
    this.group = '',
  }) : tracks = const [],
       chapters = null;

  /// Used to save progress; never change it.
  final String key;
  final String title;

  /// The heading the plan is listed under; empty for a reader's own plan.
  final String group;

  /// Each track is read alongside the others. A track is a list of runs of
  /// books, given as first and last book id.
  final List<List<(int, int)>> tracks;
  final int days;

  /// For a plan the reader made, what to read, in order; otherwise null.
  final List<Passage>? chapters;

  /// For a plan set out day by day, what to read each day; otherwise null.
  final List<String>? listing;

  bool get isOwn => chapters != null;

  // Ids 1-39 are the Old Testament, 40-54 the Apocrypha, 55-81 the New
  // Testament, and 82 and 83 1 Enoch and Jubilees.
  static final all = [
    for (final (group, plans) in _catalogue)
      for (final (key, title, runs, days) in plans)
        ReadingPlan(key, title, [runs], days, group: group),
    const ReadingPlan(
      'mix',
      'Old and New side by side, one year',
      [
        [(1, 39)],
        [(55, 81)],
      ],
      365,
      group: 'The whole Bible',
    ),
    ReadingPlan.listed(
      'mccheyne',
      'M’Cheyne: the Bible in a year, four chapters a day',
      mcCheyneDays,
      365,
      group: 'The whole Bible',
    ),
    for (final (group, plans) in _listed)
      for (final (key, title, text) in plans)
        ReadingPlan.listed(
          key,
          title,
          text.split(' / '),
          text.split(' / ').length,
          group: group,
        ),
  ];

  static const _catalogue =
      <(String, List<(String, String, List<(int, int)>, int)>)>[
        (
          'Start here',
          [
            ('john', 'Start here: John in 21 days', [(58, 58)], 21),
            (
              'luke',
              'The Birth, Death and Resurrection of Jesus',
              [(57, 57)],
              24,
            ),
            ('mark', 'Mark in 16 days', [(56, 56)], 16),
          ],
        ),
        (
          'The life of Jesus',
          [
            ('gospels', 'The four Gospels in 30 days', [(55, 58)], 30),
            ('matthew', 'Matthew in 28 days', [(55, 55)], 28),
            ('acts', 'Acts in 28 days', [(59, 59)], 28),
            ('luke-acts', 'Luke and Acts in 52 days', [(57, 57), (59, 59)], 52),
          ],
        ),
        (
          'Letters and Revelation',
          [
            ('romans', 'Romans in 16 days', [(60, 60)], 16),
            ('corinthians', '1 and 2 Corinthians in 29 days', [(61, 62)], 29),
            ('gal-col', 'Galatians to Colossians in 20 days', [(63, 66)], 20),
            (
              'thess-phm',
              '1 Thessalonians to Philemon in 22 days',
              [(67, 72)],
              22,
            ),
            ('heb-jude', 'Hebrews to Jude in 34 days', [(73, 80)], 34),
            ('john-letters', 'The letters of John in 7 days', [(77, 79)], 7),
            ('letters', 'All the letters in 60 days', [(60, 80)], 60),
            ('revelation', 'Revelation in 22 days', [(81, 81)], 22),
          ],
        ),
        (
          'Law and history',
          [
            ('torah', 'The five books of Moses in 60 days', [(1, 5)], 60),
            ('genesis', 'Genesis in 50 days', [(1, 1)], 50),
            ('exodus', 'Exodus in 40 days', [(2, 2)], 40),
            ('lev-num', 'Leviticus and Numbers in 63 days', [(3, 4)], 63),
            ('deuteronomy', 'Deuteronomy in 34 days', [(5, 5)], 34),
            ('josh-ruth', 'Joshua, Judges and Ruth in 49 days', [(6, 8)], 49),
            ('samuel', '1 and 2 Samuel in 55 days', [(9, 10)], 55),
            ('kings', '1 and 2 Kings in 47 days', [(11, 12)], 47),
            ('chronicles', '1 and 2 Chronicles in 65 days', [(13, 14)], 65),
            (
              'ezra-esther',
              'Ezra, Nehemiah and Esther in 33 days',
              [(15, 17)],
              33,
            ),
          ],
        ),
        (
          'Wisdom and poetry',
          [
            ('wisdom', 'Job to Song of Songs in 60 days', [(18, 22)], 60),
            ('psalms', 'Psalms and Proverbs in 60 days', [(19, 20)], 60),
            ('psalms30', 'The Psalms in 30 days', [(19, 19)], 30),
            ('proverbs', 'Proverbs in 31 days', [(20, 20)], 31),
            ('job', 'Job in 42 days', [(18, 18)], 42),
            (
              'eccl-song',
              'Ecclesiastes and Song of Songs in 20 days',
              [(21, 22)],
              20,
            ),
          ],
        ),
        (
          'The prophets',
          [
            ('isaiah', 'Isaiah in 66 days', [(23, 23)], 66),
            ('jer-lam', 'Jeremiah and Lamentations in 57 days', [(24, 25)], 57),
            ('ezekiel', 'Ezekiel in 48 days', [(26, 26)], 48),
            ('daniel', 'Daniel in 12 days', [(27, 27)], 12),
            ('twelve', 'The twelve prophets in 33 days', [(28, 39)], 33),
          ],
        ),
        (
          'Books most Bibles leave out',
          [
            ('apocrypha', 'The Apocrypha in 90 days', [(40, 54)], 90),
            ('wisdom-solomon', 'Wisdom of Solomon in 19 days', [(43, 43)], 19),
            ('sirach', 'Sirach in 51 days', [(44, 44)], 51),
            ('tobit-judith', 'Tobit and Judith in 30 days', [(40, 41)], 30),
            ('1maccabees', '1 Maccabees in 16 days', [(47, 47)], 16),
            ('2maccabees', '2 Maccabees in 15 days', [(48, 48)], 15),
            ('2esdras', '2 Esdras in 16 days', [(53, 53)], 16),
            (
              'baruch-daniel',
              'Baruch and the Greek Daniel in 20 days',
              [(45, 46)],
              20,
            ),
            ('enoch', '1 Enoch in 36 days', [(82, 82)], 36),
            ('jubilees', 'Jubilees in 50 days', [(83, 83)], 50),
          ],
        ),
        (
          'The whole Bible',
          [
            ('nt', 'New Testament in 90 days', [(55, 81)], 90),
            ('nt60', 'New Testament in 60 days', [(55, 81)], 60),
            ('nt180', 'New Testament in 6 months', [(55, 81)], 180),
            ('ot', 'Old Testament in a year', [(1, 39)], 365),
            (
              'bible',
              'Old and New Testament in a year',
              [(1, 39), (55, 81)],
              365,
            ),
          ],
        ),
      ];

  /// Plans set out by hand, a day to each part, with "/" between days. A day
  /// is "book.chapter,chapter" for each reading, such as "58.13,14 56.14".
  static const _listed = <(String, List<(String, String, String)>)>[
    (
      'The life of Jesus',
      [
        (
          'christmas',
          'The birth of Jesus in 4 days',
          '57.1 / 57.2 / 55.1 / 55.2',
        ),
        ('sermon', 'The Sermon on the Mount in 3 days', '55.5 / 55.6 / 55.7'),
        (
          'holyweek',
          'The last week of Jesus in 9 days',
          '56.11 / 56.12 / 56.13 / 58.13,14 / 58.15,16,17 / 56.14 / 56.15 / 56.16 / 58.20,21',
        ),
        (
          'fourcross',
          'The cross and the empty tomb in all four Gospels, 13 days',
          '55.26 / 55.27 / 55.28 / 56.14 / 56.15 / 56.16 / 57.22 / 57.23 / 57.24 / 58.18 / 58.19 / 58.20 / 58.21',
        ),
      ],
    ),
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
