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

  static const _scopes = <String, List<String>?>{
    'All': null,
    'Old Testament': ['Old Testament'],
    'New Testament': ['New Testament'],
    'Apocrypha': ['Apocrypha'],
  };

  List<SearchResult>? results;
  var total = 0;
  var scope = 'All';
  var query = '';

  void _submit(String text) {
    final passage = widget.repository.reference(text);
    if (passage != null) {
      Navigator.of(context).pop(passage);
      return;
    }
    query = text;
    _run();
  }

  void _run() => setState(() {
    final sections = _scopes[scope];
    final found = widget.repository.find(
      query,
      limit: _limit,
      where: sections == null
          ? null
          : (book) => sections.contains(book.section),
    );
    results = found.results;
    total = found.total;
  });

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
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Row(
              children: [
                for (final each in _scopes.keys)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(each),
                      selected: each == scope,
                      showCheckmark: false,
                      onSelected: (_) {
                        scope = each;
                        query.isEmpty ? setState(() {}) : _run();
                      },
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: found == null
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'Type words and press search. Put a phrase in "quotes" '
                        'to keep it together.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  )
                : found.isEmpty
                ? const Center(child: Text('Nothing found.'))
                : ListView.builder(
                    itemCount: found.length + 1,
                    itemBuilder: (context, index) {
                      if (index == 0) {
                        return ListTile(
                          title: Text(
                            total > found.length
                                ? 'Best ${found.length} of $total matches'
                                : '$total matches',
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
          ),
        ],
      ),
    );
  }
}
