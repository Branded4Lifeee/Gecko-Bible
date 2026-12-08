import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/bible_repository.dart';
import '../ui/gallery.dart';
import 'arc_data.dart';

/// Every cross-reference of the app, drawn at once as arcs over a line that
/// runs from Genesis to Revelation. It reads the links from a file inside the
/// app, so it works with no connection.
class WebScreen extends StatefulWidget {
  const WebScreen({super.key, required this.repository, required this.onGo});

  final BibleRepository repository;
  final ValueChanged<Passage> onGo;

  @override
  State<WebScreen> createState() => _WebScreenState();
}

String _count(int n) => n.toString().replaceAllMapped(
  RegExp(r'(\d)(?=(\d{3})+$)'),
  (match) => '${match[1]},',
);

class _WebScreenState extends State<WebScreen> {
  static const _width = 1800, _height = 560;

  /// Kept for the rest of the session, so the screen opens at once again.
  static ArcData? _data;
  static ui.Image? _whole;

  final controller = TransformationController();
  ArcData? data;
  ui.Image? image;
  int book = -1;
  bool drawing = true;
  int _turn = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    var loaded = _data;
    if (loaded == null) {
      final bytes = (await rootBundle.load(
        'assets/arcs.bin.gz',
      )).buffer.asUint8List();
      loaded = await compute(ArcData.parse, bytes);
      _data = loaded;
    }
    if (!mounted) return;
    setState(() => data = loaded);
    await _draw(-1);
  }

  Future<void> _draw(int highlight) async {
    final links = data;
    if (links == null) return;
    final turn = ++_turn;
    if (highlight < 0 && _whole != null) {
      setState(() {
        image = _whole;
        drawing = false;
      });
      return;
    }
    setState(() => drawing = true);
    final pixels = await compute(
      drawArcs,
      ArcDrawing(links, _width, _height, highlight: highlight),
    );
    final done = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      pixels,
      _width,
      _height,
      ui.PixelFormat.rgba8888,
      done.complete,
    );
    final picture = await done.future;
    if (highlight < 0) _whole = picture;
    if (!mounted || turn != _turn) return;
    setState(() {
      image = picture;
      drawing = false;
    });
  }

  void _pick(double x, double width) {
    final links = data;
    if (links == null) return;
    final chosen = links.bookAt((x / width * links.verses).floor());
    HapticFeedback.selectionClick();
    final next = chosen == book ? -1 : chosen;
    setState(() => book = next);
    unawaited(_draw(next));
  }

  void _clear() {
    setState(() => book = -1);
    unawaited(_draw(-1));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final links = data;
    return GalleryScaffold(
      title: 'Every connection',
      art: heroArt(38),
      body: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          MediaQuery.paddingOf(context).bottom + 20,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              links == null
                  ? 'Drawing every link between verses…'
                  : 'All ${_count(links.links)} links between verses, at once. '
                        'The line runs from Genesis on the left to Revelation '
                        'on the right. Each arc joins two verses that point to '
                        'one another, and the farther apart they are, the '
                        'higher it rises.',
              style: const TextStyle(
                fontFamily: 'Spectral',
                fontSize: 17,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 14),
            _viewer(theme),
            const SizedBox(height: 6),
            Text(
              links == null
                  ? ''
                  : 'Pinch to zoom and drag to move. Touch a book to bring its '
                        'links forward.',
              style: TextStyle(
                color: theme.colorScheme.onSurfaceVariant,
                fontSize: 13,
              ),
            ),
            if (links != null) ...[
              const SizedBox(height: 12),
              if (book >= 0) _details(theme, links, book),
              const SizedBox(height: 12),
              _legend(theme, links),
            ],
          ],
        ),
      ),
    );
  }

  Widget _viewer(ThemeData theme) {
    final links = data;
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth;
        const height = 280.0, strip = 26.0;
        return ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Container(
            width: width,
            height: height,
            color: const Color(arcBackground),
            child: links == null || image == null
                ? const Center(child: CircularProgressIndicator())
                : Stack(
                    children: [
                      InteractiveViewer(
                        transformationController: controller,
                        minScale: 1,
                        maxScale: 14,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTapUp: (tap) => _pick(tap.localPosition.dx, width),
                          child: SizedBox(
                            width: width,
                            height: height,
                            child: Stack(
                              children: [
                                Positioned(
                                  left: 0,
                                  right: 0,
                                  top: 0,
                                  bottom: strip,
                                  child: Semantics(
                                    image: true,
                                    label:
                                        'Arcs for all ${_count(links.links)} '
                                        'links between verses',
                                    child: RawImage(
                                      image: image,
                                      fit: BoxFit.fill,
                                      filterQuality: FilterQuality.medium,
                                    ),
                                  ),
                                ),
                                Positioned(
                                  left: 0,
                                  right: 0,
                                  bottom: 0,
                                  height: strip,
                                  child: ListenableBuilder(
                                    listenable: controller,
                                    builder: (context, _) => CustomPaint(
                                      painter: _Strip(
                                        links,
                                        book,
                                        controller.value.getMaxScaleOnAxis(),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (drawing)
                        const Positioned(
                          left: 0,
                          right: 0,
                          top: 0,
                          child: LinearProgressIndicator(minHeight: 2),
                        ),
                    ],
                  ),
          ),
        );
      },
    );
  }

  Widget _details(ThemeData theme, ArcData links, int index) {
    final chosen = links.books[index];
    final (total, others) = links.partners(index);
    final ranked = [
      for (var i = 0; i < others.length; i++)
        if (others[i] > 0) i,
    ]..sort((a, b) => others[b].compareTo(others[a]));
    final id = widget.repository.books
        .where((each) => each.code == chosen.code)
        .map((each) => each.id)
        .firstOrNull;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(chosen.name, style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              '${_count(total)} links begin or end in ${chosen.name}. '
              'Most are with:',
            ),
            const SizedBox(height: 6),
            for (final other in ranked.take(5))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        other == index
                            ? '${chosen.name} itself'
                            : links.books[other].name,
                      ),
                    ),
                    Text(
                      _count(others[other]),
                      style: TextStyle(color: theme.colorScheme.primary),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                if (id != null)
                  FilledButton(
                    onPressed: () => widget.onGo(Passage(id, 1)),
                    child: Text('Open ${chosen.name}'),
                  ),
                TextButton(onPressed: _clear, child: const Text('Show all')),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _legend(ThemeData theme, ArcData links) {
    final counts = links.kindCounts;
    return Wrap(
      spacing: 16,
      runSpacing: 6,
      children: [
        for (final kind in ArcKind.values)
          if (counts[kind]! > 0)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: Color(kind.color),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    '${kind.title}  ${_count(counts[kind]!)}',
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
              ],
            ),
      ],
    );
  }
}

/// The books as a strip under the arcs, as wide as their verses are many.
class _Strip extends CustomPainter {
  _Strip(this.links, this.selected, this.scale);

  final ArcData links;
  final int selected;
  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.width / links.verses;
    for (final (i, book) in links.books.indexed) {
      final left = book.start * unit, wide = book.count * unit;
      final on = i == selected;
      final color = Color(
        book.section == 'Old Testament'
            ? ArcKind.oldOld.color
            : ArcKind.newNew.color,
      );
      canvas.drawRect(
        Rect.fromLTWH(left, 0, wide - 0.6 / scale, size.height),
        Paint()..color = color.withValues(alpha: on ? 0.95 : 0.28),
      );
      final room = wide * scale;
      final text = room > 7.5 * book.name.length
          ? book.name
          : room > 30
          ? book.code
          : null;
      if (text == null) continue;
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontSize: 10 / scale,
            color: on ? const Color(arcBackground) : Colors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      painter.paint(
        canvas,
        Offset(
          left + (wide - painter.width) / 2,
          (size.height - painter.height) / 2,
        ),
      );
    }
  }

  @override
  bool shouldRepaint(_Strip old) =>
      old.selected != selected || old.scale != scale || old.links != links;
}
