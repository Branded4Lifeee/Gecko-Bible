/// A book taken from its shelf: it comes forward, turns to show its cover and
/// settles in the lamplight, with what to know about it below.
library;

import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../data/bible_repository.dart';
import '../../data/user_data.dart';
import '../book_details.dart';
import 'open_book.dart';
import 'page.dart';
import 'scene.dart';
import 'shelf_room.dart';

/// Takes [shelved] down from where it stands, [from] on the screen, and shows
/// its cover. Returns the passage chosen to read, if one was.
Future<Passage?> takeDown(
  BuildContext context, {
  required Shelved shelved,
  required Rect from,
  required BibleRepository repository,
  required UserData userData,
}) {
  return Navigator.of(context).push<Passage>(
    PageRouteBuilder<Passage>(
      opaque: false,
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
      pageBuilder: (_, _, _) => BookCoverScreen(
        shelved: shelved,
        from: from,
        repository: repository,
        userData: userData,
      ),
    ),
  );
}

double _ease(double t) {
  final x = t.clamp(0.0, 1.0);
  return x * x * (3 - 2 * x);
}

double _span(double t, double from, double to) =>
    ((t - from) / (to - from)).clamp(0.0, 1.0);

/// How the cover rests, a little turned so that the spine shows.
const restingYaw = .35;

class BookCoverScreen extends StatefulWidget {
  const BookCoverScreen({
    super.key,
    required this.shelved,
    required this.from,
    required this.repository,
    required this.userData,
  });

  final Shelved shelved;

  /// Where the spine stood on the screen.
  final Rect from;
  final BibleRepository repository;
  final UserData userData;

  @override
  State<BookCoverScreen> createState() => _BookCoverScreenState();
}

/// Where the book is: on its cover, opening, or open to its pages.
enum _Stage { cover, opening, reading }

class _BookCoverScreenState extends State<BookCoverScreen>
    with TickerProviderStateMixin {
  late final AnimationController _move = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );
  bool _started = false;

  /// The cover swinging open and the first page coming up to fill the screen.
  late final AnimationController _opening =
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 2400),
      )..addStatusListener((status) {
        if (!mounted) return;
        if (status == AnimationStatus.completed) {
          setState(() => _stage = _Stage.reading);
        } else if (status == AnimationStatus.dismissed) {
          setState(() => _stage = _Stage.cover);
        }
      });
  _Stage _stage = _Stage.cover;
  PageBook? _pages;

  /// The page when it fills the screen.
  Rect? _filled;

  /// How far a finger has turned the book from where it rests.
  double _turn = 0;
  bool _leaving = false;

  Book get _book => widget.shelved.book;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    // With animations turned off, the book is simply there.
    if (MediaQuery.disableAnimationsOf(context)) {
      _move.value = 1;
    } else {
      _move.forward();
    }
  }

  @override
  void dispose() {
    _move.dispose();
    _opening.dispose();
    super.dispose();
  }

  /// Opens the cover, and the book with it, to the first page.
  void _open() {
    if (_stage != _Stage.cover || _move.value < 1 || _leaving) return;
    final size = MediaQuery.sizeOf(context);
    final safe = MediaQuery.paddingOf(context);
    final filled = Rect.fromLTRB(
      14,
      safe.top + 56,
      size.width - 14,
      size.height - safe.bottom - 76,
    );
    final pages = PageBook(
      widget.repository,
      _book,
      height: filled.height / (filled.width / pageWidth),
    );
    // A book with nothing in it has no page to open to.
    if (!pages.has(0)) return;
    _filled = filled;
    _pages = pages;
    if (MediaQuery.disableAnimationsOf(context)) {
      _opening.value = 1;
      setState(() => _stage = _Stage.reading);
    } else {
      setState(() => _stage = _Stage.opening);
      _opening.forward();
    }
  }

  /// Closes the book if it is open; otherwise puts it back where it stood and
  /// leaves.
  Future<void> _close() async {
    if (_leaving) return;
    if (_stage != _Stage.cover) {
      if (_stage == _Stage.reading) setState(() => _stage = _Stage.opening);
      if (MediaQuery.disableAnimationsOf(context)) {
        _opening.value = 0;
      } else {
        await _opening.reverse();
      }
      return;
    }
    _leaving = true;
    if (!MediaQuery.disableAnimationsOf(context)) await _move.reverse();
    if (mounted) Navigator.of(context).pop();
  }

  void _read(int chapter) =>
      Navigator.of(context).pop(Passage(_book.id, chapter));

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    final room = base.copyWith(
      colorScheme: base.colorScheme.copyWith(
        brightness: Brightness.dark,
        primary: gold,
        onPrimary: deep,
        surface: deep,
        onSurface: ivory,
        onSurfaceVariant: mist,
        outlineVariant: const Color(0xff2a3566),
      ),
      textTheme: base.textTheme.apply(bodyColor: ivory, displayColor: ivory),
    );
    final top = MediaQuery.paddingOf(context).top;
    final spec = widget.shelved.spec;
    // The book at rest is about 300 high, whatever its own height.
    final rest = 300 / spec.h;
    final centre = Offset(MediaQuery.sizeOf(context).width / 2, top + 190);
    return Theme(
      data: room,
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _close();
        },
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: Stack(
            fit: StackFit.expand,
            children: [
              AnimatedBuilder(
                animation: _move,
                builder: (context, _) => ColoredBox(
                  color: deep.withValues(
                    alpha: _ease(_span(_move.value, 0, .35)),
                  ),
                ),
              ),
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: _open,
                  onHorizontalDragUpdate: (drag) {
                    if (_stage != _Stage.cover) return;
                    setState(() {
                      _turn = (_turn + drag.delta.dx * .012).clamp(-.9, 1.2);
                    });
                  },
                  child: Semantics(
                    label: '${_book.name}, closed',
                    image: true,
                    child: AnimatedBuilder(
                      animation: Listenable.merge([_move, _opening]),
                      builder: (context, _) => CustomPaint(
                        painter: _FlyingBook(
                          spec: spec,
                          from: widget.from,
                          centre: centre,
                          rest: rest,
                          turn: _turn,
                          t: _move.value,
                          opening: _opening.value,
                          first: _stage == _Stage.cover ? null : _pages?[0],
                          filled: _filled,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: top + 352,
                bottom: 0,
                child: AnimatedBuilder(
                  animation: Listenable.merge([_move, _opening]),
                  builder: (context, child) => IgnorePointer(
                    ignoring: _stage != _Stage.cover,
                    child: Opacity(
                      opacity:
                          _ease(_span(_move.value, .72, 1)) *
                          (1 - _ease(_span(_opening.value, 0, .15))),
                      child: child,
                    ),
                  ),
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
                          child: Wrap(
                            spacing: 10,
                            runSpacing: 8,
                            children: [
                              FilledButton.icon(
                                icon: const Icon(Icons.auto_stories),
                                label: const Text('Open the book'),
                                onPressed: _open,
                              ),
                              OutlinedButton.icon(
                                icon: const Icon(Icons.menu_book),
                                label: Text('Read ${_book.name}'),
                                onPressed: () => _read(1),
                              ),
                            ],
                          ),
                        ),
                        BookDetails(
                          book: _book,
                          repository: widget.repository,
                          userData: widget.userData,
                          onChapter: _read,
                          onGo: (passage) => Navigator.of(context).pop(passage),
                          padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                top: top + 4,
                left: 4,
                child: IconButton(
                  tooltip: 'Put it back',
                  icon: const Icon(Icons.close),
                  onPressed: _close,
                ),
              ),
              if (_stage == _Stage.reading && _pages != null)
                Positioned.fill(
                  child: OpenBook(
                    pages: _pages!,
                    top: _filled!.top,
                    bottom: MediaQuery.sizeOf(context).height - _filled!.bottom,
                    still: MediaQuery.disableAnimationsOf(context),
                    onClose: _close,
                    onRead: (passage) => Navigator.of(context).pop(passage),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The book on its way from the shelf to the middle of the screen.
class _FlyingBook extends CustomPainter {
  _FlyingBook({
    required this.spec,
    required this.from,
    required this.centre,
    required this.rest,
    required this.turn,
    required this.t,
    required this.opening,
    required this.first,
    required this.filled,
  });

  final Spec spec;
  final Rect from;
  final Offset centre;
  final double rest;
  final double turn;

  /// How far the book has come from its shelf, 0 to 1, and how far it has
  /// opened since.
  final double t;
  final double opening;

  /// The page the book opens to, and where it comes to rest on the screen.
  final BookPage? first;
  final Rect? filled;

  @override
  void paint(Canvas c, Size size) {
    final stage = Stage(size, eye: Offset(size.width / 2, centre.dy));
    final out = _ease(_span(t, 0, .3));
    final fly = _ease(_span(t, .25, 1));
    final glow = _ease(_span(t, .5, 1));
    if (glow > 0) {
      c.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = ui.Gradient.radial(centre, 330, [
            const Color(0x66f0a54a).withValues(alpha: .4 * glow),
            const Color(0x00000000),
          ]),
      );
    }
    // Opening: the book turns to face us, the cover swings, and the page
    // comes up to fill the screen.
    final front = _ease(_span(opening, 0, .15));
    final swing = _ease(_span(opening, .12, .52));
    final zoom = _ease(_span(opening, .5, .98));
    final pose = Pose(
      ui.lerpDouble(from.center.dx, centre.dx, fly)!,
      ui.lerpDouble(from.center.dy, centre.dy, fly)!,
      ui.lerpDouble(-spec.w / 2 + out * (spec.w + 10), 0, fly)!,
      yaw: ui.lerpDouble(
        ui.lerpDouble(1.5707963, restingYaw + turn, fly)!,
        0,
        front,
      )!,
      scale: ui.lerpDouble(1, rest, fly)!,
    );
    if (zoom < 1) drawBook(c, stage, spec, pose, open: swing);
    final page = first, fill = filled;
    if (zoom > 0 && page != null && fill != null) {
      final start = Rect.fromPoints(
        stage.project(pose.at(-spec.w / 2, -spec.h / 2 + 4, spec.t / 2 - 2)),
        stage.project(pose.at(spec.w / 2 - 4, spec.h / 2 - 4, spec.t / 2 - 2)),
      );
      c.drawRect(
        Offset.zero & size,
        Paint()..color = Color.fromRGBO(2, 3, 10, zoom),
      );
      paintPage(c, Rect.lerp(start, fill, zoom)!, page);
    }
  }

  @override
  bool shouldRepaint(_FlyingBook old) =>
      old.t != t ||
      old.turn != turn ||
      old.opening != opening ||
      old.first != first;
}
