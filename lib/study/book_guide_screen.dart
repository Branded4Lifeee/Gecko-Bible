import 'package:flutter/material.dart';

import '../data/bible_repository.dart';
import '../data/guides.dart';
import '../reader/book_picker.dart';
import '../theme.dart';
import '../ui/gallery.dart';

/// Opens a book's guide. Resolves to a passage if one was chosen to read.
Future<Passage?> openGuide(
  BuildContext context,
  BibleRepository repository,
  Book book,
) => Navigator.of(context).push<Passage>(
  MaterialPageRoute(
    builder: (_) => BookGuideScreen(repository: repository, book: book),
  ),
);

/// Who wrote a book and when, what it is, an outline that can be tapped, the
/// verses to know and one thing to look for. Pops with a [Passage].
class BookGuideScreen extends StatefulWidget {
  const BookGuideScreen({
    super.key,
    required this.repository,
    required this.book,
  });

  final BibleRepository repository;
  final Book book;

  @override
  State<BookGuideScreen> createState() => _BookGuideScreenState();
}

class _BookGuideScreenState extends State<BookGuideScreen> {
  late final Future<BookGuides> guides = BookGuides.load();

  Book get book => widget.book;

  void _read(BuildContext context, int chapter, [int? verse]) =>
      Navigator.of(context).pop(Passage(book.id, chapter, verse));

  /// "3:16", "3:16–18", or "verse 5" in a book of one chapter.
  String _reference(GuideVerse verse) {
    final end = verse.end == null ? '' : '–${verse.end}';
    final number = verse.verse ?? 1;
    if (book.chapters == 1) {
      return '${end.isEmpty ? 'Verse' : 'Verses'} $number$end';
    }
    return '${verse.chapter}:$number$end';
  }

  Widget _heading(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 26, 20, 8),
    child: Semantics(
      header: true,
      child: Text(text, style: galleryTitle(context, 22)),
    ),
  );

  Widget _paragraph(String text) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 20),
    child: Text(
      text,
      style: const TextStyle(fontFamily: serif, fontSize: 17, height: 1.55),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GalleryScaffold(
      title: book.name,
      body: SingleChildScrollView(
        child: FutureBuilder<BookGuides>(
          future: guides,
          builder: (context, snapshot) {
            final guide = snapshot.data?.of(book.code);
            if (snapshot.connectionState != ConnectionState.done) {
              return const Padding(
                padding: EdgeInsets.all(40),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            if (guide == null) {
              return const Padding(
                padding: EdgeInsets.all(20),
                child: Text('There is no guide for this book yet.'),
              );
            }
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.paddingOf(context).bottom + 24,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (book.date.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Text(
                        'Written: ${book.date}',
                        style: TextStyle(color: theme.colorScheme.primary),
                      ),
                    ),
                  _heading('Who wrote it, and when'),
                  _paragraph(guide.who),
                  _heading('What it is'),
                  _paragraph(guide.about),
                  if (guide.parts.isNotEmpty) ...[
                    _heading('Outline'),
                    for (final (index, part) in guide.parts.indexed)
                      GalleryRow(
                        title: part.label,
                        under: part.show,
                        line: index > 0,
                        onTap: () => _read(context, part.chapter, part.verse),
                      ),
                  ],
                  if (guide.verses.isNotEmpty) ...[
                    _heading('Verses to know'),
                    for (final (index, verse) in guide.verses.indexed)
                      GalleryRow(
                        title: _reference(verse),
                        under: widget.repository.verseText(
                          Passage(book.id, verse.chapter, verse.verse ?? 1),
                        ),
                        line: index > 0,
                        onTap: () =>
                            _read(context, verse.chapter, verse.verse ?? 1),
                      ),
                  ],
                  _heading('What to look for'),
                  _paragraph(guide.watch),
                  const SizedBox(height: 18),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Text(
                      acceptance(book),
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FilledButton(
                        onPressed: () => _read(context, 1),
                        child: Text('Read ${book.name}'),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
