import 'package:flutter/material.dart';

import '../data/bible_repository.dart';
import 'commentary.dart';

const matchedNote =
    'Matched by spelling with a name in the Bible. It may be a different '
    'person or place.';

/// Footnotes from the printed translation of a book.
class FootNotes extends StatelessWidget {
  const FootNotes({super.key, required this.notes});

  final List<String> notes;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          "Footnotes from the older printed translation, in its editors' words.",
          style: Theme.of(context).textTheme.bodySmall,
        ),
        for (final note in notes)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: SelectableText(note, style: const TextStyle(height: 1.5)),
          ),
      ],
    );
  }
}

/// The longer commentary, closed until asked for.
class FullerCommentary extends StatelessWidget {
  const FullerCommentary({super.key, required this.body});

  final String body;

  @override
  Widget build(BuildContext context) {
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      title: const Text('Jamieson, Fausset and Brown (1871)'),
      subtitle: const Text('A fuller, verse by verse commentary'),
      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final line in body.split('\n'))
          for (final text in Commentary.paragraphsOf(line))
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                text,
                style: const TextStyle(
                  fontFamily: 'Spectral',
                  fontSize: 17,
                  height: 1.6,
                ),
              ),
            ),
      ],
    );
  }
}

/// Buttons for the words of a verse that the dictionaries explain.
class LookUp extends StatelessWidget {
  const LookUp({super.key, required this.repository, required this.text});

  final BibleRepository repository;
  final String text;

  void _show(BuildContext context, String word) {
    final entries = repository.study.define(word);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final entry in entries) ...[
              Text(
                '${entry.term}  ·  ${entry.source}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 6),
              Text(entry.body, style: const TextStyle(height: 1.5)),
              const SizedBox(height: 18),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final words = repository.study.definable(text);
    if (words.isEmpty) return const Text('No dictionary words here.');
    return Wrap(
      spacing: 8,
      children: [
        for (final word in words)
          ActionChip(label: Text(word), onPressed: () => _show(context, word)),
      ],
    );
  }
}
