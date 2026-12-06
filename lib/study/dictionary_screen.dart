import 'package:flutter/material.dart';

import '../data/study_repository.dart';
import '../ui/gallery.dart';

/// Searchable Easton's and Smith's Bible dictionaries.
class DictionaryScreen extends StatefulWidget {
  const DictionaryScreen({super.key, required this.study});

  final StudyRepository study;

  @override
  State<DictionaryScreen> createState() => _DictionaryScreenState();
}

class _DictionaryScreenState extends State<DictionaryScreen> {
  late var entries = widget.study.dictionary('');

  @override
  Widget build(BuildContext context) {
    return GalleryScaffold(
      title: 'Dictionary',
      art: heroArt(61),
      body: ListView.builder(
        padding: EdgeInsets.only(
          bottom: MediaQuery.paddingOf(context).bottom + 24,
        ),
        itemCount: entries.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: TextField(
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  labelText: 'Search a term',
                ),
                onChanged: (text) =>
                    setState(() => entries = widget.study.dictionary(text)),
              ),
            );
          }
          final entry = entries[index - 1];
          return ExpansionTile(
            key: ValueKey((index - 1, entry.term, entry.source)),
            tilePadding: const EdgeInsets.symmetric(horizontal: 20),
            childrenPadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            shape: const Border(),
            title: Text(entry.term),
            subtitle: Text(entry.source),
            children: [Text(entry.body)],
          );
        },
      ),
    );
  }
}

/// One dictionary entry on its own page.
class DictionaryEntryScreen extends StatelessWidget {
  const DictionaryEntryScreen({super.key, required this.entry});

  final DictionaryEntry entry;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(entry.term)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
        children: [
          Text(
            "${entry.source}'s dictionary",
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          SelectableText(
            entry.body,
            style: const TextStyle(
              fontFamily: 'Spectral',
              fontSize: 17,
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }
}
