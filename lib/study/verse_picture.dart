import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../data/bible_repository.dart';
import '../device/device.dart';
import '../home_widgets/home_widgets.dart';
import '../home_widgets/widget_look.dart';
import '../settings.dart';
import '../settings_scope.dart';
import 'picture_palette.dart';

const pictureSize = Size(1080, 1350);

/// The widest the first line of the original is let to be, in lines.
const _originalLines = 2;

/// Draws a verse and its reference as a PNG, in the way the home screen's
/// verse widget draws them: [look] and [theme] are its look and colours. The
/// Hebrew, Aramaic or Greek is added where it is [original].
Future<Uint8List> versePicture({
  required String verse,
  required String reference,
  String? original,
  OriginalLanguage? language,
  WidgetLook look = WidgetLook.art,
  PictureTheme theme = PictureTheme.dark,
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final images = <ui.Image>[];
  Future<ui.Image> piece(String name) async {
    final data = await rootBundle.load('assets/widget_looks/piece_$name.webp');
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    final frame = await codec.getNextFrame();
    codec.dispose();
    images.add(frame.image);
    return frame.image;
  }

  final colours = PicturePalette.of(theme);
  final drawn = _Drawing(
    canvas: canvas,
    colours: colours,
    look: look,
    verse: verse,
    reference: reference,
    original: original == null || original.isEmpty ? null : original,
    language: language,
  );
  await drawn.paint(piece);

  final picture = recorder.endRecording();
  final image = await picture.toImage(
    pictureSize.width.toInt(),
    pictureSize.height.toInt(),
  );
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  picture.dispose();
  for (final each in images) {
    each.dispose();
  }
  return data!.buffer.asUint8List();
}

/// One line or paragraph of the picture, and the space above it.
class _Item {
  _Item(this.height, this.paint, {this.gap = 0});

  final double height;
  final double gap;

  /// Draws the item with its top at [y].
  final void Function(double y) paint;
}

/// The part of the picture the words go in, and how they sit in it.
class _Zone {
  const _Zone({
    required this.left,
    required this.right,
    required this.top,
    required this.bottom,
    this.centred = false,
  });

  final double left;
  final double right;
  final double top;
  final double bottom;
  final bool centred;

  double get width => right - left;
  double get height => bottom - top;
}

class _Drawing {
  _Drawing({
    required this.canvas,
    required this.colours,
    required this.look,
    required this.verse,
    required this.reference,
    required this.original,
    required this.language,
  });

  final Canvas canvas;
  final PicturePalette colours;
  final WidgetLook look;
  final String verse;
  final String reference;
  final String? original;
  final OriginalLanguage? language;

  static final _whole = Offset.zero & pictureSize;

  /// The reference stays readable however small a long verse is drawn.
  static double _nameSize(double verse) => (verse * 0.7).clamp(36.0, 46.0);

  static Rect _all(ui.Image image) =>
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble());

  Future<void> paint(Future<ui.Image> Function(String name) piece) async {
    switch (look) {
      case WidgetLook.art:
        await _art(piece);
      case WidgetLook.page:
        await _page(piece);
      case WidgetLook.words:
        _words();
      case WidgetLook.engraving:
        await _engraving(piece);
    }
  }

  // The four looks.

  Future<void> _art(Future<ui.Image> Function(String) piece) async {
    _fill([colours.start, colours.end], _whole.topRight);
    _outline(colours.edge, 8, 3.5);
    // The cross and its light, which fade out towards the words.
    final cross = await piece('cross');
    const height = 800.0;
    final width = height * cross.width / cross.height;
    _faded(
      cross,
      Rect.fromLTWH((pictureSize.width - width) / 2, 0, width, height),
      left: 0.34,
      bottom: 0.5,
    );
    const zone = _Zone(left: 110, right: 970, top: 620, bottom: 1190);
    _compose(
      zone,
      (size) => [
        _text(verse, size, colours.text, zone),
        ..._originalLine(zone, colours.muted, 40, gap: 26),
        _text(
          reference,
          _nameSize(size),
          colours.accent,
          zone,
          weight: FontWeight.w600,
          gap: 30,
        ),
      ],
    );
    _app(colours.muted);
  }

  Future<void> _page(Future<ui.Image> Function(String) piece) async {
    _fill([colours.start, colours.end], _whole.topRight);
    for (final (inset, width, radius) in const [
      (30.0, 5.0, 50.0),
      (48.0, 2.5, 38.0),
    ]) {
      _outline(colours.frame, inset, width, radius: radius);
    }
    for (final (x, y) in const [(0, 0), (1, 0), (0, 1), (1, 1)]) {
      _corner(x == 1, y == 1);
    }
    final letter = await piece('initial');
    final (:initial, :rest) = illuminate(verse);
    const zone = _Zone(left: 130, right: 950, top: 150, bottom: 1170);
    // The gold square that holds the first letter, as wide as the widget's.
    const box = Size(196, 210);
    const gutter = 34.0;
    final side = initial.isEmpty ? 0.0 : box.width + gutter;
    final inner = _Zone(
      left: zone.left + side,
      right: zone.right,
      top: zone.top,
      bottom: zone.bottom,
    );
    _compose(zone, (size) {
      final body = _painter(
        initial.isEmpty ? verse : rest,
        size,
        colours.text,
        inner.width,
      );
      final tall = math.max(body.height, initial.isEmpty ? 0.0 : box.height);
      return [
        _Item(tall, (y) {
          if (initial.isNotEmpty) {
            final to = Rect.fromLTWH(zone.left, y, box.width, box.height);
            canvas.drawImageRect(
              letter,
              _all(letter),
              to,
              Paint()..filterQuality = FilterQuality.high,
            );
            final mark = _painter(
              initial,
              box.height * 0.7,
              colours.initial,
              box.width,
              weight: FontWeight.w600,
              align: TextAlign.center,
              height: 1.0,
            );
            mark.paint(canvas, Offset(to.left, to.center.dy - mark.height / 2));
            mark.dispose();
          }
          body.paint(canvas, Offset(inner.left, y));
          body.dispose();
        }),
        ..._originalLine(zone, colours.muted, 40, gap: 34, centred: true),
        _name(zone, colours.rubric, size, gap: 36, ornament: colours.rubric),
      ];
    });
    _app(colours.frame);
  }

  void _words() {
    _fill(
      [colours.stoneStart, colours.stoneEnd],
      _whole.topCenter,
      to: _whole.bottomCenter,
    );
    canvas.drawRect(
      _whole,
      Paint()
        ..shader = ui.Gradient.radial(_whole.topCenter, 640, [
          colours.glow,
          colours.glow.withAlpha(0),
        ]),
    );
    const zone = _Zone(
      left: 110,
      right: 970,
      top: 130,
      bottom: 1190,
      centred: true,
    );
    _compose(
      zone,
      (size) => [
        if (original != null) ...[
          ..._originalLine(
            zone,
            colours.gold,
            math.min(size * 1.3, 86),
            gap: 0,
          ),
          _Item(2, (y) {
            canvas.drawRect(
              Rect.fromLTWH(pictureSize.width / 2 - 120, y, 240, 2),
              Paint()..color = colours.frame,
            );
          }, gap: 34),
        ],
        _text(verse, size, colours.text, zone, gap: original == null ? 0 : 40),
        _text(
          reference,
          _nameSize(size),
          colours.accent,
          zone,
          weight: FontWeight.w600,
          gap: 36,
        ),
      ],
    );
    _app(colours.muted);
  }

  Future<void> _engraving(Future<ui.Image> Function(String) piece) async {
    final page = colours.engravingPage;
    canvas.drawRect(_whole, Paint()..color = page);
    _outline(colours.engravingRule, 8, 3.5);
    // The engraving, with its rounded corner off the edge of the picture.
    final scene = await piece('engraving');
    _faded(
      scene,
      Rect.fromLTWH(pictureSize.width - 660, -110, 780, 780),
      bottom: 0.4,
    );
    const zone = _Zone(left: 110, right: 970, top: 600, bottom: 1190);
    _compose(
      zone,
      (size) => [
        _text(
          reference,
          _nameSize(size),
          colours.engravingAccent,
          zone,
          weight: FontWeight.w600,
        ),
        _text(verse, size, colours.engravingText, zone, gap: 26),
        ..._originalLine(zone, colours.engravingMuted, 40, gap: 26),
      ],
    );
    _app(colours.engravingMuted);
  }

  // Parts the looks share.

  void _fill(List<Color> colour, Offset from, {Offset? to}) {
    canvas.drawRect(
      _whole,
      Paint()
        ..shader = ui.Gradient.linear(from, to ?? _whole.bottomLeft, colour),
    );
  }

  void _outline(
    Color colour,
    double inset,
    double width, {
    double radius = 64,
  }) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(_whole.deflate(inset), Radius.circular(radius)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..color = colour,
    );
  }

  /// [image] drawn in [to], fading to nothing along the fractions of its width
  /// ([left]) and height ([bottom]) that are given.
  void _faded(ui.Image image, Rect to, {double? left, double? bottom}) {
    canvas.saveLayer(to, Paint());
    canvas.drawImageRect(
      image,
      _all(image),
      to,
      Paint()..filterQuality = FilterQuality.high,
    );
    const solid = Color(0xFFFFFFFF);
    const gone = Color(0x00FFFFFF);
    if (left != null) {
      canvas.drawRect(
        to,
        Paint()
          ..blendMode = BlendMode.dstIn
          ..shader = ui.Gradient.linear(
            to.centerLeft,
            to.centerRight,
            [gone, solid],
            [0, left],
          ),
      );
    }
    if (bottom != null) {
      canvas.drawRect(
        to,
        Paint()
          ..blendMode = BlendMode.dstIn
          ..shader = ui.Gradient.linear(
            to.topCenter,
            to.bottomCenter,
            [solid, solid, gone],
            [0, bottom, 1],
          ),
      );
    }
    canvas.restore();
  }

  /// One corner of the manuscript page's frame, as the widget draws it.
  void _corner(bool right, bool bottom) {
    const size = 140.0;
    const unit = size / 28;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..color = colours.frame;
    final path = Path()
      ..moveTo(2, 26)
      ..lineTo(2, 9)
      ..quadraticBezierTo(2, 2, 9, 2)
      ..lineTo(26, 2)
      ..moveTo(7, 20)
      ..quadraticBezierTo(7, 7, 20, 7)
      ..moveTo(9, 9)
      ..lineTo(14, 14);
    canvas
      ..save()
      ..translate(
        right ? pictureSize.width - 28 : 28,
        bottom ? pictureSize.height - 28 : 28,
      )
      ..scale(right ? -unit : unit, bottom ? -unit : unit)
      ..drawPath(path, line)
      ..drawCircle(const Offset(15, 15), 2.4, Paint()..color = colours.frame)
      ..restore();
  }

  void _app(Color colour) {
    final name = _painter(
      'Branded 4 Life',
      30,
      colour.withValues(alpha: 0.8),
      pictureSize.width,
      align: TextAlign.center,
    );
    name.paint(canvas, Offset(0, pictureSize.height - 118));
    name.dispose();
  }

  TextPainter _painter(
    String text,
    double size,
    Color colour,
    double width, {
    FontWeight weight = FontWeight.w400,
    TextAlign align = TextAlign.start,
    double height = 1.45,
    String? family = 'Spectral',
    TextDirection direction = TextDirection.ltr,
    int? lines,
  }) => TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        fontFamily: family,
        fontFamilyFallback: const ['GeckoMarks'],
        fontSize: size,
        height: height,
        fontWeight: weight,
        color: colour,
      ),
    ),
    textAlign: align,
    textDirection: direction,
    maxLines: lines,
    ellipsis: lines == null ? null : '…',
  )..layout(minWidth: width, maxWidth: width);

  /// A paragraph in [zone], as high as it comes out.
  _Item _text(
    String text,
    double size,
    Color colour,
    _Zone zone, {
    FontWeight weight = FontWeight.w400,
    double gap = 0,
  }) {
    final painter = _painter(
      text,
      size,
      colour,
      zone.width,
      weight: weight,
      align: zone.centred ? TextAlign.center : TextAlign.start,
    );
    return _Item(painter.height, (y) {
      painter.paint(canvas, Offset(zone.left, y));
      painter.dispose();
    }, gap: gap);
  }

  TextPainter _originalPainter(_Zone zone, Color colour, double size) {
    final hebrew = language != OriginalLanguage.greek;
    return _painter(
      original!,
      size,
      colour,
      zone.width,
      align: zone.centred ? TextAlign.center : TextAlign.start,
      height: 1.6,
      family: hebrew ? 'NotoSerifHebrew' : null,
      direction: language?.direction ?? TextDirection.rtl,
      lines: zone.centred ? 3 : _originalLines,
    );
  }

  /// The Hebrew, Aramaic or Greek, where there is some.
  List<_Item> _originalLine(
    _Zone zone,
    Color colour,
    double size, {
    required double gap,
    bool centred = false,
  }) {
    if (original == null) return const [];
    final shown = _Zone(
      left: zone.left,
      right: zone.right,
      top: zone.top,
      bottom: zone.bottom,
      centred: centred || zone.centred,
    );
    final painter = _originalPainter(shown, colour, size);
    return [
      _Item(painter.height, (y) {
        painter.paint(canvas, Offset(zone.left, y));
        painter.dispose();
      }, gap: gap),
    ];
  }

  /// The reference, with a leaf at each side where the page look asks.
  _Item _name(
    _Zone zone,
    Color colour,
    double size, {
    required double gap,
    Color? ornament,
  }) {
    final painter = _painter(
      reference,
      _nameSize(size),
      colour,
      zone.width,
      weight: FontWeight.w600,
      align: TextAlign.center,
    );
    return _Item(painter.height, (y) {
      painter.paint(canvas, Offset(zone.left, y));
      if (ornament != null) {
        final middle = y + painter.height / 2;
        final reach = _widest(painter) / 2 + 40;
        for (final side in [-1, 1]) {
          final x = pictureSize.width / 2 + side * reach;
          canvas.drawPath(
            Path()
              ..moveTo(x - 11, middle)
              ..lineTo(x, middle - 11)
              ..lineTo(x + 11, middle)
              ..lineTo(x, middle + 11)
              ..close(),
            Paint()..color = ornament,
          );
        }
      }
      painter.dispose();
    }, gap: gap);
  }

  double _widest(TextPainter painter) =>
      painter.computeLineMetrics().fold(0.0, (a, b) => math.max(a, b.width));

  /// Builds the items at the largest size at which they fit [zone], and draws
  /// them one under another, the lot kept in the middle of it.
  void _compose(_Zone zone, List<_Item> Function(double size) build) {
    var size = 68.0;
    var items = build(size);
    double total(List<_Item> list) =>
        list.fold(0.0, (sum, item) => sum + item.height + item.gap);
    while (total(items) > zone.height && size > 24) {
      size -= 2;
      items = build(size);
    }
    var y = zone.top + math.max(0, zone.height - total(items)) / 2;
    for (final item in items) {
      y += item.gap;
      item.paint(y);
      y += item.height;
    }
  }
}

/// Shows the picture of a verse in the look of the verse widget, ready to
/// send. The reader can try the other looks before sending.
class VersePictureScreen extends StatefulWidget {
  const VersePictureScreen({
    super.key,
    required this.verse,
    required this.reference,
    required this.device,
    this.original,
    this.language,
    this.folder = getTemporaryDirectory,
  });

  final String verse;
  final String reference;

  /// The Hebrew, Aramaic or Greek of the verse, where it is held.
  final String? original;
  final OriginalLanguage? language;
  final Device device;

  /// Where the picture is put for the phone to send it from.
  final Future<Directory> Function() folder;

  @override
  State<VersePictureScreen> createState() => _VersePictureScreenState();
}

class _VersePictureScreenState extends State<VersePictureScreen> {
  late WidgetLook look;
  late PictureTheme theme;
  late Future<Uint8List> picture;

  @override
  void initState() {
    super.initState();
    // The look the verse widget has now, in the app's appearance.
    final settings = SettingsScope.maybeOf(context);
    look = settings?.widgetLook(WidgetKind.verse) ?? WidgetLook.art;
    theme = PictureTheme.of(
      settings?.appearance ?? Appearance.system,
      WidgetsBinding.instance.platformDispatcher.platformBrightness,
    );
    picture = _draw();
  }

  Future<Uint8List> _draw() => versePicture(
    verse: widget.verse,
    reference: widget.reference,
    original: widget.original,
    language: widget.language,
    look: look,
    theme: theme,
  );

  Future<void> _share() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final bytes = await picture;
      final folder = Directory('${(await widget.folder()).path}/share');
      await folder.create(recursive: true);
      const name = 'verse.png';
      await File('${folder.path}/$name').writeAsBytes(bytes);
      await widget.device.sharePicture(name);
    } on PlatformException {
      messenger.showSnackBar(
        const SnackBar(content: Text('The phone could not send the picture.')),
      );
    } on FileSystemException {
      messenger.showSnackBar(
        const SnackBar(content: Text('The picture could not be saved.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Share as a picture')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Center(
                  child: AspectRatio(
                    aspectRatio: pictureSize.aspectRatio,
                    child: FutureBuilder<Uint8List>(
                      future: picture,
                      builder: (context, snapshot) => switch (snapshot.data) {
                        null => const Center(
                          child: CircularProgressIndicator(),
                        ),
                        final bytes => ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: Image.memory(
                            bytes,
                            gaplessPlayback: true,
                            semanticLabel:
                                '${widget.verse} ${widget.reference}',
                          ),
                        ),
                      },
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  for (final each in WidgetLook.values)
                    ChoiceChip(
                      label: Text(each.title),
                      selected: each == look,
                      onSelected: (_) => setState(() {
                        look = each;
                        picture = _draw();
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                icon: const Icon(Icons.share),
                label: const Text('Share'),
                onPressed: _share,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
