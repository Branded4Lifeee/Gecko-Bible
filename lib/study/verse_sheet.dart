import 'package:flutter/material.dart';

import '../data/bible_repository.dart';
import '../data/user_data.dart';
import 'mark_bar.dart';
import 'word_screen.dart';

/// Study material for one verse. Pops with a [Passage] to navigate to.
class VerseSheet extends StatelessWidget {
  const VerseSheet({
    super.key,
    required this.repository,
    required this.passage,
    required this.userData,
  });

  final BibleRepository repository;
  final Passage passage;
  final UserData userData;

  @override
  Widget build(BuildContext context) {
    final name = repository.book(passage.book).name;
    return DefaultTabController(
      length: 3,
      child: Column(
        children: [
          Text(
            '$name ${passage.chapter}:${passage.verse}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          MarkBar(userData: userData, passage: passage),
          const TabBar(
            tabs: [
              Tab(text: 'Cross-references'),
              Tab(text: 'Words'),
              Tab(text: 'Commentary'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                _crossReferences(context),
                _words(context),
                _commentary(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _crossReferences(BuildContext context) {
    final references = repository.crossReferences(passage);
    if (references.isEmpty) return const _Empty();
    return ListView(
      children: [
        for (final reference in references)
          ListTile(
            title: Text(reference.label),
            subtitle: Text(
              reference.preview,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            onTap: () => Navigator.of(context).pop(reference.target),
          ),
      ],
    );
  }

  Widget _words(BuildContext context) {
    final words = repository.study.words(passage);
    if (words.isEmpty) return const _Empty();
    return ListView(
      children: [
        for (final word in words)
          ListTile(
            title: Text('${word.text}  ·  ${word.gloss}'),
            subtitle: Text('${word.translit}  ·  ${word.morph}'),
            onTap: () async {
              final picked = await Navigator.of(context).push<Passage>(
                MaterialPageRoute(
                  builder: (_) =>
                      WordScreen(repository: repository, word: word),
                ),
              );
              if (picked != null && context.mounted) {
                Navigator.of(context).pop(picked);
              }
            },
          ),
      ],
    );
  }

  Widget _commentary() {
    final comment = repository.study.commentary(passage);
    if (comment == null) return const _Empty();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text("Matthew Henry's Concise Commentary"),
        const SizedBox(height: 12),
        Text(comment),
      ],
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) =>
      const Center(child: Text('None available for this verse.'));
}
