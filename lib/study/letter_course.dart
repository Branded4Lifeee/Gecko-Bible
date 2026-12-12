import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../data/bible_repository.dart';
import '../data/vocab.dart';
import '../settings.dart';
import '../theme.dart';
import '../ui/gallery.dart';
import 'word_speaker.dart';

/// How much of a letter has been traced: the share of the points inside the
/// letter that lie within [reach] of a stroke.
double letterCoverage(
  List<Offset> inside,
  List<List<Offset>> strokes,
  double reach,
) {
  if (inside.isEmpty) return 0;
  final near = reach * reach;
  double gap(Offset p, Offset a, Offset b) {
    final ab = b - a;
    final length = ab.distanceSquared;
    final t = length == 0
        ? 0.0
        : (((p - a).dx * ab.dx + (p - a).dy * ab.dy) / length).clamp(0.0, 1.0);
    return (p - (a + ab * t)).distanceSquared;
  }

  var covered = 0;
  for (final p in inside) {
    var found = false;
    for (final stroke in strokes) {
      for (var i = 0; i < stroke.length && !found; i++) {
        final a = stroke[i];
        final b = i + 1 < stroke.length ? stroke[i + 1] : a;
        if (gap(p, a, b) <= near) found = true;
      }
      if (found) break;
    }
    if (found) covered++;
  }
  return covered / inside.length;
}

/// Traced well enough to move on.
const traced = 0.6;

/// Four names to choose from for letter [index]: its own and three others,
/// the same each time for the same letter. As web/src/lib/letters.ts.
List<String> letterChoices(List<String> names, int index) {
  if (names.length < 4) return [...names];
  var seed = index * 7919 + 13;
  int next() => seed = (seed * 1103515245 + 12345) & 0x7fffffff;
  final picked = <int>{index};
  while (picked.length < 4) {
    picked.add(next() % names.length);
  }
  final out = [for (final i in picked) names[i]];
  for (var i = out.length - 1; i > 0; i--) {
    final j = next() % (i + 1);
    final kept = out[i];
    out[i] = out[j];
    out[j] = kept;
  }
  return out;
}

/// The letters course: one letter at a time, with its sound, traced by finger
/// over a faint copy, then a quick check of its name. Where the reader got to
/// is kept in [Settings.lettersMet]. The website has the same steps
/// (web/src/lib/study/LetterCourse.svelte).
class LetterCourseScreen extends StatefulWidget {
  const LetterCourseScreen({
    super.key,
    required this.settings,
    required this.language,
    required this.hebrew,
  });

  final Settings settings;
  final VocabLanguage language;
  final bool hebrew;

  @override
  State<LetterCourseScreen> createState() => _LetterCourseScreenState();
}

class _LetterCourseScreenState extends State<LetterCourseScreen> {
  static const _size = 280.0;

  late int index = widget.settings
      .lettersMet(widget.hebrew)
      .clamp(0, widget.language.letters.length - 1);
  late bool done =
      widget.settings.lettersMet(widget.hebrew) >=
      widget.language.letters.length;
  var checking = false;
  String? picked;
  final strokes = <List<Offset>>[];
  var score = 0.0;

  /// Points inside the letter being traced, found once it is drawn.
  List<Offset> inside = const [];

  List<AlphabetLetter> get letters => widget.language.letters;
  AlphabetLetter get letter => letters[index];

  /// Greek is traced in small letters, as the New Testament is printed.
  String get shape => widget.hebrew || letter.alternate.isEmpty
      ? letter.mark
      : letter.alternate;

  TextStyle get _font => TextStyle(
    fontFamily: widget.hebrew ? 'NotoSerifHebrew' : serif,
    fontSize: widget.hebrew ? 200 : 210,
    height: 1,
    color: const Color(0xFF000000),
  );

  @override
  void initState() {
    super.initState();
    _measure();
  }

  /// Draws the letter once, small, to know which points lie inside it.
  Future<void> _measure() async {
    final wanted = shape;
    const step = 4;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    _paintLetter(canvas, const Size(_size, _size), shape, _font);
    final image = recorder.endRecording().toImageSync(
      _size.toInt(),
      _size.toInt(),
    );
    final bytes = await image.toByteData();
    image.dispose();
    if (bytes == null || !mounted || wanted != shape) return;
    final found = <Offset>[];
    for (var y = 0; y < _size; y += step) {
      for (var x = 0; x < _size; x += step) {
        final alpha = bytes.getUint8((y * _size.toInt() + x) * 4 + 3);
        if (alpha > 96) found.add(Offset(x.toDouble(), y.toDouble()));
      }
    }
    setState(() => inside = found);
  }

  void _clear() => setState(() {
    strokes.clear();
    score = 0;
  });

  Future<void> _next() async {
    final n = index + 1;
    widget.settings.lettersMet(widget.hebrew, n);
    setState(() {
      checking = false;
      picked = null;
      strokes.clear();
      score = 0;
      inside = const [];
      if (n >= letters.length) {
        done = true;
      } else {
        index = n;
      }
    });
    if (!done) await _measure();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final language = widget.hebrew ? 'Hebrew' : 'Greek';
    return GalleryScaffold(
      title: '$language letters, one at a time',
      plain: true,
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          MediaQuery.paddingOf(context).bottom + 24,
        ),
        children: done ? _finished(context) : _lesson(context, theme),
      ),
    );
  }

  List<Widget> _finished(BuildContext context) => [
    Text(
      'You have met all ${letters.length} letters. Practise the words next, '
      'or go through the letters again.',
    ),
    const SizedBox(height: 16),
    Row(
      children: [
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Done'),
        ),
        const SizedBox(width: 8),
        OutlinedButton(
          onPressed: () {
            widget.settings.lettersMet(widget.hebrew, 0);
            setState(() {
              done = false;
              index = 0;
            });
            _measure();
          },
          child: const Text('Start again'),
        ),
      ],
    ),
  ];

  List<Widget> _lesson(BuildContext context, ThemeData theme) {
    final accent = theme.colorScheme.primary;
    final letterStyle = TextStyle(
      fontFamily: widget.hebrew ? 'NotoSerifHebrew' : serif,
      fontSize: 52,
      height: 1.1,
      color: accent,
    );
    return [
      Text(
        'Letter ${index + 1} of ${letters.length}',
        style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
      ),
      const SizedBox(height: 8),
      ClipRRect(
        borderRadius: BorderRadius.circular(3),
        child: LinearProgressIndicator(
          value: index / letters.length,
          minHeight: 3,
        ),
      ),
      const SizedBox(height: 16),
      if (!checking) ...[
        Row(
          children: [
            Text(
              widget.hebrew || letter.alternate.isEmpty
                  ? letter.mark
                  : '${letter.mark} ${letter.alternate}',
              style: letterStyle,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(letter.name, style: theme.textTheme.titleLarge),
                  Text(letter.sound),
                  if (widget.hebrew && letter.alternate.isNotEmpty)
                    Text(
                      'At the end of a word it is written ${letter.alternate}.',
                    ),
                  Text('${letter.word}  ${letter.translit} · ${letter.gloss}'),
                ],
              ),
            ),
            WordSpeaker(
              text: letter.word,
              language: widget.hebrew
                  ? OriginalLanguage.hebrew
                  : OriginalLanguage.greek,
              guide: letter.translit,
              tooltip: 'Hear it',
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          widget.hebrew
              ? 'Trace the letter with your finger. Hebrew letters are '
                    'written from the top, right to left.'
              : 'Trace the letter with your finger.',
        ),
        const SizedBox(height: 12),
        Center(
          child: Container(
            key: const ValueKey('trace'),
            width: _size,
            height: _size,
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: score >= traced
                    ? accent
                    : theme.colorScheme.outlineVariant,
              ),
            ),
            child: GestureDetector(
              onPanStart: (d) => setState(() => strokes.add([d.localPosition])),
              onPanUpdate: (d) =>
                  setState(() => strokes.last.add(d.localPosition)),
              onPanEnd: (_) =>
                  setState(() => score = letterCoverage(inside, strokes, 13)),
              child: CustomPaint(
                size: const Size(_size, _size),
                painter: _TracePainter(
                  shape: shape,
                  font: _font,
                  guide: accent.withValues(alpha: 0.24),
                  ink: accent,
                  strokes: strokes,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: _clear,
                child: const Text('Clear'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton(
                onPressed: () => setState(() => checking = true),
                child: Text(score >= traced ? 'Well traced. Next' : 'Next'),
              ),
            ),
          ],
        ),
      ] else ...[
        const Text('Which letter is this?'),
        Center(child: Text(shape, style: letterStyle.copyWith(fontSize: 80))),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final name in letterChoices([
              for (final l in letters) l.name,
            ], index))
              ChoiceChip(
                label: Text(name),
                selected: picked != null && name == letter.name,
                onSelected: picked == null
                    ? (_) => setState(() => picked = name)
                    : null,
              ),
          ],
        ),
        if (picked != null) ...[
          const SizedBox(height: 12),
          Text(picked == letter.name ? 'Right.' : 'It is ${letter.name}.'),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _next,
            child: Text(index + 1 >= letters.length ? 'Finish' : 'Next letter'),
          ),
        ],
      ],
    ];
  }
}

void _paintLetter(Canvas canvas, Size size, String text, TextStyle style) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
  )..layout();
  painter.paint(
    canvas,
    Offset(
      (size.width - painter.width) / 2,
      (size.height - painter.height) / 2 + 8,
    ),
  );
  painter.dispose();
}

class _TracePainter extends CustomPainter {
  _TracePainter({
    required this.shape,
    required this.font,
    required this.guide,
    required this.ink,
    required this.strokes,
  }) : _count = strokes.fold(0, (sum, s) => sum + s.length);

  final String shape;
  final TextStyle font;
  final Color guide;
  final Color ink;
  final List<List<Offset>> strokes;
  final int _count;

  @override
  void paint(Canvas canvas, Size size) {
    _paintLetter(canvas, size, shape, font.copyWith(color: guide));
    final pen = Paint()
      ..color = ink
      ..strokeWidth = 14
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    for (final stroke in strokes) {
      if (stroke.length == 1) {
        canvas.drawCircle(stroke.first, 7, pen..style = PaintingStyle.fill);
        pen.style = PaintingStyle.stroke;
        continue;
      }
      canvas.drawPath(Path()..addPolygon(stroke, false), pen);
    }
  }

  @override
  bool shouldRepaint(_TracePainter old) =>
      old.shape != shape || old._count != _count || old.ink != ink;
}
