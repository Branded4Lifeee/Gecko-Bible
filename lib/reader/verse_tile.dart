import 'package:flutter/material.dart';

import '../data/bible_repository.dart';
import '../data/layout.dart';
import '../data/user_data.dart';
import '../reading_font.dart';
import '../study/mark_bar.dart';
import '../i18n/i18n.dart';

class VerseTile extends StatelessWidget {
  const VerseTile({
    super.key,
    required this.verse,
    required this.textSize,
    required this.showOriginal,
    required this.highlighted,
    required this.onTap,
    this.lit = false,
    this.mark = const Mark(),
    this.panel,
    this.beside,
    this.besideName = '',
    this.setting = VerseSetting.plain,
    this.inLines = false,
    this.numberChars = 2,
    this.showNotes = true,
    this.notesOpen = false,
    this.onNotes,
    this.friendMarks = const [],
  });

  final Verse verse;
  final double textSize;
  final bool showOriginal;
  final bool highlighted;
  final VoidCallback onTap;

  /// Whether the word chosen in the open study panel is used here too.
  final bool lit;
  final Mark mark;

  /// Study material unfolded under this verse, if it is open.
  final Widget? panel;

  /// The verse in another translation, if one is shown, and its short name.
  final String? beside;
  final String besideName;

  /// Lines, a gap above and footnotes, if the verse has any.
  final VerseSetting setting;

  /// Whether the chapter is poetry or a list, so verses are set in lines.
  final bool inLines;

  /// The widest verse number in the chapter, so lines of poetry line up.
  final int numberChars;

  /// Whether footnote marks show in the text.
  final bool showNotes;

  /// Whether the notes are unfolded under the verse.
  final bool notesOpen;
  final VoidCallback? onNotes;

  /// Friends reading with you who highlighted this verse: their initial and
  /// highlight colour.
  final List<(String, int)> friendMarks;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isTitle = verse.label == '0';
    final original = verse.original;
    final color = mark.highlight;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (setting.gap && verse.heading == null)
          SizedBox(height: textSize * 0.55),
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
              border: lit
                  ? Border.all(color: theme.colorScheme.primary, width: 1.5)
                  : friendMarks.isNotEmpty
                  ? Border(
                      bottom: BorderSide(
                        color: highlightColors[friendMarks.first.$2].withValues(
                          alpha: 1,
                        ),
                        width: 3,
                      ),
                    )
                  : null,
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
                _words(context, theme, isTitle),
                if (showNotes && setting.notes.isNotEmpty)
                  AnimatedSize(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.topCenter,
                    child: notesOpen
                        ? _notes(theme)
                        : const SizedBox(width: double.infinity),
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

  /// The English: running text with the number in front, or lines of poetry
  /// with the number in a margin of its own.
  Widget _words(BuildContext context, ThemeData theme, bool isTitle) {
    final family = readingFamily(context);
    final spacing = readingSpacing(context);
    final room = readingRoom(context);
    final style = TextStyle(
      fontFamily: family,
      fontSize: textSize,
      height: 1.55 * spacing,
      letterSpacing: room.letters == 0 ? null : textSize * room.letters,
      wordSpacing: room.words == 0 ? null : textSize * room.words,
      fontStyle: isTitle ? FontStyle.italic : null,
    );
    final text = verse.english;
    final icons = [
      if (mark.bookmarked) _icon(Icons.bookmark),
      if (mark.note.isNotEmpty) _icon(Icons.note),
      for (final (initial, colour) in friendMarks)
        _friend(theme, initial, colour),
    ];
    final lines = inLines && !isTitle
        ? setting.lines(text)
        : const <VerseLine>[];
    if (lines.isEmpty) {
      return Text.rich(
        TextSpan(
          children: [
            if (!isTitle) TextSpan(text: '${verse.label}  '),
            ..._spans(theme, 0, text.length, text.length),
            ...icons,
          ],
        ),
        style: style,
      );
    }
    final margin = textSize * 0.62 * numberChars.clamp(2, 6) + 6;
    final step = textSize * 1.15;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, line) in lines.indexed)
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              SizedBox(
                width: margin,
                child: i == 0
                    ? Text(
                        verse.label,
                        style: TextStyle(
                          fontFamily: family,
                          fontSize: textSize * 0.72,
                          height: 1.55 * spacing / 0.72,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      )
                    : null,
              ),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(left: line.indent * step),
                  child: Text.rich(
                    TextSpan(
                      children: [
                        ..._spans(
                          theme,
                          line.from,
                          line.to,
                          i + 1 < lines.length
                              ? setting.starts[i + 1].$1
                              : text.length,
                        ),
                        if (i == lines.length - 1) ...icons,
                      ],
                    ),
                    style: line.atRight || line.centered
                        ? style.copyWith(
                            fontStyle: FontStyle.italic,
                            color: theme.colorScheme.onSurfaceVariant,
                          )
                        : style,
                    textAlign: line.atRight
                        ? TextAlign.right
                        : line.centered
                        ? TextAlign.center
                        : TextAlign.start,
                  ),
                ),
              ),
            ],
          ),
      ],
    );
  }

  /// The words from [from] to [to], with a mark after each word that has a
  /// footnote. Notes up to [limit] belong to this stretch.
  List<InlineSpan> _spans(ThemeData theme, int from, int to, int limit) {
    final text = verse.english;
    final spans = <InlineSpan>[];
    var at = from;
    if (showNotes) {
      for (final (n, note) in setting.notes.indexed) {
        if (note.at > limit ||
            (note.at <= from && !(note.at == 0 && from == 0))) {
          continue;
        }
        final cut = note.at.clamp(from, to);
        if (cut > at) spans.add(TextSpan(text: text.substring(at, cut)));
        at = cut;
        spans.add(_mark(theme, n));
      }
    }
    if (at < to) spans.add(TextSpan(text: text.substring(at, to)));
    return spans;
  }

  /// A small raised letter that opens the notes.
  InlineSpan _mark(ThemeData theme, int n) => WidgetSpan(
    alignment: PlaceholderAlignment.middle,
    child: Semantics(
      button: true,
      label: fill(t('Footnote {letter}'), {'letter': VerseSetting.letter(n)}),
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onNotes,
        child: SizedBox(
          width: 14,
          height: 30,
          child: Align(
            alignment: const Alignment(-0.5, -0.55),
            child: Text(
              VerseSetting.letter(n),
              style: TextStyle(
                fontFamily: 'Spectral',
                fontSize: textSize * 0.62,
                fontWeight: FontWeight.w600,
                height: 1,
                color: theme.colorScheme.primary,
              ),
            ),
          ),
        ),
      ),
    ),
  );

  /// The footnotes, each under its letter.
  Widget _notes(ThemeData theme) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: onNotes,
    child: Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 2),
      child: Container(
        decoration: BoxDecoration(
          border: Border(
            left: BorderSide(
              color: theme.colorScheme.primary.withValues(alpha: 0.6),
              width: 2,
            ),
          ),
        ),
        padding: const EdgeInsets.only(left: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (n, note) in setting.notes.indexed)
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: '${VerseSetting.letter(n)}  ',
                      style: TextStyle(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    TextSpan(text: note.text),
                  ],
                ),
                style: TextStyle(
                  fontFamily: 'Spectral',
                  fontSize: textSize * 0.78,
                  height: 1.45,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
      ),
    ),
  );

  /// A friend's initial, in their highlight colour.
  InlineSpan _friend(ThemeData theme, String initial, int colour) => WidgetSpan(
    alignment: PlaceholderAlignment.middle,
    child: Semantics(
      label: t('A friend marked this verse'),
      excludeSemantics: true,
      child: Container(
        margin: const EdgeInsets.only(left: 6),
        width: textSize * 1.1,
        height: textSize * 1.1,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: highlightColors[colour].withValues(alpha: 1),
        ),
        child: Text(
          initial,
          style: TextStyle(
            fontSize: textSize * 0.6,
            fontWeight: FontWeight.w700,
            color: Colors.black,
            fontStyle: FontStyle.normal,
            height: 1,
          ),
        ),
      ),
    ),
  );

  InlineSpan _icon(IconData icon) => WidgetSpan(
    alignment: PlaceholderAlignment.middle,
    child: Padding(
      padding: const EdgeInsets.only(left: 6),
      child: Icon(icon, size: textSize),
    ),
  );
}
