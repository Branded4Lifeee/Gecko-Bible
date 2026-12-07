import 'package:flutter/material.dart';

import '../data/bible_repository.dart';
import '../data/study_repository.dart';
import 'greek_sound.dart';
import 'pronounce.dart';
import 'word_speaker.dart';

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

  bool get _hebrew => word.strong.startsWith('H');

  /// How to say the dictionary form.
  String _guide(LexiconEntry entry) =>
      _hebrew ? sayIt(entry.translit) : sayGreek(entry.lemma);

  Widget _entry(BuildContext context, LexiconEntry? entry, int uses) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (entry != null) ...[
          Row(
            children: [
              Expanded(
                child: Text(
                  '${_guide(entry)}  ·  ${entry.gloss}',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              WordSpeaker(
                text: entry.lemma,
                language: _hebrew
                    ? OriginalLanguage.hebrew
                    : OriginalLanguage.greek,
                guide: _guide(entry),
                tooltip: 'Hear this word as listed in the dictionary',
              ),
            ],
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
