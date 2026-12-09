import 'package:flutter/material.dart';

import '../data/bible_repository.dart';
import '../data/kinds.dart';
import '../data/refs.dart';
import '../ui/gallery.dart';

/// Passages gathered by kind: parables, miracles, prayers and more. Pops with a
/// [Passage] to read.
class KindsScreen extends StatelessWidget {
  const KindsScreen({super.key, required this.repository});

  final BibleRepository repository;

  @override
  Widget build(BuildContext context) {
    return GalleryScaffold(
      title: 'Browse by kind',
      art: heroArt(75),
      body: ListView(
        padding: EdgeInsets.only(
          bottom: MediaQuery.paddingOf(context).bottom + 24,
        ),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(
              'Every parable, miracle or prayer in one list, so you can read '
              'them side by side or pick one.',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          for (final kind in kinds)
            GalleryRow(
              title: kind.title,
              under: '${kind.items.length} passages. ${kind.under}',
              onTap: () async {
                final picked = await Navigator.of(context).push<Passage>(
                  MaterialPageRoute(
                    builder: (_) =>
                        KindScreen(repository: repository, kind: kind),
                  ),
                );
                if (picked != null && context.mounted) {
                  Navigator.of(context).pop(picked);
                }
              },
            ),
        ],
      ),
    );
  }
}

/// The passages of one kind.
class KindScreen extends StatelessWidget {
  const KindScreen({super.key, required this.repository, required this.kind});

  final BibleRepository repository;
  final Kind kind;

  @override
  Widget build(BuildContext context) {
    return GalleryScaffold(
      title: kind.title,
      plain: true,
      body: ListView(
        padding: EdgeInsets.only(
          bottom: MediaQuery.paddingOf(context).bottom + 24,
        ),
        children: [
          for (final (title, ref) in kind.items)
            GalleryRow(
              title: title,
              under: spoken(repository, ref),
              onTap: () {
                final passage = resolveRef(repository, ref);
                if (passage != null) Navigator.of(context).pop(passage);
              },
            ),
        ],
      ),
    );
  }
}
