import 'package:flutter/material.dart';

import '../data/bible_repository.dart';
import '../data/study_repository.dart';
import 'pronounce.dart';

/// Dictionary entry for a word and the verses that use it.
class WordScreen extends StatelessWidget {
  const WordScreen({super.key, required this.repository, required this.word});

  final BibleRepository repository;
  final Word word;

  @override
  Widget build(BuildContext context) {
    final entry = repository.study.lexicon(word.strong);
    final uses = repository.study.occurrences(word.strong);
    return Scaffold(
      appBar: AppBar(title: Text(entry?.lemma ?? word.text)),
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: uses.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) return _entry(context, entry, uses.length);
          final use = uses[index - 1];
          return ListTile(
            title: Text(
              '${repository.book(use.book).name} '
              '${use.chapter}:${use.verse}',
            ),
            subtitle: Text(
              repository.verseText(use),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            onTap: () => Navigator.of(context).pop(use),
          );
        },
      ),
    );
  }

  Widget _entry(BuildContext context, LexiconEntry? entry, int uses) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (entry != null) ...[
          Text(
            '${word.strong.startsWith('H') ? sayIt(entry.translit) : entry.translit}'
            '  ·  ${entry.gloss}',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          Text(
            // Sense markers in the Greek lexicon become indented lines.
            entry.definition.replaceAll('__(', '    (').replaceAll('__', ''),
            style: const TextStyle(height: 1.6),
          ),
        ] else
          const Text('No dictionary entry for this word.'),
        const Divider(height: 32),
        Text('${word.strong}: used in $uses verses'),
      ],
    );
  }
}
