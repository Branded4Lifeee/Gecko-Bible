import 'package:flutter/material.dart';

import '../data/bible_repository.dart';
import 'compare_screen.dart';
import 'parallels.dart';
import '../ui/gallery.dart';

/// The same story or saying in different books. Pops with a [Passage].
class ParallelsScreen extends StatelessWidget {
  const ParallelsScreen({super.key, required this.repository});

  final BibleRepository repository;

  /// Which heading a story sits under, from the books it is told in. Ids
  /// 55-58 are the Gospels and 1-39 the Old Testament.
  String _group(List<String> references) {
    final books = [
      for (final reference in references) repository.reference(reference)!.book,
    ];
    if (books.every((book) => book >= 55 && book <= 58)) {
      return 'In the Gospels';
    }
    if (books.every((book) => book <= 39)) return 'In the Old Testament';
    return 'Across collections';
  }

  @override
  Widget build(BuildContext context) {
    final groups = <String, List<(String, List<String>)>>{};
    for (final story in parallels) {
      groups.putIfAbsent(_group(story.$2), () => []).add(story);
    }
    return GalleryScaffold(
      title: 'Side by side',
      art: heroArt(63),
      body: ListView(
        padding: EdgeInsets.only(
          bottom: MediaQuery.paddingOf(context).bottom + 24,
        ),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Text(
              'One story, more than one telling. Touch an account to put it '
              'beside the first.',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          for (final MapEntry(key: name, value: stories) in groups.entries) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 8),
              child: Text(name, style: Theme.of(context).textTheme.titleLarge),
            ),
            for (final (title, references) in stories)
              _story(context, title, references),
          ],
        ],
      ),
    );
  }

  /// Opens the first account above the one at [other].
  void _open(BuildContext context, List<String> references, int other) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => CompareScreen(
            repository: repository,
            first: repository.reference(references.first)!,
            second: repository.reference(references[other])!,
            versions: references,
          ),
        ),
      );

  /// The stories that have a picture to head them.
  static const _pictured = {
    'The birth of Jesus': 57,
    'The Beatitudes': 63,
    'Walking on water': 68,
    'Entry into Jerusalem': 69,
    'The last supper': 82,
    'Gethsemane': 84,
    'The crucifixion': 88,
    'The empty tomb': 91,
  };

  Widget _story(BuildContext context, String title, List<String> references) {
    final scheme = Theme.of(context).colorScheme;
    final art = _pictured[title];
    final name = Text(
      title,
      style: galleryTitle(context, art == null ? 19 : 23),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: () => _open(context, references, 1),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (art != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: Stack(
                    children: [
                      SizedBox(
                        height: 150,
                        width: double.infinity,
                        child: Image(
                          image: heroArt(art),
                          fit: BoxFit.cover,
                          alignment: const Alignment(0, -0.4),
                          excludeFromSemantics: true,
                        ),
                      ),
                      const Positioned.fill(child: ArtFade(from: 0.3)),
                      Positioned(left: 0, right: 0, bottom: 4, child: name),
                    ],
                  ),
                )
              else ...[
                const Divider(),
                const SizedBox(height: 12),
                name,
              ],
              const SizedBox(height: 4),
              Wrap(
                spacing: 4,
                children: [
                  for (final (index, reference) in references.indexed)
                    TextButton(
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        foregroundColor: scheme.primary,
                      ),
                      onPressed: () =>
                          _open(context, references, index.clamp(1, 9)),
                      child: Text(reference),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
