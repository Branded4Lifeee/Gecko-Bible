import 'package:flutter/material.dart';

import '../data/bible_repository.dart';

class VerseTile extends StatelessWidget {
  const VerseTile({
    super.key,
    required this.verse,
    required this.textSize,
    required this.showOriginal,
    required this.highlighted,
    required this.onTap,
  });

  final Verse verse;
  final double textSize;
  final bool showOriginal;
  final bool highlighted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isTitle = verse.label == '0';
    final original = verse.original;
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
            color: highlighted ? theme.colorScheme.secondaryContainer : null,
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  isTitle ? verse.english : '${verse.label}  ${verse.english}',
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
}
