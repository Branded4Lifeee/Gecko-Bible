/// The Library as a room of shelves: every book standing with its spine out,
/// in the leather of its section. Touch one to take it down.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';

import '../../data/bible_repository.dart';
import '../../data/sections.dart';
import 'scene.dart';

/// How tall a shelf is on the screen: the books, the board and its shadow.
const shelfHeight = 240.0;

/// Where the front of a board sits in a row, and the board's thickness.
const _boardAt = 200.0;
const _boardThick = 20.0;
const _side = 18.0;

/// One book as it stands on a shelf.
class Shelved {
  const Shelved(this.spec, this.left);

  final Spec spec;

  /// The left edge of the spine, in the row.
  final double left;

  Book get book => spec.book;
  double get width => spec.t;
  double get height => spec.h;

  Rect get spine => Rect.fromLTWH(left, _boardAt - height, width, height);
}

/// A shelf, with the books on it.
class Shelf {
  const Shelf(this.section, this.books);

  final String section;
  final List<Shelved> books;

  /// "Genesis to Deuteronomy", or the one name when there is only one book.
  String get label => books.length == 1
      ? books.first.book.name
      : '${books.first.book.name} to ${books.last.book.name}';
}

/// What goes in the list of the room: the heading of a section, or a shelf.
sealed class RoomItem {
  const RoomItem();
}

class SectionHeading extends RoomItem {
  const SectionHeading(this.section);
  final String section;
}

class ShelfRow extends RoomItem {
  const ShelfRow(this.shelf);
  final Shelf shelf;
}

/// How thick a book's spine is: more chapters, a thicker book.
double thickness(Book book) => (19 + book.chapters * .5).clamp(23.0, 40.0);

/// Sets [books] on shelves that are [width] across, a section at a time and
/// in order, starting a new shelf when one is full.
List<RoomItem> arrange(List<Book> books, double width) {
  final items = <RoomItem>[];
  final sections = <String>[];
  for (final book in books) {
    if (!sections.contains(book.section)) sections.add(book.section);
  }
  for (final section in sections) {
    items.add(SectionHeading(section));
    var row = <Shelved>[];
    var x = _side;
    void close() {
      if (row.isNotEmpty) items.add(ShelfRow(Shelf(section, row)));
      row = [];
      x = _side;
    }

    for (final book in books.where((b) => b.section == section)) {
      final t = thickness(book);
      if (row.isNotEmpty && x + t > width - _side) close();
      final h = 156 + math.Random(book.id * 31).nextInt(30).toDouble();
      row.add(Shelved(Spec(book, leather(book), 120, h, t), x));
      x += t + 1.2;
    }
    close();
  }
  return items;
}

/// The panelled wall behind the shelves, in stripes of lapis.
void paintWall(Canvas c, Size size) {
  c.drawRect(Offset.zero & size, Paint()..color = deep);
  for (var x = 0.0; x < size.width; x += 65) {
    c.drawRect(
      Rect.fromLTWH(x, 0, 65, size.height),
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(x, 0),
          Offset(x + 65, 0),
          const [Color(0xff080d22), Color(0xff0d1532), Color(0xff080d22)],
          const [0, .5, 1],
        ),
    );
  }
}

class _WallPainter extends CustomPainter {
  const _WallPainter();

  @override
  void paint(Canvas c, Size size) => paintWall(c, size);

  @override
  bool shouldRepaint(_WallPainter old) => false;
}

/// The wall and the board of one shelf, and its books. It repaints only when
/// what stands on it changes.
class _ShelfPainter extends CustomPainter {
  _ShelfPainter(this.shelf, this.taken, [this.canon]);

  final Shelf shelf;

  /// A book that has been taken down, so its place is empty.
  final int? taken;

  /// When there is one, the books outside this tradition stand in shadow.
  final Canon? canon;

  @override
  void paint(Canvas c, Size size) {
    final stage = Stage(size, eye: Offset(size.width / 2, _boardAt - 230));
    paintWall(c, size);
    // The top of the board, running back to the wall.
    face(
      c,
      stage,
      [
        P3(6, _boardAt, -132),
        P3(size.width - 6, _boardAt, -132),
        P3(size.width - 6, _boardAt, 4),
        P3(6, _boardAt, 4),
      ],
      Size(size.width - 12, 136),
      (c, s) => c.drawRect(
        Offset.zero & s,
        Paint()
          ..shader = ui.Gradient.linear(
            Offset.zero,
            Offset(0, s.height),
            const [Color(0xff04060f), Color(0xff1a2450)],
          ),
      ),
      shading: 0,
    );
    // Those at the edges first, so that the ones near the middle overlap them.
    final middle = size.width / 2;
    final order = [...shelf.books]
      ..sort(
        (a, b) => (b.spine.center.dx - middle).abs().compareTo(
          (a.spine.center.dx - middle).abs(),
        ),
      );
    for (final each in order) {
      if (each.book.id == taken) continue;
      c.drawOval(
        Rect.fromCenter(
          center: Offset(each.spine.center.dx, _boardAt + 1),
          width: each.width * 1.5,
          height: 9,
        ),
        Paint()
          ..color = const Color(0xaa000000)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
      final shaded = canon != null && !each.book.inCanon(canon!);
      if (shaded) {
        // Only the book itself is darkened, and not what is behind it.
        c.saveLayer(
          each.spine.inflate(40),
          Paint()
            ..colorFilter = ColorFilter.mode(
              deep.withValues(alpha: .68),
              BlendMode.srcATop,
            ),
        );
      }
      drawBook(
        c,
        stage,
        each.spec,
        Pose(
          each.spine.center.dx,
          each.spine.center.dy,
          -each.spec.w / 2,
          yaw: math.pi / 2,
        ),
      );
      if (shaded) c.restore();
    }
    final front = Rect.fromLTWH(4, _boardAt, size.width - 8, _boardThick);
    c.drawRect(
      front.translate(0, 12),
      Paint()
        ..color = const Color(0xcc000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );
    c.drawRect(
      front,
      Paint()
        ..shader = ui.Gradient.linear(
          front.topCenter,
          front.bottomCenter,
          const [Color(0xff2b3870), Color(0xff121a3d)],
        ),
    );
    c.drawRect(Rect.fromLTWH(4, _boardAt, size.width - 8, 1.4), gilt(front));
    c.drawRect(
      Rect.fromLTWH(4, _boardAt + _boardThick - 1, size.width - 8, .8),
      Paint()..color = const Color(0x66e2b65c),
    );
    centred(
      c,
      words(
        shelf.label,
        size: 11.5,
        paint: gilt(front),
        weight: FontWeight.w600,
        spacing: 1.2,
        maxWidth: size.width - 40,
      ),
      Offset(size.width / 2, _boardAt + _boardThick / 2 + .5),
    );
  }

  @override
  bool shouldRepaint(_ShelfPainter old) =>
      old.shelf != shelf || old.taken != taken || old.canon != canon;
}

/// What lies over the books: a thin gold line up the spine for how much of it
/// has been read, and what a screen reader finds. The line fades with the book
/// when it falls outside the tradition that is chosen.
class _OverPainter extends CustomPainter {
  _OverPainter({
    required this.shelf,
    required this.taken,
    required this.fade,
    required this.was,
    required this.now,
    required this.read,
    required this.open,
  }) : super(repaint: fade);

  final Shelf shelf;
  final int? taken;
  final Animation<double> fade;
  final Canon? was;
  final Canon? now;

  /// For each book, the share of its chapters that have been read.
  final double Function(Book) read;
  final void Function(Shelved) open;

  static double shadow(Book book, Canon? canon) =>
      canon == null || book.inCanon(canon) ? 0 : 1;

  @override
  void paint(Canvas c, Size size) {
    for (final each in shelf.books) {
      if (each.book.id == taken) continue;
      final r = each.spine;
      final dark = ui.lerpDouble(
        shadow(each.book, was),
        shadow(each.book, now),
        fade.value,
      )!;
      final share = read(each.book);
      if (share > 0) {
        final line = Rect.fromLTWH(r.left + 2.5, r.top + 6, 2.4, r.height - 12);
        c.drawRect(line, Paint()..color = const Color(0x66000000));
        c.drawRect(
          Rect.fromLTRB(
            line.left,
            line.bottom - line.height * share.clamp(0.0, 1.0),
            line.right,
            line.bottom,
          ),
          Paint()..color = gold.withValues(alpha: 1 - dark * .65),
        );
      }
    }
  }

  @override
  SemanticsBuilderCallback get semanticsBuilder =>
      (size) => [
        for (final each in shelf.books)
          CustomPainterSemantics(
            key: ValueKey(each.book.id),
            rect: each.spine,
            properties: SemanticsProperties(
              label: each.book.name,
              textDirection: TextDirection.ltr,
              button: true,
              onTap: () => open(each),
            ),
          ),
      ];

  @override
  bool shouldRepaint(_OverPainter old) =>
      old.shelf != shelf ||
      old.taken != taken ||
      old.was != was ||
      old.now != now;

  @override
  bool shouldRebuildSemantics(_OverPainter old) => old.shelf != shelf;
}

/// The room, as slivers to go in a scroll view. Books outside the chosen
/// tradition are shaded; the progress of each is a gold line up its spine.
class ShelfRoom extends StatefulWidget {
  const ShelfRoom({
    super.key,
    required this.repository,
    required this.canon,
    required this.read,
    required this.onOpen,
    required this.onBrowse,
    this.taken,
  });

  final BibleRepository repository;
  final Canon? canon;

  /// The share of a book's chapters that have been read, 0 to 1.
  final double Function(Book) read;

  /// A book was touched: its place on the screen, for the cover to rise from.
  final void Function(Shelved shelved, Rect onScreen) onOpen;

  /// The covers of a section were asked for as a row to swipe through.
  final ValueChanged<String> onBrowse;

  /// The book that is out of its place, if one is.
  final int? taken;

  @override
  State<ShelfRoom> createState() => _ShelfRoomState();
}

class _ShelfRoomState extends State<ShelfRoom>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fade = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 380),
    value: 1,
  );
  Canon? _was;
  double _width = 0;

  @override
  void initState() {
    super.initState();
    _fade.addStatusListener((status) {
      // Once it has faded, the old shading is no longer needed.
      if (status == AnimationStatus.completed && _was != null && mounted) {
        setState(() => _was = null);
      }
    });
  }

  List<RoomItem> _items = const [];

  @override
  void didUpdateWidget(ShelfRoom old) {
    super.didUpdateWidget(old);
    if (old.canon != widget.canon) {
      if (MediaQuery.disableAnimationsOf(context)) {
        _was = null;
        _fade.value = 1;
      } else {
        _was = old.canon;
        _fade.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.crossAxisExtent;
        if (width != _width) {
          _width = width;
          _items = arrange(widget.repository.books, width);
        }
        return SliverList.builder(
          itemCount: _items.length + 1,
          itemBuilder: (context, index) => index == 0
              ? _hint()
              : switch (_items[index - 1]) {
                  SectionHeading(:final section) => _heading(context, section),
                  ShelfRow(:final shelf) => _row(shelf),
                },
        );
      },
    );
  }

  Widget _hint() {
    return const CustomPaint(
      painter: _WallPainter(),
      child: Padding(
        padding: EdgeInsets.fromLTRB(22, 18, 22, 0),
        child: Text(
          'Touch a book to take it down',
          style: TextStyle(fontSize: 14.5, color: mist),
        ),
      ),
    );
  }

  Widget _heading(BuildContext context, String section) {
    return CustomPaint(
      painter: const _WallPainter(),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 26, 22, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      section,
                      style: const TextStyle(
                        fontFamily: 'Spectral',
                        fontSize: 27,
                        height: 1.15,
                        color: ivory,
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Browse the covers of $section',
                  icon: const Icon(Icons.view_carousel_outlined),
                  color: mist,
                  onPressed: () => widget.onBrowse(section),
                ),
              ],
            ),
            if (sectionNotes[section] case final note?)
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text(
                  note,
                  style: const TextStyle(
                    fontSize: 13.5,
                    height: 1.35,
                    color: mist,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// The shelf drawn once, with the books outside [canon] in shadow.
  Widget _layer(Shelf shelf, Canon? canon) => RepaintBoundary(
    child: CustomPaint(painter: _ShelfPainter(shelf, widget.taken, canon)),
  );

  Widget _row(Shelf shelf) {
    return SizedBox(
      height: shelfHeight,
      child: LayoutBuilder(
        builder: (context, _) => GestureDetector(
          key: ValueKey('shelf ${shelf.label}'),
          behavior: HitTestBehavior.opaque,
          // Each book speaks for itself, below.
          excludeFromSemantics: true,
          onTapUp: (details) {
            final at = details.localPosition;
            for (final each in shelf.books) {
              if (each.spine.inflate(1).contains(at) &&
                  each.book.id != widget.taken) {
                _open(context, each);
                return;
              }
            }
          },
          child: Stack(
            fit: StackFit.expand,
            children: [
              _layer(shelf, null),
              if (_was != null)
                FadeTransition(
                  opacity: ReverseAnimation(_fade),
                  child: _layer(shelf, _was),
                ),
              if (widget.canon != null)
                FadeTransition(
                  opacity: _fade,
                  child: _layer(shelf, widget.canon),
                ),
              CustomPaint(
                painter: _OverPainter(
                  shelf: shelf,
                  taken: widget.taken,
                  fade: _fade,
                  was: _was,
                  now: widget.canon,
                  read: widget.read,
                  open: (each) => _open(context, each),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _open(BuildContext context, Shelved each) {
    HapticFeedback.selectionClick();
    final box = context.findRenderObject()! as RenderBox;
    final origin = box.localToGlobal(Offset.zero);
    widget.onOpen(each, each.spine.shift(origin));
  }
}
