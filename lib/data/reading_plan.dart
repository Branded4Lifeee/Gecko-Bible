import 'bible_repository.dart';

/// Whole chapters of a run of books, divided evenly into days.
class ReadingPlan {
  const ReadingPlan(this.key, this.title, this.books, this.days);

  /// Used to save progress; never change it.
  final String key;
  final String title;

  /// First and last book id of each run to read.
  final List<(int, int)> books;
  final int days;

  // Ids 40-54 are the Apocrypha, so the New Testament is 55-81.
  static const all = [
    ReadingPlan('bible', 'Old and New Testament in a year', [
      (1, 39),
      (55, 81),
    ], 365),
    ReadingPlan('nt', 'New Testament in 90 days', [(55, 81)], 90),
    ReadingPlan('gospels', 'The four Gospels in 30 days', [(55, 58)], 30),
    ReadingPlan('psalms', 'Psalms and Proverbs in 60 days', [(19, 20)], 60),
  ];

  /// The chapters to read on each day.
  List<List<Passage>> schedule(List<Book> library) {
    final chapters = [
      for (final book in library)
        if (books.any((run) => book.id >= run.$1 && book.id <= run.$2))
          for (var chapter = 1; chapter <= book.chapters; chapter++)
            Passage(book.id, chapter),
    ];
    return [
      for (var day = 0; day < days; day++)
        chapters.sublist(
          day * chapters.length ~/ days,
          (day + 1) * chapters.length ~/ days,
        ),
    ];
  }
}
