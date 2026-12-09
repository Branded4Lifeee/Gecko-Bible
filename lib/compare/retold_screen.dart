import 'package:flutter/material.dart';

import '../data/bible_repository.dart';
import '../data/refs.dart';
import '../data/retold.dart';
import '../ui/gallery.dart';
import 'compare_screen.dart';

/// Stories told more than once, each opening beside its other tellings.
class RetoldScreen extends StatelessWidget {
  const RetoldScreen({super.key, required this.repository});

  final BibleRepository repository;

  void _open(BuildContext context, Retold story) {
    final first = resolveRef(repository, story.first)!;
    final others = [
      for (final (label, ref) in story.others)
        (label, resolveRef(repository, ref)!),
    ];
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CompareScreen(
          repository: repository,
          first: first,
          second: others.first.$2,
          alternates: others,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GalleryScaffold(
      title: 'Told again',
      art: heroArt(91),
      body: ListView(
        padding: EdgeInsets.only(
          bottom: MediaQuery.paddingOf(context).bottom + 24,
        ),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Text(
              'Some stories are told more than once: twice in the Bible, '
              'again in books left out of it, or by Josephus, who wrote the '
              'history of the same years. Touch one to read the tellings '
              'together.',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          for (final group in retoldGroups) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 8),
              child: Text(group, style: Theme.of(context).textTheme.titleLarge),
            ),
            for (final story in retold.where((story) => story.group == group))
              GalleryRow(
                title: story.title,
                under: story.under,
                onTap: () => _open(context, story),
              ),
          ],
        ],
      ),
    );
  }
}
