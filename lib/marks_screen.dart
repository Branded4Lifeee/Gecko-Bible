import 'package:flutter/material.dart';

import 'data/bible_repository.dart';
import 'data/user_data.dart';
import 'study/mark_bar.dart';

/// Every highlight, bookmark and note. Pops with the chosen [Passage].
class MarksScreen extends StatelessWidget {
  const MarksScreen({
    super.key,
    required this.repository,
    required this.userData,
  });

  final BibleRepository repository;
  final UserData userData;

  @override
  Widget build(BuildContext context) {
    final marks = userData.all();
    return Scaffold(
      appBar: AppBar(title: const Text('Bookmarks and notes')),
      body: marks.isEmpty
          ? const Center(child: Text('Tap a verse to mark it.'))
          : ListView.builder(
              itemCount: marks.length,
              itemBuilder: (context, index) {
                final (passage, mark) = marks[index];
                final name = repository.book(passage.book).name;
                final color = mark.highlight;
                return ListTile(
                  leading: Icon(
                    mark.bookmarked
                        ? Icons.bookmark
                        : mark.note.isNotEmpty
                        ? Icons.note
                        : Icons.circle,
                    color: color == null
                        ? null
                        : highlightColors[color].withAlpha(255),
                  ),
                  title: Text('$name ${passage.chapter}:${passage.verse}'),
                  subtitle: Text(
                    mark.note.isEmpty
                        ? repository.verseText(passage)
                        : mark.note,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onTap: () => Navigator.of(context).pop(passage),
                );
              },
            ),
    );
  }
}
