import 'package:flutter/material.dart';

import '../data/bible_repository.dart';
import '../data/study_repository.dart';
import 'greek_sound.dart';
import 'pronounce.dart';
import 'word_heat.dart';
import 'word_speaker.dart';

/// Dictionary entry for a word and the verses that use it.
class WordScreen extends StatefulWidget {
  const WordScreen({super.key, required this.repository, required this.word});

  final BibleRepository repository;
  final Word word;

  @override
  State<WordScreen> createState() => _WordScreenState();
}

class _WordScreenState extends State<WordScreen> {
  late final List<Passage> allUses = repository.study.occurrences(word.strong);
  late final HeatLayout layout = HeatLayout([
    for (final book in repository.books)
      if (book.inCanon(Canon.protestant)) book,
  ]);

  /// The book whose uses are listed; null lists them all.
  Book? only;

  BibleRepository get repository => widget.repository;
  Word get word => widget.word;

  /// How many verses use the word, in each chapter.
  late final Map<(int, int), int> counts = () {
    final found = <(int, int), int>{};
    for (final use in allUses) {
      final key = (use.book, use.chapter);
      found[key] = (found[key] ?? 0) + 1;
    }
    return found;
  }();

  /// The books that use the word most, with how many verses each.
  List<(Book, int)> get busiest {
    final byBook = <int, int>{};
    for (final use in allUses) {
      byBook[use.book] = (byBook[use.book] ?? 0) + 1;
    }
    final ranked = byBook.entries.toList()
      ..sort((a, b) => b.value != a.value ? b.value - a.value : a.key - b.key);
    return [for (final e in ranked.take(6)) (repository.book(e.key), e.value)];
  }

  @override
  Widget build(BuildContext context) {
    final entry = repository.study.lexicon(word.strong);
    final book = only;
    final uses = book == null
        ? allUses
        : [
            for (final use in allUses)
              if (use.book == book.id) use,
          ];
    return Scaffold(
      appBar: AppBar(title: Text(entry?.lemma ?? word.text)),
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: uses.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) return _entry(context, entry, allUses.length, uses);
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

  Widget _entry(
    BuildContext context,
    LexiconEntry? entry,
    int total,
    List<Passage> shown,
  ) {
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
        ] else
          const Text('No dictionary entry for this word.'),
        const SizedBox(height: 12),
        Text(
          '${word.strong}: used in $total ${total == 1 ? 'verse' : 'verses'}',
        ),
        if (total > 0) ...[
          const SizedBox(height: 12),
          WordHeat(
            layout: layout,
            counts: counts,
            onChapter: (book, chapter) =>
                Navigator.of(context).pop(Passage(book.id, chapter)),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Text('Genesis', style: Theme.of(context).textTheme.bodySmall),
              const Spacer(),
              Text('Revelation', style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              ChoiceChip(
                label: const Text('All'),
                selected: only == null,
                onSelected: (_) => setState(() => only = null),
              ),
              for (final (book, count) in busiest)
                ChoiceChip(
                  label: Text('${book.name} $count'),
                  selected: only?.id == book.id,
                  onSelected: (_) => setState(() => only = book),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (only != null)
            Text(
              '${shown.length} ${shown.length == 1 ? 'verse' : 'verses'} in ${only!.name}',
            ),
        ],
        if (entry != null) ...[
          const SizedBox(height: 16),
          Text(
            // Sense markers in the Greek lexicon become indented lines.
            entry.definition.replaceAll('__(', '    (').replaceAll('__', ''),
            style: const TextStyle(height: 1.6),
          ),
        ],
        const Divider(height: 32),
      ],
    );
  }
}
