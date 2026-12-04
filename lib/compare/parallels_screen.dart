import 'package:flutter/material.dart';

import '../data/bible_repository.dart';
import 'compare_screen.dart';
import 'parallels.dart';

/// The same story or saying in different books. Pops with a [Passage].
class ParallelsScreen extends StatelessWidget {
  const ParallelsScreen({super.key, required this.repository});

  final BibleRepository repository;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Side by side')),
      body: ListView(
        padding: EdgeInsets.only(
          bottom: MediaQuery.paddingOf(context).bottom + 16,
        ),
        children: [
          for (final (title, references) in parallels)
            ListTile(
              title: Text(title),
              subtitle: Text(references.join('  ·  ')),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => CompareScreen(
                    repository: repository,
                    first: repository.reference(references[0])!,
                    second: repository.reference(references[1])!,
                    versions: references,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
