import 'package:flutter/material.dart';

import '../data/bible_repository.dart';

/// Related passages for a verse; choosing one returns its [Passage].
class CrossReferenceSheet extends StatelessWidget {
  const CrossReferenceSheet({
    super.key,
    required this.title,
    required this.references,
  });

  final String title;
  final List<CrossReference> references;

  @override
  Widget build(BuildContext context) {
    return ListView(
      children: [
        ListTile(
          title: Text(
            'Cross-references for $title',
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        if (references.isEmpty)
          const ListTile(title: Text('None available for this verse.')),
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
}
