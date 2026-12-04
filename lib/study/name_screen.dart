import 'package:flutter/material.dart';

import '../data/bible_repository.dart';

/// One person or place and every verse naming it. Pops with a [Passage].
class NameScreen extends StatelessWidget {
  const NameScreen({super.key, required this.repository, required this.name});

  final BibleRepository repository;
  final Name name;

  @override
  Widget build(BuildContext context) {
    final verses = repository.mentions(name);
    return Scaffold(
      appBar: AppBar(title: Text(name.name)),
      body: ListView.builder(
        itemCount: verses.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return ListTile(
              title: Text('${name.kind} · ${verses.length} verses'),
              subtitle: Text(name.summary),
            );
          }
          final verse = verses[index - 1];
          return ListTile(
            title: Text(verse.label),
            subtitle: Text(
              verse.text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            onTap: () => Navigator.of(context).pop(verse.target),
          );
        },
      ),
    );
  }
}
