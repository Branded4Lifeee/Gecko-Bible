import 'bible_repository.dart';

/// Finds a place in the books from a short reference.
///
/// A name and a chapter, with or without a verse ("Psalms 23", "John 14:6"); a
/// range, of which the start is used ("Luke 2:1-20"); or the code of a book
/// and a chapter, for books whose names are long ("AJ12 7" for Josephus,
/// Antiquities, Book 12, chapter 7).
Passage? resolveRef(BibleRepository repository, String text) {
  final plain = text.trim().replaceFirst(
    RegExp(r'\s*[–—-]\s*\d+(?::\d+)?$'),
    '',
  );
  final coded = RegExp(
    r'^([A-Z0-9]{2,6})\s+(\d+)(?::(\d+))?$',
  ).firstMatch(plain);
  if (coded != null) {
    final book = repository.books
        .where((book) => book.code == coded[1])
        .firstOrNull;
    final chapter = int.parse(coded[2]!);
    if (book != null && chapter >= 1 && chapter <= book.chapters) {
      return Passage(book.id, chapter, int.tryParse(coded[3] ?? ''));
    }
  }
  return repository.reference(plain);
}

/// A reference written the way people say it, for showing: "AJ12 7" becomes
/// "Antiquities 12:7", and ranges keep their dash.
String spoken(BibleRepository repository, String text) {
  final passage = resolveRef(repository, text);
  if (passage == null) return text;
  final book = repository.book(passage.book).name;
  final josephus = RegExp(
    r'^(Antiquities|Jewish War), Book (\d+)$',
  ).firstMatch(book);
  final verse = passage.verse == null ? '' : ':${passage.verse}';
  final name = josephus == null
      ? '$book ${passage.chapter}$verse'
      : '${josephus[1]} ${josephus[2]}:${passage.chapter}$verse';
  final range = RegExp(r'[–—-]\s*\d+(?::\d+)?$').firstMatch(text.trim());
  return '$name${range?.group(0) ?? ''}';
}
