import 'package:flutter/material.dart';

import '../data/bible_repository.dart';
import '../data/omitted_verses.dart';
import '../data/variants.dart';
import '../theme.dart';
import '../ui/gallery.dart';

/// Where the old copies of the New Testament differ: the longer passages,
/// then the verses the main text skips. Pops with a [Passage].
class VariantsScreen extends StatefulWidget {
  const VariantsScreen({super.key, required this.repository});

  final BibleRepository repository;

  @override
  State<VariantsScreen> createState() => _VariantsScreenState();
}

class _VariantsScreenState extends State<VariantsScreen> {
  final open = <String>{};

  BibleRepository get repository => widget.repository;

  Book _book(String code) =>
      repository.books.firstWhere((book) => book.code == code);

  void _read(String code, int chapter, int verse) =>
      Navigator.of(context).pop(Passage(_book(code).id, chapter, verse));

  Widget _heading(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 24, 20, 6),
    child: Semantics(
      header: true,
      child: Text(text, style: galleryTitle(context, 22)),
    ),
  );

  Widget _paragraph(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
    child: Text(
      text,
      style: const TextStyle(fontFamily: serif, fontSize: 17, height: 1.55),
    ),
  );

  Widget _part(String label, String text) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '$label  ',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
          TextSpan(text: text),
        ],
      ),
      style: const TextStyle(height: 1.5),
    ),
  );

  Widget _variant(Variant variant) {
    final theme = Theme.of(context);
    final shown = open.contains(variant.show);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Material(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => setState(
            () => shown ? open.remove(variant.show) : open.add(variant.show),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: AnimatedSize(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              variant.title,
                              style: const TextStyle(
                                fontFamily: serif,
                                fontSize: 19,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              variant.show,
                              style: TextStyle(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(shown ? Icons.expand_less : Icons.expand_more),
                    ],
                  ),
                  if (shown) ...[
                    _part('The oldest copies', variant.early),
                    _part('Later copies', variant.later),
                    _part('In this app', variant.inApp),
                    if (variant.note.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Text(
                          variant.note,
                          style: TextStyle(
                            height: 1.5,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: FilledButton(
                          onPressed: () => _read(
                            variant.code,
                            variant.chapter,
                            variant.verse,
                          ),
                          child: Text('Read ${variant.show}'),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final skipped = <(Book, int, int)>[];
    for (final entry in omittedVerses.entries) {
      final book = _book(entry.key);
      for (final chapter in entry.value.entries) {
        for (final verse in chapter.value) {
          skipped.add((book, chapter.key, verse));
        }
      }
    }
    return GalleryScaffold(
      title: 'Where the copies differ',
      art: heroArt(15),
      body: SingleChildScrollView(
        padding: EdgeInsets.only(
          bottom: MediaQuery.paddingOf(context).bottom + 24,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _paragraph(variantsIntro),
            _heading('Longer passages'),
            for (final variant in variants) _variant(variant),
            _heading('Verses the main text skips'),
            _paragraph(skippedIntro),
            for (final (index, entry) in skipped.indexed)
              GalleryRow(
                title: '${entry.$1.name} ${entry.$2}:${entry.$3}',
                under:
                    repository
                        .omittedText(Passage(entry.$1.id, entry.$2, entry.$3))
                        ?.text ??
                    'Not in the oldest manuscripts.',
                line: index > 0,
                onTap: () => _read(entry.$1.code, entry.$2, entry.$3),
              ),
          ],
        ),
      ),
    );
  }
}
