import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/bible_repository.dart';
import '../i18n/i18n.dart';
import 'sermons_screen.dart';

/// What one screen of a sermon shows.
enum SlideKind { title, note, verse }

/// One screen of a sermon on the presenter: the title, a point from the notes,
/// or one verse with its reference.
class SermonSlide {
  const SermonSlide(this.kind, this.text, [this.label = '']);

  final SlideKind kind;
  final String text;
  final String label;

  @override
  bool operator ==(Object other) =>
      other is SermonSlide &&
      other.kind == kind &&
      other.text == text &&
      other.label == label;

  @override
  int get hashCode => Object.hash(kind, text, label);

  @override
  String toString() => '$kind $label $text';
}

/// The paragraphs of a set of notes, as Read with verses shows them: parted
/// by an empty line, or by a line that starts a heading (#) or a point (- ).
List<String> sermonParagraphs(String text) => [
  for (final p in text.split(RegExp(r'\n{2,}|\n(?=#|- )')))
    if (p.trim().isNotEmpty) p.trim(),
];

/// A sermon as screens to step through, as the website makes them: the title,
/// then each paragraph followed by every verse typed in it, one verse a screen.
List<SermonSlide> sermonSlides(
  BibleRepository repository,
  String title,
  String text,
) {
  final out = <SermonSlide>[
    if (title.trim().isNotEmpty) SermonSlide(SlideKind.title, title.trim()),
  ];
  for (final paragraph in sermonParagraphs(text)) {
    out.add(
      SermonSlide(
        SlideKind.note,
        paragraph.replaceFirst(RegExp(r'^(#+|-)\s*'), ''),
      ),
    );
    final seen = <String>{};
    for (final ref in findRefs(repository, paragraph)) {
      final p = ref.passage;
      if (!seen.add('${p.book}.${p.chapter}.${p.verse}.${ref.last}')) continue;
      final book = repository.book(p.book).name;
      // A chapter alone gives its first twelve verses.
      final first = p.verse ?? 1;
      final last = p.verse == null ? 12 : ref.last;
      for (var v = first; v <= last; v++) {
        final words = repository
            .verseText(Passage(p.book, p.chapter, v))
            .replaceAll(RegExp(r'\s+'), ' ')
            .trim();
        if (words.isEmpty) {
          if (p.verse == null) break;
          continue;
        }
        out.add(SermonSlide(SlideKind.verse, words, '$book ${p.chapter}:$v'));
      }
    }
  }
  return out;
}

/// Sermon mode: the notes on a TV or projector (by casting or a cable), one
/// point or verse at a time, very large, white on black. Tap the right or left
/// side, or use the arrow keys of a keyboard or remote, to step.
class SermonPresenterScreen extends StatefulWidget {
  const SermonPresenterScreen({super.key, required this.slides});

  final List<SermonSlide> slides;

  @override
  State<SermonPresenterScreen> createState() => _SermonPresenterScreenState();
}

class _SermonPresenterScreenState extends State<SermonPresenterScreen> {
  var _index = 0;
  var _notes = true;
  var _scale = 1.0;

  List<SermonSlide> get _shown => [
    for (final s in widget.slides)
      if (_notes || s.kind != SlideKind.note) s,
  ];

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void dispose() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  void _step(int by) {
    final last = _shown.length - 1;
    setState(() => _index = (_index + by).clamp(0, last < 0 ? 0 : last));
  }

  void _toggleNotes() {
    final shown = _shown;
    final at = _index < shown.length ? shown[_index] : null;
    setState(() {
      _notes = !_notes;
      final next = at == null ? -1 : _shown.indexOf(at);
      _index = next >= 0
          ? next
          : _index.clamp(0, _shown.isEmpty ? 0 : _shown.length - 1);
    });
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowRight ||
        key == LogicalKeyboardKey.arrowDown ||
        key == LogicalKeyboardKey.space ||
        key == LogicalKeyboardKey.pageDown) {
      _step(1);
    } else if (key == LogicalKeyboardKey.arrowLeft ||
        key == LogicalKeyboardKey.arrowUp ||
        key == LogicalKeyboardKey.pageUp) {
      _step(-1);
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final shown = _shown;
    final slide = _index < shown.length ? shown[_index] : null;
    final size = MediaQuery.sizeOf(context);
    final unit = size.shortestSide / 100;
    final length = slide?.text.length ?? 0;
    final fontSize =
        _scale *
        unit *
        (slide?.kind == SlideKind.title
            ? 7
            : length > 260
            ? 3.4
            : length > 140
            ? 4.4
            : 5.6);
    final bar = ButtonStyle(
      foregroundColor: const WidgetStatePropertyAll(Colors.white70),
      side: const WidgetStatePropertyAll(BorderSide(color: Colors.white24)),
    );
    return Focus(
      autofocus: true,
      onKeyEvent: _key,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            Positioned.fill(
              child: Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _step(-1),
                      child: Semantics(
                        button: true,
                        label: t('Verse before'),
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _step(1),
                      child: Semantics(
                        button: true,
                        label: t('Next verse'),
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            IgnorePointer(
              child: Center(
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: unit * 9,
                    vertical: unit * 12,
                  ),
                  child: slide == null
                      ? Text(
                          t(
                            'Nothing to show. Type a verse such as John 3:16 in the notes.',
                          ),
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white70),
                        )
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              slide.text,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamily: 'Spectral',
                                fontSize: fontSize,
                                height: 1.3,
                                color: switch (slide.kind) {
                                  SlideKind.title => const Color(0xFFD9B45A),
                                  SlideKind.note => const Color(0xFFF3E6C8),
                                  SlideKind.verse => Colors.white,
                                },
                              ),
                            ),
                            if (slide.label.isNotEmpty) ...[
                              SizedBox(height: unit * 4),
                              Text(
                                slide.label.toUpperCase(),
                                style: TextStyle(
                                  color: const Color(0xFFD9B45A),
                                  fontSize: unit * 3.2,
                                  letterSpacing: 2,
                                ),
                              ),
                            ],
                          ],
                        ),
                ),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    OutlinedButton(
                      style: bar,
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(t('Leave the presenter')),
                    ),
                    OutlinedButton(
                      style: bar,
                      onPressed: () => setState(
                        () => _scale = (_scale - 0.1).clamp(0.6, 1.6),
                      ),
                      child: Text(t('Smaller text')),
                    ),
                    OutlinedButton(
                      style: bar,
                      onPressed: () => setState(
                        () => _scale = (_scale + 0.1).clamp(0.6, 1.6),
                      ),
                      child: Text(t('Larger text')),
                    ),
                    OutlinedButton(
                      style: bar,
                      onPressed: _toggleNotes,
                      child: Text(_notes ? t('Notes shown') : t('Verses only')),
                    ),
                    Text(
                      '${shown.isEmpty ? 0 : _index + 1} / ${shown.length}',
                      style: const TextStyle(color: Colors.white54),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
