import 'package:flutter/material.dart';

import '../data/study_repository.dart';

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
    return Scaffold(
      appBar: AppBar(title: const Text('Bible dictionary')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              decoration: const InputDecoration(labelText: 'Search a term'),
              onChanged: (text) =>
                  setState(() => entries = widget.study.dictionary(text)),
            ),
          ),
          Expanded(
            child: ListView(
              children: [
                for (final (index, entry) in entries.indexed)
                  ExpansionTile(
                    key: ValueKey((index, entry.term, entry.source)),
                    title: Text(entry.term),
                    subtitle: Text(entry.source),
                    childrenPadding: const EdgeInsets.all(16),
                    children: [Text(entry.body)],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
