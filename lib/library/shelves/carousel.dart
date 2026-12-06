/// The books of one shelf, turned face out in a row to swipe through.
library;

import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/bible_repository.dart';
import '../../data/user_data.dart';
import 'cover_screen.dart';
import 'scene.dart';
import 'shelf_room.dart';

/// Where a book stands in the row, from [dx] to the left or right of the
/// middle, and how it is turned. Slots go from two places to the left of the
/// book in front to two places to the right.
class _Slot {
  const _Slot(this.dx, this.dy, this.z, this.yaw, this.scale);

  final double dx, dy, z, yaw, scale;

  _Slot lerp(_Slot to, double t) => _Slot(
    ui.lerpDouble(dx, to.dx, t)!,
    ui.lerpDouble(dy, to.dy, t)!,
    ui.lerpDouble(z, to.z, t)!,
    ui.lerpDouble(yaw, to.yaw, t)!,
    ui.lerpDouble(scale, to.scale, t)!,
  );
}

const _slots = [
  _Slot(-201, -12, -420, 1.05, 1.5),
  _Slot(-159, -6, -190, .92, 1.52),
  _Slot(5, 0, 40, .2, 1.45),
  _Slot(159, -6, -190, -.92, 1.52),
  _Slot(201, -12, -420, -1.05, 1.5),
];

/// The pose of a book [place] steps from the one in front (negative to the
/// left), in a row [width] across whose front book is centred at [middle]. A
/// fraction of a step is a book on its way.
Pose carouselPose(double place, double width, double middle) {
  final c = place.clamp(-2.0, 2.0);
  final low = c.floor(), high = c.ceil();
  var slot = _slots[low + 2].lerp(_slots[high + 2], c - low);
  if (place.abs() > 2) {
    // Past the edge: slide on out of sight.
    final out = place.abs() - 2, side = place.sign;
    slot = _Slot(
      slot.dx + side * 120 * out,
      slot.dy,
      slot.z - 200 * out,
      slot.yaw + side * -.1 * out,
      slot.scale,
    );
  }
  return Pose(
    width / 2 + slot.dx,
    middle + slot.dy,
    slot.z,
    yaw: slot.yaw,
    scale: slot.scale,
  );
}

/// How tall the picture of the row is.
const carouselHeight = 470.0;
const _middle = 240.0;

class _RowPainter extends CustomPainter {
  _RowPainter(this.specs, this.position) : super(repaint: position);

  final List<Spec> specs;
  final ValueNotifier<double> position;

  @override
  void paint(Canvas c, Size size) {
    final all = Offset.zero & size;
    c.drawRect(
      all,
      Paint()
        ..shader = ui.Gradient.radial(
          Offset(size.width / 2, _middle),
          size.width * 1.05,
          const [Color(0x66e9a24a), Color(0x22734a9a), Color(0x00000000)],
          const [0, .45, 1],
        ),
    );
    final stage = Stage(size, eye: Offset(size.width / 2, _middle + 50));
    final here = position.value;
    final shown = [
      for (var i = 0; i < specs.length; i++)
        if ((i - here).abs() < 2.8) i,
    ]..sort((a, b) => (b - here).abs().compareTo((a - here).abs()));
    for (final i in shown) {
      final pose = carouselPose(i - here, size.width, _middle);
      final spec = specs[i];
      if ((i - here).abs() < 1.6) {
        // A soft reflection in a dark floor.
        c.saveLayer(all, Paint());
        c.save();
        final foot = stage.project(pose.at(0, spec.h / 2, 0)).dy;
        c.translate(0, foot * 2 + 4);
        c.scale(1, -1);
        drawBook(c, stage, spec, pose);
        c.restore();
        c.drawRect(
          all,
          Paint()
            ..blendMode = BlendMode.dstIn
            ..shader = ui.Gradient.linear(
              Offset(0, foot),
              Offset(0, foot + 120),
              const [Color(0x55000000), Color(0x00000000)],
            ),
        );
        c.restore();
      }
      drawBook(c, stage, spec, pose);
    }
  }

  @override
  bool shouldRepaint(_RowPainter old) => old.specs != specs;
}

/// Opens the books of [section] as a row of covers. Returns the passage chosen
/// to read, if one was.
Future<Passage?> browseCovers(
  BuildContext context, {
  required BibleRepository repository,
  required String section,
  required UserData userData,
  int start = 0,
}) {
  return Navigator.of(context).push<Passage>(
    PageRouteBuilder<Passage>(
      transitionDuration: const Duration(milliseconds: 260),
      reverseTransitionDuration: const Duration(milliseconds: 200),
      transitionsBuilder: (_, animation, _, child) =>
          FadeTransition(opacity: animation, child: child),
      pageBuilder: (_, _, _) => ShelfCarousel(
        repository: repository,
        section: section,
        userData: userData,
        start: start,
      ),
    ),
  );
}

class ShelfCarousel extends StatefulWidget {
  const ShelfCarousel({
    super.key,
    required this.repository,
    required this.section,
    required this.userData,
    this.start = 0,
  });

  final BibleRepository repository;
  final String section;
  final UserData userData;
  final int start;

  @override
  State<ShelfCarousel> createState() => _ShelfCarouselState();
}

class _ShelfCarouselState extends State<ShelfCarousel>
    with SingleTickerProviderStateMixin {
  /// How far apart the books are, in pixels of a drag.
  static const _step = 120.0;

  late final List<Book> _books = [
    for (final book in widget.repository.books)
      if (book.section == widget.section) book,
  ];
  late final List<Spec> _specs = [
    for (final book in _books)
      Spec(book, leather(book), 128, 188, thickness(book)),
  ];
  late final ValueNotifier<double> _position = ValueNotifier(
    widget.start.clamp(0, _books.length - 1).toDouble(),
  );
  late final AnimationController _settle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 360),
  );

  int get _index => _position.value.round().clamp(0, _books.length - 1);

  /// The book in front, for the words below: changes only when another comes
  /// forward, and not while the row is moving.
  late final ValueNotifier<int> _shown = ValueNotifier(_index);

  /// The row of covers, to find where it stands on the screen.
  final _row = GlobalKey();

  @override
  void initState() {
    super.initState();
    _position.addListener(() {
      if (_index != _shown.value) _shown.value = _index;
    });
  }

  @override
  void dispose() {
    _settle.dispose();
    _position.dispose();
    _shown.dispose();
    super.dispose();
  }

  /// Turns the row to [index], gliding there unless animations are off.
  void _goTo(int index) {
    final to = index.clamp(0, _books.length - 1).toDouble();
    _settle.stop();
    if (MediaQuery.disableAnimationsOf(context)) {
      _position.value = to;
      return;
    }
    final from = _position.value;
    final curve = CurvedAnimation(parent: _settle, curve: Curves.easeOutCubic);
    void tick() => _position.value = ui.lerpDouble(from, to, curve.value)!;
    curve.addListener(tick);
    _settle.forward(from: 0).whenCompleteOrCancel(() {
      curve.removeListener(tick);
      curve.dispose();
    });
    if (to != from) HapticFeedback.selectionClick();
  }

  void _drag(DragUpdateDetails drag) {
    _settle.stop();
    _position.value = (_position.value - drag.delta.dx / _step).clamp(
      -.35,
      _books.length - 1 + .35,
    );
  }

  void _release(DragEndDetails drag) {
    final fling = -(drag.primaryVelocity ?? 0) / (_step * 6);
    _goTo((_position.value + fling.clamp(-2.0, 2.0)).round());
  }

  /// A touch at [x] across the row: the front book opens, another comes
  /// forward.
  Future<void> _tap(double x, double width) async {
    final side = x - width / 2;
    if (side.abs() < 90) {
      await _take(_index);
    } else {
      _goTo(_index + (side < 0 ? -1 : 1) * (side.abs() > 190 ? 2 : 1));
    }
  }

  Future<void> _take(int index) async {
    final width = MediaQuery.sizeOf(context).width;
    // The row can be scrolled, and sit lower under large text, so it is asked
    // where it is.
    final box = _row.currentContext?.findRenderObject() as RenderBox?;
    final top = box != null && box.attached
        ? box.localToGlobal(Offset.zero).dy
        : MediaQuery.paddingOf(context).top + 96;
    final spec = _specs[index];
    final passage = await takeDown(
      context,
      shelved: Shelved(spec, 0),
      from: Rect.fromCenter(
        center: Offset(width / 2 + 5, top + _middle),
        width: spec.t,
        height: spec.h,
      ),
      repository: widget.repository,
      userData: widget.userData,
    );
    if (passage != null && mounted) Navigator.of(context).pop(passage);
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Scaffold(
      backgroundColor: deep,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // The page scrolls where the screen is too short for the row and
          // the words under it, as on a small phone or with large text.
          CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(height: top + 8),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(60, 8, 20, 0),
                      child: Semantics(
                        header: true,
                        child: Text(
                          widget.section,
                          style: const TextStyle(
                            fontFamily: 'Spectral',
                            fontSize: 30,
                            height: 1.15,
                            color: ivory,
                          ),
                        ),
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.fromLTRB(60, 4, 20, 0),
                      child: Text(
                        'Swipe to turn through the shelf',
                        style: TextStyle(fontSize: 14.5, color: mist),
                      ),
                    ),
                    const SizedBox(height: 8),
                    LayoutBuilder(
                      key: _row,
                      builder: (context, box) => ValueListenableBuilder<int>(
                        valueListenable: _shown,
                        builder: (context, index, child) {
                          final last = _books.length - 1;
                          return Semantics(
                            label: 'Covers of ${widget.section}',
                            value: _books[index].name,
                            increasedValue: index < last
                                ? _books[index + 1].name
                                : null,
                            decreasedValue: index > 0
                                ? _books[index - 1].name
                                : null,
                            onIncrease: index < last
                                ? () => _goTo(index + 1)
                                : null,
                            onDecrease: index > 0
                                ? () => _goTo(index - 1)
                                : null,
                            child: child,
                          );
                        },
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onHorizontalDragUpdate: _drag,
                          onHorizontalDragEnd: _release,
                          onTapUp: (tap) =>
                              _tap(tap.localPosition.dx, box.maxWidth),
                          child: ExcludeSemantics(
                            child: RepaintBoundary(
                              child: CustomPaint(
                                size: Size(box.maxWidth, carouselHeight),
                                painter: _RowPainter(_specs, _position),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SliverFillRemaining(
                hasScrollBody: false,
                child: ValueListenableBuilder<int>(
                  valueListenable: _shown,
                  builder: (context, index, _) => _details(_books[index]),
                ),
              ),
            ],
          ),
          Positioned(
            top: top + 4,
            left: 4,
            child: IconButton(
              tooltip: 'Back to the shelves',
              icon: const Icon(Icons.arrow_back),
              color: ivory,
              style: IconButton.styleFrom(
                backgroundColor: deep.withValues(alpha: .6),
              ),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _details(Book book) {
    final dots = _books.length;
    final here = _books.indexOf(book);
    final from = (here - 7).clamp(0, (dots - 15).clamp(0, dots));
    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 0, 28, 24),
      child: Column(
        children: [
          Text(
            book.name,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Spectral',
              fontSize: 28,
              fontWeight: FontWeight.w600,
              height: 1.2,
              color: ivory,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            book.date,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14, color: gold),
          ),
          const SizedBox(height: 10),
          Text(
            book.intro,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15, height: 1.4, color: mist),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = from; i < (from + 15).clamp(0, dots); i++)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: Container(
                    width: i == here ? 7 : 4.5,
                    height: i == here ? 7 : 4.5,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i == here ? gold : const Color(0xff3c497e),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            icon: const Icon(Icons.auto_stories),
            label: const Text('Take it down'),
            onPressed: () => _take(here),
          ),
        ],
      ),
    );
  }
}
