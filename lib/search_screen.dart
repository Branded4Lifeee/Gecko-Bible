import 'package:flutter/material.dart';

import 'data/bible_repository.dart';

/// Searches the English text. Pops with the chosen [Passage].
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, required this.repository});

  final BibleRepository repository;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  static const _limit = 200;

  List<SearchResult>? results;

  void _submit(String text) {
    final passage = widget.repository.reference(text);
    if (passage != null) {
      Navigator.of(context).pop(passage);
      return;
    }
    setState(() => results = widget.repository.search(text, limit: _limit));
  }

  @override
  Widget build(BuildContext context) {
    final found = results;
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          autofocus: true,
          textInputAction: TextInputAction.search,
          decoration: const InputDecoration(hintText: 'Words, or John 3:16'),
          onSubmitted: _submit,
        ),
      ),
      body: found == null
          ? const Center(child: Text('Type words and press search.'))
          : found.isEmpty
          ? const Center(child: Text('Nothing found.'))
          : ListView.builder(
              itemCount: found.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return ListTile(
                    title: Text(
                      found.length == _limit
                          ? 'First $_limit matches'
                          : '${found.length} matches',
                    ),
                  );
                }
                final result = found[index - 1];
                return ListTile(
                  title: Text(result.label),
                  subtitle: Text(
                    result.text,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onTap: () => Navigator.of(context).pop(result.target),
                );
              },
            ),
    );
  }
}
