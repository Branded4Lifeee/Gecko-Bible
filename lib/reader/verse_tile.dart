import 'package:flutter/material.dart';

import '../data/bible_repository.dart';
import '../data/user_data.dart';
import '../study/mark_bar.dart';

class VerseTile extends StatelessWidget {
  const VerseTile({
    super.key,
    required this.verse,
    required this.textSize,
    required this.showOriginal,
    required this.highlighted,
    required this.onTap,
    this.mark = const Mark(),
  });

  final Verse verse;
  final double textSize;
  final bool showOriginal;
  final bool highlighted;
  final VoidCallback onTap;
  final Mark mark;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isTitle = verse.label == '0';
    final original = verse.original;
    final color = mark.highlight;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (verse.heading case final heading?)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(heading, style: theme.textTheme.titleMedium),
          ),
        InkWell(
          onTap: onTap,
          child: Container(
            color: color != null
                ? highlightColors[color]
                : highlighted
                ? theme.colorScheme.secondaryContainer
                : null,
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text.rich(
                  TextSpan(
                    text: isTitle
                        ? verse.english
                        : '${verse.label}  ${verse.english}',
                    children: [
                      if (mark.bookmarked) _icon(Icons.bookmark),
                      if (mark.note.isNotEmpty) _icon(Icons.note),
                    ],
                  ),
                  style: TextStyle(
                    fontSize: textSize,
                    height: 1.5,
                    fontStyle: isTitle ? FontStyle.italic : null,
                  ),
                ),
                if (showOriginal && original != null)
                  Text(
                    original,
                    textDirection: verse.language?.direction,
                    style: TextStyle(
                      fontSize: textSize * 0.9,
                      height: 1.8,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  InlineSpan _icon(IconData icon) => WidgetSpan(
    alignment: PlaceholderAlignment.middle,
    child: Padding(
      padding: const EdgeInsets.only(left: 6),
      child: Icon(icon, size: textSize),
    ),
  );
}
