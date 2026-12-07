/// The Tyndale notes' markup (see tool/build_tyndale.py) as text on the screen.
library;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../data/bible_repository.dart';

enum BlockKind { paragraph, heading, item, quotation }

class Block {
  const Block(this.kind, this.text);

  final BlockKind kind;

  /// The words, still carrying their inline tags.
  final String text;
}

/// A run of words in one style.
class Piece {
  const Piece(
    this.text, {
    this.bold = false,
    this.italic = false,
    this.quoted = false,
    this.capitals = false,
    this.hebrew = false,
    this.link,
  });

  final String text;
  final bool bold, italic, quoted, capitals, hebrew;

  /// Where a tap leads, for a reference.
  final Passage? link;

  @override
  bool operator ==(Object other) =>
      other is Piece &&
      other.text == text &&
      other.bold == bold &&
      other.italic == italic &&
      other.quoted == quoted &&
      other.capitals == capitals &&
      other.hebrew == hebrew &&
      other.link?.book == link?.book &&
      other.link?.chapter == link?.chapter &&
      other.link?.verse == link?.verse;

  @override
  int get hashCode => Object.hash(text, bold, italic, quoted, capitals, hebrew);
}

/// Splits a body into its blocks.
List<Block> blocksOf(String body) => [
  for (final line in body.split('\n'))
    if (line.trim().isNotEmpty)
      if (line.startsWith('# '))
        Block(BlockKind.heading, line.substring(2))
      else if (line.startsWith('- '))
        Block(BlockKind.item, line.substring(2))
      else if (line.startsWith('> '))
        Block(BlockKind.quotation, line.substring(2))
      else
        Block(BlockKind.paragraph, line),
];

final _tag = RegExp(
  r'<(/?)(b|i|q|sc|h|a)(?: r="(\d+)\.(\d+)\.(\d+)")?>|&(amp|lt|gt);',
);

/// Splits one line into pieces, each in one style.
List<Piece> piecesOf(String line) {
  final pieces = <Piece>[];
  var bold = 0, italic = 0, quoted = 0, capitals = 0, hebrew = 0;
  Passage? link;
  var at = 0;
  void add(String text) {
    if (text.isEmpty) return;
    pieces.add(
      Piece(
        text,
        bold: bold > 0,
        italic: italic > 0,
        quoted: quoted > 0,
        capitals: capitals > 0,
        hebrew: hebrew > 0,
        link: link,
      ),
    );
  }

  for (final match in _tag.allMatches(line)) {
    add(line.substring(at, match.start));
    at = match.end;
    final entity = match.group(6);
    if (entity != null) {
      add(const {'amp': '&', 'lt': '<', 'gt': '>'}[entity]!);
      continue;
    }
    final closing = match.group(1) == '/';
    final step = closing ? -1 : 1;
    switch (match.group(2)) {
      case 'b':
        bold += step;
      case 'i':
        italic += step;
      case 'q':
        quoted += step;
      case 'sc':
        capitals += step;
      case 'h':
        hebrew += step;
      case 'a':
        link = closing
            ? null
            : Passage(
                int.parse(match.group(3)!),
                int.parse(match.group(4)!),
                int.parse(match.group(5)!),
              );
    }
  }
  add(line.substring(at));
  return pieces;
}

/// The words of a line with no tags, as a screen reader would say them.
String plainOf(String line) => piecesOf(line).map((piece) => piece.text).join();

/// Notes, introductions and articles from Tyndale, set as reading. A reference in
/// them can be tapped, and then [onGo] is called with the passage.
class TyndaleText extends StatelessWidget {
  const TyndaleText({
    super.key,
    required this.body,
    required this.onGo,
    this.size = 16.5,
  });

  final String body;
  final ValueChanged<Passage> onGo;
  final double size;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SelectionArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final block in blocksOf(body))
            switch (block.kind) {
              BlockKind.heading => Padding(
                padding: const EdgeInsets.only(top: 14, bottom: 6),
                child: Semantics(
                  header: true,
                  child: Text(
                    plainOf(block.text),
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              ),
              BlockKind.item => Padding(
                padding: const EdgeInsets.only(left: 6, bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 1, right: 8),
                      child: Text('•', style: _base(theme, size)),
                    ),
                    Expanded(
                      child: _Line(text: block.text, onGo: onGo, size: size),
                    ),
                  ],
                ),
              ),
              BlockKind.quotation => Container(
                margin: const EdgeInsets.only(left: 4, bottom: 10),
                padding: const EdgeInsets.only(left: 12),
                decoration: BoxDecoration(
                  border: Border(
                    left: BorderSide(
                      color: theme.colorScheme.primary,
                      width: 2,
                    ),
                  ),
                ),
                child: _Line(
                  text: block.text,
                  onGo: onGo,
                  size: size,
                  italic: true,
                ),
              ),
              BlockKind.paragraph => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _Line(text: block.text, onGo: onGo, size: size),
              ),
            },
        ],
      ),
    );
  }
}

TextStyle _base(ThemeData theme, double size) => TextStyle(
  fontFamily: 'Spectral',
  fontSize: size,
  height: 1.55,
  color: theme.colorScheme.onSurface,
);

/// One paragraph. It keeps the gesture recognizers of its references, and lets
/// them go when it does.
class _Line extends StatefulWidget {
  const _Line({
    required this.text,
    required this.onGo,
    required this.size,
    this.italic = false,
  });

  final String text;
  final ValueChanged<Passage> onGo;
  final double size;
  final bool italic;

  @override
  State<_Line> createState() => _LineState();
}

class _LineState extends State<_Line> {
  final _recognizers = <TapGestureRecognizer>[];

  @override
  void dispose() {
    for (final each in _recognizers) {
      each.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    for (final each in _recognizers) {
      each.dispose();
    }
    _recognizers.clear();
    final theme = Theme.of(context);
    final base = _base(theme, widget.size);
    final spans = <InlineSpan>[];
    for (final piece in piecesOf(widget.text)) {
      final recognizer = piece.link == null
          ? null
          : (TapGestureRecognizer()..onTap = () => widget.onGo(piece.link!));
      if (recognizer != null) _recognizers.add(recognizer);
      spans.add(
        TextSpan(
          text: piece.capitals ? piece.text.toUpperCase() : piece.text,
          recognizer: recognizer,
          style: TextStyle(
            fontWeight: piece.bold
                ? FontWeight.w700
                : piece.quoted
                ? FontWeight.w600
                : null,
            fontStyle: piece.italic || widget.italic ? FontStyle.italic : null,
            fontSize: piece.capitals ? widget.size * .86 : null,
            letterSpacing: piece.capitals ? .4 : null,
            fontFamily: piece.hebrew ? 'NotoSerifHebrew' : null,
            color: piece.link != null ? theme.colorScheme.primary : null,
            decoration: piece.link != null ? TextDecoration.underline : null,
            decorationColor: piece.link != null
                ? theme.colorScheme.primary.withValues(alpha: .4)
                : null,
          ),
        ),
      );
    }
    return Text.rich(TextSpan(children: spans), style: base);
  }
}
