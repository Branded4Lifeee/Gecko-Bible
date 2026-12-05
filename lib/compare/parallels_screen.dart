import 'package:flutter/material.dart';

import '../data/bible_repository.dart';
import '../ui/panels.dart';
import 'compare_screen.dart';
import 'parallels.dart';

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
    return BackdropScaffold(
      title: 'Side by side',
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          MediaQuery.paddingOf(context).bottom + 24,
        ),
        children: [
          Text(
            'One story, more than one telling. Touch an account to put it '
            'beside the first.',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          for (final MapEntry(key: name, value: stories) in groups.entries) ...[
            SectionLabel(name),
            for (final (title, references) in stories)
              _card(context, title, references),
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

  Widget _card(BuildContext context, String title, List<String> references) {
    final scheme = Theme.of(context).colorScheme;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
      side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.6)),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: scheme.surfaceContainerLow,
        shape: shape,
        child: InkWell(
          customBorder: shape,
          onTap: () => _open(context, references, 1),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontFamily: 'Spectral', fontSize: 19),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    for (final (index, reference) in references.indexed) ...[
                      if (index > 0) const SizedBox(width: 6),
                      Expanded(
                        child: _account(
                          context,
                          reference,
                          () => _open(context, references, index.clamp(1, 9)),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// One telling: the book above, the opening verse below.
  Widget _account(BuildContext context, String reference, VoidCallback onTap) {
    final scheme = Theme.of(context).colorScheme;
    final cut = reference.lastIndexOf(' ');
    return Material(
      color: scheme.surface.withValues(alpha: 0.55),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: scheme.primary.withValues(alpha: 0.3)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
          child: Column(
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(reference.substring(0, cut)),
              ),
              const SizedBox(height: 2),
              Text(
                reference.substring(cut + 1),
                style: TextStyle(
                  color: scheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
