import 'package:flutter/material.dart';

import '../data/bible_repository.dart';
import '../data/progress.dart';
import '../data/user_data.dart';
import '../settings.dart';
import '../theme.dart';
import '../ui/gallery.dart';

/// A whole number with thousands separated by commas, such as 1,189.
String withCommas(int number) => number.toString().replaceAllMapped(
  RegExp(r'\B(?=(\d{3})+(?!\d))'),
  (match) => ',',
);

/// How much of some books has been read: counts the chapters in
/// [seen] that belong to the books given.
({int read, int total}) readCount(Iterable<Book> books, Set<(int, int)> seen) {
  var read = 0;
  var total = 0;
  for (final book in books) {
    total += book.chapters;
    for (var chapter = 1; chapter <= book.chapters; chapter++) {
      if (seen.contains((book.id, chapter))) read++;
    }
  }
  return (read: read, total: total);
}

/// Every chapter of every book as a small square, lit when it has been read.
/// Touch a square to read that chapter. Pops with a [Passage].
class ReadingMapScreen extends StatefulWidget {
  const ReadingMapScreen({
    super.key,
    required this.repository,
    required this.settings,
    required this.userData,
  });

  final BibleRepository repository;
  final Settings settings;
  final UserData userData;

  @override
  State<ReadingMapScreen> createState() => _ReadingMapScreenState();
}

class _ReadingMapScreenState extends State<ReadingMapScreen> {
  /// False shows the 66 books; true shows every book in the library.
  var everything = false;

  BibleRepository get repository => widget.repository;

  List<Book> get _books => [
    for (final book in repository.books)
      if (everything || book.inCanon(Canon.protestant)) book,
  ];

  @override
  Widget build(BuildContext context) {
    return GalleryScaffold(
      title: 'Your Bible at a glance',
      art: heroArt(88),
      body: ListenableBuilder(
        listenable: Listenable.merge([widget.settings, widget.userData]),
        builder: (context, _) {
          final seen = chaptersSeen(
            repository,
            widget.settings,
            widget.userData,
          );
          final books = _books;
          final overall = readCount(books, seen);
          final sections = <String>[];
          for (final book in books) {
            if (!sections.contains(book.section)) sections.add(book.section);
          }
          final items = <Widget>[
            _summary(context, overall.read, overall.total),
            for (final section in sections) ...[
              _sectionHeading(
                context,
                section,
                readCount(books.where((b) => b.section == section), seen),
              ),
              for (final book in books.where((b) => b.section == section))
                _bookRow(context, book, seen),
            ],
          ];
          return ListView.builder(
            padding: EdgeInsets.only(
              bottom: MediaQuery.paddingOf(context).bottom + 24,
            ),
            itemCount: items.length,
            itemBuilder: (context, index) => items[index],
          );
        },
      ),
    );
  }

  Widget _summary(BuildContext context, int read, int total) {
    final theme = Theme.of(context);
    final share = total == 0 ? 0.0 : read / total;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: withCommas(read),
                  style: galleryTitle(context, 34),
                ),
                TextSpan(
                  text: ' of ${withCommas(total)} chapters read',
                  style: const TextStyle(fontFamily: serif, fontSize: 18),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: share,
              minHeight: 8,
              semanticsLabel:
                  '${withCommas(read)} of ${withCommas(total)} chapters read',
            ),
          ),
          const SizedBox(height: 10),
          Text(
            read == 0
                ? 'A chapter lights up here when you read it, or when a day '
                      'of a reading plan that holds it is ticked.'
                : 'Touch a square to read that chapter.',
            style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 10),
          SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: false, label: Text('The 66 books')),
              ButtonSegment(value: true, label: Text('Every book')),
            ],
            selected: {everything},
            onSelectionChanged: (choice) =>
                setState(() => everything = choice.first),
          ),
        ],
      ),
    );
  }

  Widget _sectionHeading(
    BuildContext context,
    String section,
    ({int read, int total}) count,
  ) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 22, 20, 4),
    child: Semantics(
      header: true,
      child: Row(
        children: [
          Expanded(child: Text(section, style: galleryTitle(context, 22))),
          Text(
            '${count.read} of ${count.total}',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    ),
  );

  Widget _bookRow(BuildContext context, Book book, Set<(int, int)> seen) {
    final theme = Theme.of(context);
    final count = readCount([book], seen);
    final done = count.read == count.total;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  book.name,
                  style: const TextStyle(
                    fontFamily: serif,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                done ? 'All read' : '${count.read} of ${count.total}',
                style: TextStyle(
                  color: done
                      ? theme.colorScheme.primary
                      : theme.colorScheme.onSurfaceVariant,
                  fontSize: 13,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 3,
            runSpacing: 3,
            children: [
              for (var chapter = 1; chapter <= book.chapters; chapter++)
                _square(
                  context,
                  book,
                  chapter,
                  seen.contains((book.id, chapter)),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _square(BuildContext context, Book book, int chapter, bool read) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      label: '${book.name} $chapter, ${read ? 'read' : 'not read yet'}',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: () => Navigator.of(context).pop(Passage(book.id, chapter)),
        child: Container(
          width: 16,
          height: 16,
          decoration: BoxDecoration(
            color: read
                ? theme.colorScheme.primary
                : theme.colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
      ),
    );
  }
}
