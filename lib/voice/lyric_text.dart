import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Colours of a verse as it is read.
class LyricColors {
  const LyricColors({
    required this.said,
    required this.unsaid,
    required this.glow,
  });

  final Color said;
  final Color unsaid;
  final Color glow;
}

/// A verse that fills letter by letter as it is read: each letter brightens
/// from the left, rises and glows as the voice reaches it, and the word being
/// said swells a little.
class LyricVerse extends StatelessWidget {
  const LyricVerse({
    super.key,
    required this.text,
    required this.style,
    required this.colors,
    required this.filled,
    this.motion = true,
  });

  final String text;
  final TextStyle style;
  final LyricColors colors;

  /// How many characters have been said, with the fraction of the next.
  final ValueListenable<double> filled;

  /// Off for readers who ask their phone for less motion.
  final bool motion;

  @override
  Widget build(BuildContext context) {
    final direction = Directionality.of(context);
    final scaled = MediaQuery.textScalerOf(context);
    return Semantics(
      label: text,
      child: LayoutBuilder(
        builder: (context, limits) {
          final whole = TextPainter(
            text: TextSpan(
              text: text,
              style: style.copyWith(color: colors.unsaid),
            ),
            textDirection: direction,
            textScaler: scaled,
          )..layout(maxWidth: limits.maxWidth);
          final size = Size(limits.maxWidth, whole.height);
          whole.dispose();
          return CustomPaint(
            size: size,
            painter: LyricPainter(
              text: text,
              style: style,
              colors: colors,
              filled: filled,
              width: limits.maxWidth,
              direction: direction,
              scaler: scaled,
              motion: motion,
            ),
          );
        },
      ),
    );
  }
}

/// Part of a word on one line.
class _Piece {
  _Piece(this.start, this.end, this.letters);

  final int start;
  final int end;

  /// Where each character of it sits.
  final List<Rect> letters;
  late final Offset at;
  late final Rect box = letters.reduce((a, b) => a.expandToInclude(b));
  TextPainter? said;
  TextPainter? unsaid;
}

class LyricPainter extends CustomPainter {
  LyricPainter({
    required this.text,
    required this.style,
    required this.colors,
    required this.filled,
    required this.width,
    required this.direction,
    required this.scaler,
    required this.motion,
  }) : super(repaint: filled);

  final String text;
  final TextStyle style;
  final LyricColors colors;
  final ValueListenable<double> filled;
  final double width;
  final TextDirection direction;
  final TextScaler scaler;
  final bool motion;

  List<_Piece>? _pieces;

  /// How many letters the rise of one spreads over as the voice moves on.
  static const _wake = 2.4;

  TextPainter _painter(String text, TextStyle style) => TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: direction,
    textScaler: scaler,
  )..layout();

  /// Works out where every character of every word falls.
  List<_Piece> _layOut() {
    final whole = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: direction,
      textScaler: scaler,
    )..layout(maxWidth: width);
    final lines = whole.computeLineMetrics();
    final pieces = <_Piece>[];
    var letters = <Rect>[];
    var start = 0;
    int? line;

    void finish(int end) {
      if (letters.isEmpty) return;
      final piece = _Piece(start, end, letters);
      final metrics = lines[line!];
      final probe = _painter(text.substring(start, end), style);
      // Set on the same baseline as in the whole verse.
      piece.at = Offset(
        piece.box.left,
        metrics.baseline -
            probe.computeDistanceToActualBaseline(TextBaseline.alphabetic),
      );
      probe.dispose();
      pieces.add(piece);
      letters = [];
    }

    for (var i = 0; i < text.length; i++) {
      final unit = text.codeUnitAt(i);
      // The second half of a character that takes two.
      if (unit >= 0xDC00 && unit <= 0xDFFF) continue;
      final two = unit >= 0xD800 && unit <= 0xDBFF;
      if (text[i].trim().isEmpty) {
        finish(i);
        continue;
      }
      final boxes = whole.getBoxesForSelection(
        TextSelection(baseOffset: i, extentOffset: i + (two ? 2 : 1)),
      );
      if (boxes.isEmpty) continue;
      final box = boxes.first.toRect();
      final number = _lineOf(lines, box.center.dy);
      if (letters.isNotEmpty && number != line) finish(i);
      if (letters.isEmpty) {
        start = i;
        line = number;
      }
      letters.add(box);
    }
    finish(text.length);
    whole.dispose();
    return pieces;
  }

  static int _lineOf(List<ui.LineMetrics> lines, double y) {
    for (final (i, line) in lines.indexed) {
      if (y < line.baseline + line.descent) return i;
    }
    return lines.length - 1;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final pieces = _pieces ??= _layOut();
    final said = filled.value;
    for (final piece in pieces) {
      if (said >= piece.end + (motion ? _wake : 0)) {
        (piece.said ??= _painter(
          text.substring(piece.start, piece.end),
          style.copyWith(color: colors.said),
        )).paint(canvas, piece.at);
      } else if (said <= piece.start) {
        (piece.unsaid ??= _painter(
          text.substring(piece.start, piece.end),
          style.copyWith(color: colors.unsaid),
        )).paint(canvas, piece.at);
      } else {
        _speaking(canvas, piece, said);
      }
    }
  }

  /// A word the voice is in the middle of, drawn a letter at a time.
  void _speaking(Canvas canvas, _Piece piece, double said) {
    final through = ((said - piece.start) / (piece.end - piece.start)).clamp(
      0.0,
      1.0,
    );
    canvas.save();
    if (motion) {
      final swell = 1 + 0.045 * sin(pi * through);
      final centre = piece.box.center;
      canvas.translate(centre.dx, centre.dy);
      canvas.scale(swell);
      canvas.translate(-centre.dx, -centre.dy);
    }
    var letter = 0;
    for (var i = piece.start; i < piece.end; letter++) {
      final unit = text.codeUnitAt(i);
      final wide = unit >= 0xD800 && unit <= 0xDBFF ? 2 : 1;
      final box = piece.letters[min(letter, piece.letters.length - 1)];
      final reached = said - i;
      final part = reached.clamp(0.0, 1.0);
      // Rises as it is reached and settles as the voice moves on.
      final wave = reached <= 0 || reached >= _wake
          ? 0.0
          : sin(pi * reached / _wake);
      final lift = motion ? -wave * box.height * 0.09 : 0.0;
      final origin = Offset(box.left, piece.at.dy + lift);

      var drawn = style.copyWith(
        color: part >= 1 ? colors.said : colors.unsaid,
      );
      if (part > 0 && part < 1) {
        // The brightness crosses the letter with a soft edge.
        drawn = TextStyle(
          fontFamily: style.fontFamily,
          fontFamilyFallback: style.fontFamilyFallback,
          fontSize: style.fontSize,
          fontWeight: style.fontWeight,
          height: style.height,
          letterSpacing: style.letterSpacing,
          foreground: Paint()
            ..shader = ui.Gradient.linear(
              Offset.zero,
              Offset(max(1, box.width), 0),
              [colors.said, colors.said, colors.unsaid, colors.unsaid],
              [0, part, min(1, part + 0.35), 1],
            ),
        );
      }
      if (wave > 0) {
        final glow = _painter(
          text.substring(i, i + wide),
          style.copyWith(
            color: colors.glow.withValues(alpha: 0),
            shadows: [
              Shadow(
                color: colors.glow.withValues(alpha: 0.85 * wave),
                blurRadius: 16,
              ),
            ],
          ),
        );
        glow.paint(canvas, origin);
        glow.dispose();
      }
      final painter = _painter(text.substring(i, i + wide), drawn);
      // The gradient is measured from the letter, so move to it, not the text.
      canvas.save();
      canvas.translate(origin.dx, origin.dy);
      painter.paint(canvas, Offset.zero);
      canvas.restore();
      painter.dispose();
      i += wide;
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(LyricPainter old) {
    final same =
        old.text == text &&
        old.style == style &&
        old.width == width &&
        old.scaler == scaler &&
        old.motion == motion &&
        old.colors.said == colors.said &&
        old.colors.unsaid == colors.unsaid;
    if (same) _pieces = old._pieces;
    return !same || old.filled != filled;
  }
}
