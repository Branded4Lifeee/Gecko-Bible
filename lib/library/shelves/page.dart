/// The page a book opens to: a few verses, the original lighting gold a letter
/// at a time and then the English arriving in a blue-white glow.
library;

import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../data/bible_repository.dart';
import 'scene.dart';

/// A page is drawn in units this wide, and scaled to the screen.
const pageWidth = 362.0;

/// The page's own lettering for Greek. Null leaves it to the phone, which has
/// a Greek serif of its own; a test stands one in.
@visibleForTesting
String? greekFont;

const _originalSize = 23.0;
const _hebrewSize = 28.0;
const _englishSize = 21.0;

/// The room above the text for the title, and below it for the hint.
const _top = 96.0;
const _foot = 64.0;
const _gap = 20.0;

/// A few verses of one chapter, as they are set on a page.
class BookPage {
  const BookPage({
    required this.book,
    required this.chapter,
    required this.verses,
    this.scale = 1,
  });

  final Book book;
  final int chapter;
  final List<Verse> verses;

  /// Under 1 for a single verse that is too long to fit at full size.
  final double scale;

  /// "Genesis 1:1-2".
  String get title {
    String label(Verse v) => v.label == '0' ? 'title' : v.label;
    final first = label(verses.first), last = label(verses.last);
    return '${book.name} $chapter:${first == last ? first : '$first-$last'}'
        .replaceAll('-', '–');
  }

  /// Where "read from here" leads: the first verse of the page, or the chapter
  /// when that is a psalm's title.
  Passage get passage {
    final number = verses.firstWhere((v) => v.number >= 1).number;
    return Passage(book.id, chapter, number);
  }

  /// The original, or null where the book has none.
  String? get original {
    final found = [
      for (final v in verses)
        if (v.original != null) v.original!,
    ];
    return found.isEmpty ? null : found.join(' ');
  }

  String get english => verses.map((v) => v.english).join(' ');

  OriginalLanguage? get language => [
    for (final v in verses)
      if (v.language != null) v.language,
  ].firstOrNull;

  bool get rtl => language?.direction == TextDirection.rtl;

  double get originalSize => (rtl ? _hebrewSize : _originalSize) * scale;
  double get englishSize => _englishSize * scale;

  /// How long the original takes to light, and then the English.
  Duration get goldTime => original == null
      ? Duration.zero
      : Duration(
          milliseconds: (original!.length * 42).clamp(2400, 8000).toInt(),
        );
  Duration get blueTime => Duration(
    milliseconds: (english.split(' ').length * 95).clamp(1800, 6500).toInt(),
  );
}

TextStyle _originalStyle(BookPage page) => TextStyle(
  fontFamily: page.rtl
      ? 'NotoSerifHebrew'
      : (page.language == OriginalLanguage.greek ? greekFont : null),
  fontSize: page.originalSize,
  height: 1.75,
);

TextStyle _englishStyle(BookPage page) =>
    TextStyle(fontFamily: 'Spectral', fontSize: page.englishSize, height: 1.55);

TextDirection _direction(BookPage page) =>
    page.rtl ? TextDirection.rtl : TextDirection.ltr;

/// Sets [verses] on pages, as many to a page as fit in a page [height] units
/// tall.
List<BookPage> pagesOf(
  Book book,
  int chapter,
  List<Verse> verses, {
  required double height,
}) {
  final pages = <BookPage>[];
  var current = <Verse>[];

  double used(BookPage page) {
    final original = page.original;
    var y = _top;
    if (original != null) {
      final text = TextPainter(
        text: TextSpan(text: original, style: _originalStyle(page)),
        textAlign: TextAlign.center,
        textDirection: _direction(page),
      )..layout(minWidth: pageWidth - 62, maxWidth: pageWidth - 62);
      y += text.height + _gap + _gap;
    }
    final english = TextPainter(
      text: TextSpan(text: page.english, style: _englishStyle(page)),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout(minWidth: pageWidth - 66, maxWidth: pageWidth - 66);
    return y + english.height;
  }

  bool fits(List<Verse> list, [double scale = 1]) =>
      used(
        BookPage(book: book, chapter: chapter, verses: list, scale: scale),
      ) <=
      height - _foot;

  void close() {
    if (current.isEmpty) return;
    var scale = 1.0;
    // One long verse is made smaller rather than cut off.
    if (current.length == 1) {
      for (var step = 1; step <= 10 && !fits(current, scale); step++) {
        scale = 1 - step * .05;
      }
    }
    pages.add(
      BookPage(book: book, chapter: chapter, verses: current, scale: scale),
    );
    current = [];
  }

  for (final verse in verses) {
    if (current.isNotEmpty && !fits([...current, verse])) close();
    current = [...current, verse];
  }
  close();
  return pages;
}

/// The original, lighting gold a letter at a time. [done] is how far along it
/// is, 0 to 1.
TextPainter lightOriginal(BookPage page, double done, double width) {
  final letters = page.original!.characters.toList();
  final at = done * letters.length;
  final spans = <TextSpan>[];
  for (var i = 0; i < letters.length; i++) {
    final age = at - i;
    final Color color;
    List<Shadow>? glow;
    if (age <= 0) {
      color = const Color(0x2ee2b65c);
    } else {
      final fresh = (1 - age / 7).clamp(0.0, 1.0);
      color = Color.lerp(
        const Color(0xfff6cc6a),
        const Color(0xfffff6d8),
        fresh,
      )!;
      glow = [
        Shadow(
          color: const Color(0xffffb62e).withValues(alpha: .85),
          blurRadius: 7 + 9 * fresh,
        ),
        // A wide soft glow, only while the letter is new, to keep it cheap.
        if (fresh > 0)
          Shadow(
            color: const Color(0xffff9d1c).withValues(alpha: .45 * fresh),
            blurRadius: 18 + 12 * fresh,
          ),
      ];
    }
    spans.add(
      TextSpan(
        text: letters[i],
        style: TextStyle(color: color, shadows: glow),
      ),
    );
  }
  return TextPainter(
    text: TextSpan(style: _originalStyle(page), children: spans),
    textAlign: TextAlign.center,
    textDirection: _direction(page),
  )..layout(minWidth: width, maxWidth: width);
}

/// The English, arriving a word at a time.
TextPainter lightEnglish(BookPage page, double done, double width) {
  final list = page.english.split(' ');
  final at = done * (list.length + 2);
  final spans = <TextSpan>[];
  for (var i = 0; i < list.length; i++) {
    final seen = ((at - i) / 2).clamp(0.0, 1.0);
    final fresh = (1 - (at - i) / 5).clamp(0.0, 1.0);
    spans.add(
      TextSpan(
        text: i == list.length - 1 ? list[i] : '${list[i]} ',
        style: TextStyle(
          color: const Color(0xffeef6ff).withValues(alpha: seen),
          shadows: seen <= 0
              ? null
              : [
                  Shadow(
                    color: const Color(0xff7cc0ff).withValues(alpha: .9 * seen),
                    blurRadius: 6 + 10 * fresh,
                  ),
                  Shadow(
                    color: const Color(0xff3d86ff).withValues(alpha: .6 * seen),
                    blurRadius: 16 + 14 * fresh,
                  ),
                ],
        ),
      ),
    );
  }
  return TextPainter(
    text: TextSpan(style: _englishStyle(page), children: spans),
    textAlign: TextAlign.center,
    textDirection: TextDirection.ltr,
  )..layout(minWidth: width, maxWidth: width);
}

/// Paints [page] in [r]: the vellum, the title and the lit text. [gilded] and
/// [blue] say how far the original and the English have come, from 0 to 1, and
/// [hint] how much of the line at the foot, [hintText], shows.
void paintPage(
  Canvas c,
  Rect r,
  BookPage page, {
  double gilded = 0,
  double blue = 0,
  double hint = 0,
  String hintText = 'Swipe to turn the page',
}) {
  paintVellum(c, r);
  c.save();
  c.translate(r.left, r.top);
  c.clipRect(Offset.zero & r.size);
  final base = r.width / pageWidth;
  c.scale(base);
  final w = r.width / base, h = r.height / base;
  centred(
    c,
    words(
      page.title,
      size: 22,
      color: gold,
      weight: FontWeight.w600,
      spacing: 1,
      maxWidth: w - 60,
    ),
    Offset(w / 2, 52),
  );
  c.drawRect(
    Rect.fromCenter(center: Offset(w / 2, 76), width: 60, height: 1),
    Paint()..color = const Color(0x99e2b65c),
  );
  var under = _top;
  if (page.original != null) {
    final top = lightOriginal(page, gilded, w - 62)
      ..paint(c, const Offset(31, _top));
    under = _top + top.height + _gap;
  }
  if (blue > 0) {
    if (page.original != null) {
      c.drawRect(
        Rect.fromLTWH(w * .3, under, w * .4, 1.2),
        Paint()
          ..shader = ui.Gradient.linear(
            Offset(w * .3, under),
            Offset(w * .7, under),
            const [Color(0x007cc0ff), Color(0xcc9fd0ff), Color(0x007cc0ff)],
            const [0, .5, 1],
          ),
      );
      under += _gap;
    }
    lightEnglish(page, blue, w - 66).paint(c, Offset(33, under));
  }
  if (hint > 0) {
    centred(
      c,
      words(hintText, size: 13, color: mist.withValues(alpha: hint)),
      Offset(w / 2, h - 30),
    );
  }
  c.restore();
}

/// A page that lights itself, and can be skipped to the end.
class LightPage extends StatefulWidget {
  const LightPage({
    super.key,
    required this.page,
    this.still = false,
    this.hintText = 'Swipe to turn the page',
  });

  final BookPage page;

  /// The line that comes last, at the foot of the page.
  final String hintText;

  /// Whether the whole page shows at once, for those who turn animations off.
  final bool still;

  @override
  State<LightPage> createState() => _LightPageState();
}

class _LightPageState extends State<LightPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _time;

  @override
  void initState() {
    super.initState();
    final page = widget.page;
    final total = page.goldTime + page.blueTime;
    _time = AnimationController(vsync: this, duration: total);
    if (widget.still) {
      _time.value = 1;
    } else {
      _time.forward();
    }
  }

  @override
  void dispose() {
    _time.dispose();
    super.dispose();
  }

  /// How far each stage has come, for a point in the whole.
  (double, double, double) _stages(double t) {
    final page = widget.page;
    final gold = page.goldTime.inMilliseconds.toDouble();
    final blue = page.blueTime.inMilliseconds.toDouble();
    final now = t * (gold + blue);
    final gilded = gold == 0 ? 1.0 : (now / gold).clamp(0.0, 1.0);
    final english = ((now - gold + 200) / blue).clamp(0.0, 1.0);
    final hint = ((now - gold - blue) / 500).clamp(0.0, 1.0);
    return (gilded, english, hint);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (_time.value < 1) _time.value = 1;
      },
      child: Semantics(
        label: '${widget.page.title}. ${widget.page.english}',
        container: true,
        child: ExcludeSemantics(
          child: AnimatedBuilder(
            animation: _time,
            builder: (context, _) {
              final (gilded, blue, hint) = _stages(_time.value);
              return CustomPaint(
                size: Size.infinite,
                painter: _PagePainter(
                  widget.page,
                  gilded,
                  blue,
                  hint,
                  widget.hintText,
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _PagePainter extends CustomPainter {
  _PagePainter(this.page, this.gilded, this.blue, this.hint, this.hintText);

  final BookPage page;
  final double gilded, blue, hint;
  final String hintText;

  @override
  void paint(Canvas c, Size size) => paintPage(
    c,
    Offset.zero & size,
    page,
    gilded: gilded,
    blue: blue,
    hint: hint,
    hintText: hintText,
  );

  @override
  bool shouldRepaint(_PagePainter old) =>
      old.page != page ||
      old.gilded != gilded ||
      old.blue != blue ||
      old.hint != hint ||
      old.hintText != hintText;
}
