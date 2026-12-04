import 'package:flutter/material.dart';

import '../data/bible_repository.dart';
import 'commentary.dart';

/// One commentary entry set out in headed parts and short paragraphs.
class CommentaryView extends StatelessWidget {
  const CommentaryView({
    super.key,
    required this.repository,
    required this.body,
    required this.onGo,
  });

  final BibleRepository repository;
  final String body;
  final ValueChanged<Passage> onGo;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final comment = Commentary.parse(body);
    final links = [
      for (final reference in referencesIn(body))
        if (repository.reference(reference) case final passage?)
          (reference, passage),
    ];
    final label = theme.textTheme.titleSmall?.copyWith(
      color: theme.colorScheme.primary,
    );
    const reading = TextStyle(
      fontFamily: 'Spectral',
      fontSize: 17,
      height: 1.6,
    );

    Widget paragraph(String text) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(text, style: reading),
    );

    return SelectionArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            "Matthew Henry's Concise Commentary",
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          if (comment.introduction.isNotEmpty)
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text('About this book', style: label),
              children: [
                for (final text in Commentary.paragraphsOf(
                  comment.introduction,
                ))
                  paragraph(text),
              ],
            ),
          if (comment.outline.isNotEmpty) ...[
            Text('In this chapter', style: label),
            const SizedBox(height: 6),
            for (final (topic, verses) in comment.outline)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(width: 56, child: Text(verses, style: label)),
                    Expanded(child: Text(topic)),
                  ],
                ),
              ),
            const SizedBox(height: 10),
          ],
          if (comment.verses case final verses?) ...[
            Text(
              verses.contains(RegExp(r'[-,]'))
                  ? 'Verses $verses'
                  : 'Verse $verses',
              style: label,
            ),
            const SizedBox(height: 6),
          ],
          for (final text in comment.paragraphs) paragraph(text),
          if (links.isNotEmpty) ...[
            Text('Passages mentioned', style: label),
            Wrap(
              spacing: 8,
              children: [
                for (final (reference, passage) in links)
                  ActionChip(
                    label: Text(reference),
                    onPressed: () => onGo(passage),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
