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
    this.panel,
    this.beside,
    this.besideName = '',
  });

  final Verse verse;
  final double textSize;
  final bool showOriginal;
  final bool highlighted;
  final VoidCallback onTap;
  final Mark mark;

  /// Study material unfolded under this verse, if it is open.
  final Widget? panel;

  /// The verse in another translation, if one is shown, and its short name.
  final String? beside;
  final String besideName;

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
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              color: color != null
                  ? highlightColors[color]
                  : panel != null || highlighted
                  ? theme.colorScheme.surfaceContainerHigh
                  : null,
            ),
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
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
                    fontFamily: 'Spectral',
                    fontSize: textSize,
                    height: 1.55,
                    fontStyle: isTitle ? FontStyle.italic : null,
                  ),
                ),
                if (beside case final other?)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: '$besideName  ',
                            style: TextStyle(
                              fontSize: textSize * 0.65,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                          TextSpan(text: other),
                        ],
                      ),
                      style: TextStyle(
                        fontFamily: 'Spectral',
                        fontSize: textSize * 0.85,
                        height: 1.5,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                if (showOriginal && original != null)
                  Text(
                    original,
                    textDirection: verse.language?.direction,
                    style: TextStyle(
                      fontFamily: verse.language == OriginalLanguage.greek
                          ? null
                          : 'NotoSerifHebrew',
                      fontSize: textSize * 0.9,
                      height: 1.8,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: panel ?? const SizedBox(width: double.infinity),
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
