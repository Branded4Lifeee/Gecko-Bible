import 'package:flutter/material.dart';

import '../data/bible_repository.dart';
import '../data/quotes.dart';
import '../theme.dart';
import '../ui/gallery.dart';

/// The text with the words the two verses share set in bold.
List<InlineSpan> sharedWords(String text, String run, TextStyle plain) {
  final words = RegExp(
    r"[A-Za-z']+",
  ).allMatches(run).map((m) => m[0]!).toList();
  if (words.length < 2) return [TextSpan(text: text, style: plain)];
  final pattern = RegExp(
    words.map(RegExp.escape).join(r"[^A-Za-z']+"),
    caseSensitive: false,
  );
  final match = pattern.firstMatch(text.replaceAll('’', "'"));
  if (match == null) return [TextSpan(text: text, style: plain)];
  return [
    TextSpan(text: text.substring(0, match.start), style: plain),
    TextSpan(
      text: text.substring(match.start, match.end),
      style: plain.copyWith(fontWeight: FontWeight.w700, color: null),
    ),
    TextSpan(text: text.substring(match.end), style: plain),
  ];
}

enum _View { newTestament, oldTestament, outside }

/// Where the New Testament uses the words of older writings: look by the New
/// Testament book that quotes, by the Old Testament book that is quoted, or
/// at the echoes of books outside the Old Testament. Pops with a [Passage].
class QuotesScreen extends StatefulWidget {
  const QuotesScreen({super.key, required this.repository});

  final BibleRepository repository;

  @override
  State<QuotesScreen> createState() => _QuotesScreenState();
}

class _QuotesScreenState extends State<QuotesScreen> {
  late final Future<Quotes> loading = Quotes.load();
  var view = _View.newTestament;
  final openBooks = <int>{};
  final openQuotes = <Quote>{};

  BibleRepository get repository => widget.repository;

  String _name(int id) => repository.book(id).name;

  String _ref(int book, int chapter, int verse, [int? end]) {
    final one = repository.book(book).chapters == 1;
    final tail = end == null ? '' : '–$end';
    return one
        ? '${_name(book)} $verse$tail'
        : '${_name(book)} $chapter:$verse$tail';
  }

  void _read(int book, int chapter, int verse) =>
      Navigator.of(context).pop(Passage(book, chapter, verse));

  /// The quotes in the order of the books they come from, grouped.
  Map<int, List<Quote>> _grouped(Quotes quotes) {
    final byNew = view == _View.newTestament;
    final source = view == _View.outside ? quotes.outside : quotes.oldTestament;
    final groups = <int, List<Quote>>{};
    for (final quote in source) {
      (groups[byNew ? quote.book : quote.sourceBook] ??= []).add(quote);
    }
    for (final list in groups.values) {
      list.sort((a, b) {
        final x = byNew
            ? [a.chapter, a.verse, a.sourceBook]
            : [a.sourceChapter, a.sourceVerse, a.book];
        final y = byNew
            ? [b.chapter, b.verse, b.sourceBook]
            : [b.sourceChapter, b.sourceVerse, b.book];
        for (var i = 0; i < x.length; i++) {
          if (x[i] != y[i]) return x[i].compareTo(y[i]);
        }
        return 0;
      });
    }
    return Map.fromEntries(
      groups.entries.toList()..sort((a, b) => a.key.compareTo(b.key)),
    );
  }

  Widget _quote(Quote quote, ThemeData theme) {
    final open = openQuotes.contains(quote);
    final byNew = view != _View.oldTestament;
    final here = _ref(quote.book, quote.chapter, quote.verse);
    final there = _ref(
      quote.sourceBook,
      quote.sourceChapter,
      quote.sourceVerse,
      quote.sourceEnd,
    );
    final style = TextStyle(
      fontFamily: serif,
      fontSize: 16.5,
      height: 1.5,
      color: theme.colorScheme.onSurface,
    );
    final mine = repository.verseText(
      Passage(quote.book, quote.chapter, quote.verse),
    );
    final theirs = repository.verseText(
      Passage(quote.sourceBook, quote.sourceChapter, quote.sourceVerse),
    );
    final outside = quote.kind.outside;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GalleryRow(
          title: byNew ? here : there,
          under: byNew
              ? '${outside ? quote.kind.title : 'from'} $there'
              : '${quote.kind.title} in $here',
          trailing: Icon(
            open ? Icons.expand_less : Icons.expand_more,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          onTap: () => setState(
            () => open ? openQuotes.remove(quote) : openQuotes.add(quote),
          ),
        ),
        if (open)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 2, 20, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(here, style: TextStyle(color: theme.colorScheme.primary)),
                Text.rich(
                  TextSpan(
                    children: sharedWords(
                      mine,
                      outside ? '' : quote.shared,
                      style,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(there, style: TextStyle(color: theme.colorScheme.primary)),
                Text.rich(
                  TextSpan(
                    children: sharedWords(
                      theirs,
                      outside ? '' : quote.shared,
                      style,
                    ),
                  ),
                ),
                if (outside) ...[
                  const SizedBox(height: 10),
                  Text(
                    quote.shared,
                    style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
                  ),
                ],
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  children: [
                    TextButton(
                      onPressed: () =>
                          _read(quote.book, quote.chapter, quote.verse),
                      child: Text('Read $here'),
                    ),
                    TextButton(
                      onPressed: () => _read(
                        quote.sourceBook,
                        quote.sourceChapter,
                        quote.sourceVerse,
                      ),
                      child: Text('Read $there'),
                    ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GalleryScaffold(
      title: 'The Old Testament in the New',
      art: heroArt(57),
      body: SingleChildScrollView(
        padding: EdgeInsets.only(
          bottom: MediaQuery.paddingOf(context).bottom + 20,
        ),
        child: FutureBuilder<Quotes>(
          future: loading,
          builder: (context, snapshot) {
            final quotes = snapshot.data;
            if (quotes == null) {
              return const Padding(
                padding: EdgeInsets.all(40),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            final groups = _grouped(quotes);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Text(
                    view == _View.outside
                        ? 'A few places where a New Testament writer seems to '
                              'draw on a book outside the Old Testament. '
                              'Scholars read some of these as quotations and '
                              'others as shared ideas.'
                        : 'Places where a New Testament verse uses the words '
                              'of an Old Testament verse. They were found by '
                              'comparing the two texts. Tap one to see the '
                              'shared words in bold.',
                    style: const TextStyle(
                      fontFamily: serif,
                      fontSize: 17,
                      height: 1.5,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      for (final (option, label) in const [
                        (_View.newTestament, 'By New Testament book'),
                        (_View.oldTestament, 'By Old Testament book'),
                        (_View.outside, 'Beyond the Old Testament'),
                      ])
                        ChoiceChip(
                          label: Text(label),
                          selected: view == option,
                          onSelected: (_) => setState(() {
                            view = option;
                            openBooks.clear();
                            openQuotes.clear();
                          }),
                        ),
                    ],
                  ),
                ),
                for (final (index, entry) in groups.entries.indexed) ...[
                  GalleryRow(
                    title: _name(entry.key),
                    under:
                        '${entry.value.length} '
                        '${entry.value.length == 1 ? 'place' : 'places'}',
                    line: index > 0,
                    trailing: Icon(
                      openBooks.contains(entry.key)
                          ? Icons.expand_less
                          : Icons.expand_more,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    onTap: () => setState(
                      () => openBooks.contains(entry.key)
                          ? openBooks.remove(entry.key)
                          : openBooks.add(entry.key),
                    ),
                  ),
                  if (openBooks.contains(entry.key))
                    Padding(
                      padding: const EdgeInsets.only(left: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final quote in entry.value) _quote(quote, theme),
                        ],
                      ),
                    ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}
