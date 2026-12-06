import '../data/bible_repository.dart';
import '../study/paths_content.dart';
import 'art_content.dart';

/// An engraving and the verses it stands beside.
class PlacedArt {
  const PlacedArt(this.art, this.book, this.chapter, this.from, this.to);

  final Engraving art;
  final int book;
  final int chapter;
  final int from;
  final int to;

  bool holds(int verse) => verse >= from && verse <= to;
}

final _places = Expando<Map<(int, int), List<PlacedArt>>>();

Map<(int, int), List<PlacedArt>> _all(BibleRepository repository) =>
    _places[repository] ??= () {
      final found = <(int, int), List<PlacedArt>>{};
      for (final each in engravings) {
        final range = readingRange(repository, each.passage);
        if (range == null) continue;
        final at = range.passage;
        found
            .putIfAbsent((at.book, at.chapter), () => [])
            .add(PlacedArt(each, at.book, at.chapter, range.from, range.to));
      }
      for (final list in found.values) {
        list.sort((a, b) => a.from.compareTo(b.from));
      }
      return found;
    }();

/// The art of a chapter, in the order of its verses.
List<PlacedArt> artIn(BibleRepository repository, int book, int chapter) =>
    _all(repository)[(book, chapter)] ?? const [];

/// The art that pictures [verse], if there is any.
List<PlacedArt> artAt(BibleRepository repository, Passage verse) => [
  for (final each in artIn(repository, verse.book, verse.chapter))
    if (verse.verse == null || each.holds(verse.verse!)) each,
];

/// Where an engraving belongs.
PlacedArt? placeOf(BibleRepository repository, Engraving art) {
  final range = readingRange(repository, art.passage);
  if (range == null) return null;
  final at = range.passage;
  return PlacedArt(art, at.book, at.chapter, range.from, range.to);
}
