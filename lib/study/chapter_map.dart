import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../data/bible_repository.dart';
import 'bible_map.dart';

/// Degrees of longitude are narrower than degrees of latitude here.
const _narrow = 0.85;

Offset _flat(Place place) => Offset(place.longitude * _narrow, -place.latitude);

/// The area that holds every place, never so close that the land is lost.
Rect mapView(List<ChapterPlace> places) {
  var area = Rect.fromPoints(
    _flat(places.first.name.place!),
    _flat(places.first.name.place!),
  );
  for (final place in places.skip(1)) {
    final point = _flat(place.name.place!);
    area = area.expandToInclude(Rect.fromPoints(point, point));
  }
  return Rect.fromCenter(
    center: area.center,
    width: max(area.width * 1.35, 2.4),
    height: max(area.height * 1.35, 1.6),
  );
}

/// Where a place falls on a map of [size] showing [view].
Offset _onScreen(Place place, Rect view, Size size) {
  final scale = min(size.width / view.width, size.height / view.height);
  return size.center(Offset.zero) + (_flat(place) - view.center) * scale;
}

/// A map docked above the text. It shows every place the chapter names and
/// lights those in the verses on screen. The places are not joined up: the
/// order they are mentioned in is not a journey.
class ChapterMap extends StatefulWidget {
  const ChapterMap({
    super.key,
    required this.places,
    required this.inView,
    required this.onOpen,
    required this.onClose,
  });

  final List<ChapterPlace> places;

  /// Numbers of the verses being read.
  final ValueListenable<Set<int>> inView;
  final ValueChanged<Name> onOpen;
  final VoidCallback onClose;

  @override
  State<ChapterMap> createState() => _ChapterMapState();
}

class _ChapterMapState extends State<ChapterMap> {
  /// How far the reader has pinched and dragged the map.
  final zoom = TransformationController();

  List<ChapterPlace> get places => widget.places;
  ValueListenable<Set<int>> get inView => widget.inView;

  @override
  void didUpdateWidget(ChapterMap old) {
    super.didUpdateWidget(old);
    // A new chapter starts unzoomed.
    if (old.places != places) zoom.value = Matrix4.identity();
  }

  @override
  void dispose() {
    zoom.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final height = (MediaQuery.sizeOf(context).height * 0.26).clamp(
      120.0,
      280.0,
    );
    return Material(
      color: scheme.surfaceContainerLow,
      shape: Border(
        bottom: BorderSide(color: scheme.primary.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: places.isEmpty
            ? [_caption(context, const Text('No place here is on the map.'))]
            : [
                SizedBox(height: height, child: _map(context)),
                _caption(context, _lit(context)),
              ],
      ),
    );
  }

  Widget _caption(BuildContext context, Widget child) => SizedBox(
    height: 48,
    child: Row(
      children: [
        const SizedBox(width: 12),
        Expanded(child: child),
        IconButton(
          tooltip: 'Hide map',
          icon: const Icon(Icons.close),
          onPressed: widget.onClose,
        ),
      ],
    ),
  );

  /// The places lit at the moment, each opening its own page.
  Widget _lit(BuildContext context) => ValueListenableBuilder(
    valueListenable: inView,
    builder: (context, seen, _) {
      final lit = [
        for (final place in places)
          if (place.verses.any(seen.contains)) place,
      ];
      if (lit.isEmpty) {
        return Text(
          '${places.length} ${places.length == 1 ? 'place' : 'places'} in '
          'this chapter, none in the verses on screen.',
          style: Theme.of(context).textTheme.bodySmall,
        );
      }
      return ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: lit.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) => Center(
          child: ActionChip(
            label: Text(
              // A question mark: matched by spelling, not checked.
              '${lit[index].name.name}${lit[index].matched ? ' ?' : ''}',
            ),
            onPressed: () => widget.onOpen(lit[index].name),
          ),
        ),
      );
    },
  );

  Widget _map(BuildContext context) {
    final theme = Theme.of(context);
    return FutureBuilder(
      future: loadMap(),
      builder: (context, snapshot) {
        final lines = snapshot.data;
        if (lines == null) return const SizedBox.expand();
        // The view glides from one chapter's places to the next's.
        return TweenAnimationBuilder<Rect?>(
          tween: RectTween(end: mapView(places)),
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 700),
          curve: Curves.easeInOutCubic,
          builder: (context, moving, _) => LayoutBuilder(
            builder: (context, box) {
              final view = moving!;
              return Semantics(
                label: 'Map of the places in this chapter',
                child: GestureDetector(
                  onTapUp: (touch) {
                    // The nearest marker, if the touch was close to one.
                    ChapterPlace? nearest;
                    var distance = 28.0;
                    for (final place in places) {
                      final away =
                          (_onScreen(place.name.place!, view, box.biggest) -
                                  touch.localPosition)
                              .distance;
                      if (away < distance) {
                        nearest = place;
                        distance = away;
                      }
                    }
                    if (nearest != null) widget.onOpen(nearest.name);
                  },
                  child: InteractiveViewer(
                    transformationController: zoom,
                    maxScale: 8,
                    child: CustomPaint(
                      size: box.biggest,
                      painter: _ChapterPainter(
                        lines,
                        places,
                        inView,
                        view,
                        theme.colorScheme,
                        // The theme's font; a painter does not inherit it.
                        theme.textTheme.labelSmall!,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _ChapterPainter extends CustomPainter {
  _ChapterPainter(
    this.lines,
    this.places,
    this.inView,
    this.view,
    this.scheme,
    this.label,
  ) : super(repaint: inView);

  final MapLines lines;
  final List<ChapterPlace> places;
  final ValueListenable<Set<int>> inView;
  final Rect view;
  final ColorScheme scheme;
  final TextStyle label;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = min(size.width / view.width, size.height / view.height);
    final middle = size.center(Offset.zero);
    for (final (layer, color, width) in [
      ('coast', scheme.onSurfaceVariant.withValues(alpha: 0.7), 1.1),
      ('lake', scheme.onSurfaceVariant.withValues(alpha: 0.7), 1.1),
      ('river', scheme.onSurfaceVariant.withValues(alpha: 0.35), 0.8),
    ]) {
      final paint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = width;
      for (final line in lines[layer] ?? const <List<double>>[]) {
        final path = Path();
        for (var i = 0; i < line.length; i += 2) {
          final x = middle.dx + (line[i] * _narrow - view.center.dx) * scale;
          final y = middle.dy + (-line[i + 1] - view.center.dy) * scale;
          i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
        }
        canvas.drawPath(path, paint);
      }
    }

    final seen = inView.value;
    bool isLit(ChapterPlace place) => place.verses.any(seen.contains);
    // Lit places are drawn last, over the others.
    for (final lit in [false, true]) {
      for (final place in places.where((p) => isLit(p) == lit)) {
        final at = _onScreen(place.name.place!, view, size);
        if (lit) {
          canvas.drawCircle(
            at,
            11,
            Paint()..color = scheme.primary.withValues(alpha: 0.25),
          );
        }
        canvas.drawCircle(
          at,
          lit ? 5 : 3,
          Paint()
            ..color = lit
                ? scheme.primary
                : scheme.onSurfaceVariant.withValues(alpha: 0.8),
        );
      }
    }
    // Names go where there is room, the lit ones first.
    final taken = <Rect>[];
    for (final lit in [true, false]) {
      for (final place in places.where((p) => isLit(p) == lit)) {
        final at = _onScreen(place.name.place!, view, size);
        final text = TextPainter(
          text: TextSpan(
            text: place.name.name,
            style: label.copyWith(
              fontSize: lit ? 13 : 10,
              fontWeight: lit ? FontWeight.w700 : FontWeight.w400,
              color: lit ? scheme.primary : scheme.onSurfaceVariant,
              shadows: [Shadow(color: scheme.surface, blurRadius: 4)],
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        // Beside the marker if it can be, else around it: towns a few
        // miles apart are one dot at this size, and each still needs a name.
        final w = text.width, h = text.height;
        final spots = [
          Offset(8, -h / 2),
          Offset(-8 - w, -h / 2),
          if (lit) ...[
            Offset(-w / 2, 8),
            Offset(-w / 2, -8 - h),
            Offset(8, h / 2),
            Offset(8, -h * 1.5),
          ],
        ];
        for (final offset in spots) {
          final box = (at + offset) & text.size;
          final fits = box.left >= 0 && box.right <= size.width;
          if (fits && !taken.any(box.overlaps)) {
            taken.add(box);
            text.paint(canvas, box.topLeft);
            break;
          }
        }
        text.dispose();
      }
    }
  }

  @override
  bool shouldRepaint(_ChapterPainter old) =>
      old.view != view || old.places != places || old.scheme != scheme;
}
