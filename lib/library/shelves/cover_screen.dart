/// A book taken from its shelf: it comes forward, turns to show its cover and
/// settles in the lamplight, with what to know about it below.
library;

import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../data/bible_repository.dart';
import '../../data/user_data.dart';
import '../book_details.dart';
import 'scene.dart';
import 'shelf_room.dart';

/// Takes [shelved] down from where it stands, [from] on the screen, and shows
/// its cover. Returns the passage chosen to read, if one was.
Future<Passage?> takeDown(
  BuildContext context, {
  required Shelved shelved,
  required Rect from,
  required UserData userData,
}) {
  return Navigator.of(context).push<Passage>(
    PageRouteBuilder<Passage>(
      opaque: false,
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
      pageBuilder: (_, _, _) =>
          BookCoverScreen(shelved: shelved, from: from, userData: userData),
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
    required this.userData,
  });

  final Shelved shelved;

  /// Where the spine stood on the screen.
  final Rect from;
  final UserData userData;

  @override
  State<BookCoverScreen> createState() => _BookCoverScreenState();
}

class _BookCoverScreenState extends State<BookCoverScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _move = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );
  bool _started = false;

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
    super.dispose();
  }

  /// Puts the book back where it stood, and then closes.
  Future<void> _close() async {
    if (_leaving) return;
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
                    alpha: .97 * _ease(_span(_move.value, 0, .35)),
                  ),
                ),
              ),
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onHorizontalDragUpdate: (drag) => setState(() {
                    _turn = (_turn + drag.delta.dx * .012).clamp(-.9, 1.2);
                  }),
                  child: Semantics(
                    label: '${_book.name}, closed',
                    image: true,
                    child: AnimatedBuilder(
                      animation: _move,
                      builder: (context, _) => CustomPaint(
                        painter: _FlyingBook(
                          spec: spec,
                          from: widget.from,
                          centre: centre,
                          rest: rest,
                          turn: _turn,
                          t: _move.value,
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
                  animation: _move,
                  builder: (context, child) => Opacity(
                    opacity: _ease(_span(_move.value, .72, 1)),
                    child: child,
                  ),
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: FilledButton.icon(
                              icon: const Icon(Icons.menu_book),
                              label: Text('Read ${_book.name}'),
                              onPressed: () => _read(1),
                            ),
                          ),
                        ),
                        BookDetails(
                          book: _book,
                          userData: widget.userData,
                          onChapter: _read,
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
  });

  final Spec spec;
  final Rect from;
  final Offset centre;
  final double rest;
  final double turn;
  final double t;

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
    final pose = Pose(
      ui.lerpDouble(from.center.dx, centre.dx, fly)!,
      ui.lerpDouble(from.center.dy, centre.dy, fly)!,
      ui.lerpDouble(-spec.w / 2 + out * (spec.w + 10), 0, fly)!,
      yaw: ui.lerpDouble(1.5707963, restingYaw + turn, fly)!,
      scale: ui.lerpDouble(1, rest, fly)!,
    );
    drawBook(c, stage, spec, pose);
  }

  @override
  bool shouldRepaint(_FlyingBook old) => old.t != t || old.turn != turn;
}
