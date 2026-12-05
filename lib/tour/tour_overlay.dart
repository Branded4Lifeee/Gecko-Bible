import 'dart:async';
import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../ui/backdrop.dart';
import 'tour_steps.dart';
import 'tour_target.dart';

/// Dims the app around the part being explained and says what it is for. The
/// highlighted part stays the real thing, so it can be tried.
class TourOverlay extends StatefulWidget {
  const TourOverlay({
    super.key,
    required this.steps,
    required this.index,
    required this.registry,
    required this.onNext,
    required this.onBack,
    required this.onEnd,
  });

  final List<TourStep> steps;
  final int index;
  final TourRegistry registry;
  final VoidCallback onNext;
  final VoidCallback onBack;
  final VoidCallback onEnd;

  @override
  State<TourOverlay> createState() => _TourOverlayState();
}

class _TourOverlayState extends State<TourOverlay>
    with SingleTickerProviderStateMixin {
  /// Long enough for the app to answer a tap before the tour moves on.
  static const _answer = Duration(milliseconds: 450);

  late final pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  /// The part to light up, once it has been found on screen.
  Rect? hole;

  Timer? moveOn;
  int? pointer;
  var downAt = Offset.zero;
  VelocityTracker? speed;

  TourStep get step => widget.steps[widget.index];

  @override
  void initState() {
    super.initState();
    GestureBinding.instance.pointerRouter.addGlobalRoute(_watch);
    SchedulerBinding.instance.addPostFrameCallback(_measure);
    _pulseIfAsked();
  }

  @override
  void didUpdateWidget(TourOverlay old) {
    super.didUpdateWidget(old);
    if (old.index == widget.index) return;
    moveOn?.cancel();
    moveOn = null;
    pointer = null;
    hole = null;
    _pulseIfAsked();
  }

  @override
  void dispose() {
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_watch);
    moveOn?.cancel();
    pulse.dispose();
    super.dispose();
  }

  bool get _asksForTouch =>
      step.action == TourAction.tap || step.action == TourAction.swipe;

  void _pulseIfAsked() {
    // The moving ring stops with the other motion, as in tests.
    if (_asksForTouch && Backdrop.animate) {
      pulse.repeat();
    } else {
      pulse.reset();
    }
  }

  /// Looks again after every frame, since the part may scroll or slide in. It
  /// asks for no frames of its own.
  void _measure(Duration _) {
    if (!mounted) return;
    // Hold still once the thing is done, while the app answers: the part
    // tapped may be gone already.
    if (moveOn == null) {
      final found = _find();
      if (found != hole) setState(() => hole = found);
    }
    SchedulerBinding.instance.addPostFrameCallback(_measure);
  }

  Rect? _find() {
    final id = step.target;
    if (id == null) return null;
    final target = widget.registry[id]?.findRenderObject();
    final here = context.findRenderObject();
    if (target is! RenderBox || !target.attached || !target.hasSize) {
      return null;
    }
    if (here is! RenderBox || !here.hasSize) return null;
    final corner = here.globalToLocal(target.localToGlobal(Offset.zero));
    var seen = (corner & target.size)
        .inflate(4)
        .intersect(Offset.zero & here.size);
    // The page runs on beneath the bar at the foot; stop the light above it.
    final bar = widget.registry['navbar']?.findRenderObject();
    if (!id.startsWith('nav-') && bar is RenderBox && bar.hasSize) {
      final top = here.globalToLocal(bar.localToGlobal(Offset.zero)).dy;
      seen = Rect.fromLTRB(
        seen.left,
        seen.top,
        seen.right,
        min(seen.bottom, top),
      );
    }
    return seen.width > 8 && seen.height > 8 ? seen : null;
  }

  /// Notices the reader doing what was asked, without getting in the way.
  void _watch(PointerEvent event) {
    final area = hole;
    if (!mounted || !_asksForTouch || area == null || moveOn != null) return;
    // Not while another page or panel is over this one.
    if (ModalRoute.of(context)?.isCurrent == false) return;
    final here = context.findRenderObject() as RenderBox;
    final at = here.globalToLocal(event.position);
    if (event is PointerDownEvent) {
      if (!area.contains(at)) return;
      pointer = event.pointer;
      downAt = at;
      speed = VelocityTracker.withKind(event.kind)
        ..addPosition(event.timeStamp, event.position);
    } else if (event.pointer != pointer) {
      return;
    } else if (event is PointerMoveEvent) {
      speed?.addPosition(event.timeStamp, event.position);
    } else if (event is PointerCancelEvent) {
      pointer = null;
    } else if (event is PointerUpEvent) {
      pointer = null;
      final moved = at - downAt;
      final done = step.action == TourAction.tap
          ? moved.distance < kTouchSlop
          // The same flick that turns a chapter.
          : moved.dx.abs() > 40 &&
                moved.dx.abs() > moved.dy.abs() &&
                (speed?.getVelocity().pixelsPerSecond.dx.abs() ?? 0) >= 300;
      if (done) moveOn = Timer(_answer, widget.onNext);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final area = hole;
        final open = step.action != TourAction.look && area != null;
        return Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: pulse,
                  builder: (context, _) => CustomPaint(
                    painter: _Spotlight(
                      area,
                      scheme.primary,
                      _asksForTouch ? pulse.value : 0,
                    ),
                  ),
                ),
              ),
            ),
            // Everything but the lit part is out of reach.
            if (!open)
              const Positioned.fill(child: _Barrier())
            else ...[
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: area.top,
                child: const _Barrier(),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: area.bottom,
                bottom: 0,
                child: const _Barrier(),
              ),
              Positioned(
                left: 0,
                width: area.left,
                top: area.top,
                height: area.height,
                child: const _Barrier(),
              ),
              Positioned(
                left: area.right,
                right: 0,
                top: area.top,
                height: area.height,
                child: const _Barrier(),
              ),
            ],
            _place(context, area),
          ],
        );
      },
    );
  }

  /// Puts the words wherever there is most room beside the lit part.
  Widget _place(BuildContext context, Rect? area) {
    final padding = MediaQuery.paddingOf(context);
    return Positioned.fill(
      child: CustomSingleChildLayout(
        delegate: _Placement(
          area,
          top: padding.top,
          // The keyboard may be up if the reader tried a text box.
          bottom: max(padding.bottom, MediaQuery.viewInsetsOf(context).bottom),
        ),
        child: _card(context),
      ),
    );
  }

  Widget _card(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final first = widget.index == 0;
    final last = widget.index == widget.steps.length - 1;
    return Material(
      key: const ValueKey('tour-card'),
      color: scheme.surfaceContainerHigh,
      elevation: 12,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: scheme.primary.withValues(alpha: 0.6)),
      ),
      child: Semantics(
        liveRegion: true,
        container: true,
        // The words scroll if they must; the buttons are always in sight.
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 18, 12, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            step.title,
                            style: const TextStyle(
                              fontFamily: 'Spectral',
                              fontSize: 21,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (!first && !last)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
                            child: Text(
                              '${widget.index} of ${widget.steps.length - 2}',
                              style: theme.textTheme.bodySmall,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Text(
                        step.body,
                        style: const TextStyle(fontSize: 15, height: 1.4),
                      ),
                    ),
                    if (step.hint case final hint?) ...[
                      const SizedBox(height: 8),
                      Text(
                        hint,
                        style: TextStyle(
                          color: scheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 12, 10),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (last)
                    const SizedBox.shrink()
                  else
                    TextButton(
                      onPressed: widget.onEnd,
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        foregroundColor: scheme.onSurfaceVariant,
                      ),
                      child: Text(first ? 'Skip' : 'End tour'),
                    ),
                  Wrap(
                    spacing: 4,
                    children: [
                      if (!first && !last)
                        TextButton(
                          onPressed: widget.onBack,
                          child: const Text('Back'),
                        ),
                      // Quieter where the reader is asked to do it themselves.
                      if (_asksForTouch)
                        TextButton(
                          onPressed: widget.onNext,
                          child: const Text('Next'),
                        )
                      else
                        FilledButton(
                          onPressed: last ? widget.onEnd : widget.onNext,
                          child: Text(
                            first
                                ? 'Start the tour'
                                : last
                                ? 'Done'
                                : 'Next',
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Beside the lit part where there is room, over the far end of it where not.
class _Placement extends SingleChildLayoutDelegate {
  _Placement(this.hole, {required this.top, required this.bottom});

  final Rect? hole;

  /// What the phone keeps for itself at each end.
  final double top;
  final double bottom;

  static const _gap = 14.0;
  static const _edge = 12.0;

  /// The least height worth squeezing into.
  static const _least = 230.0;

  /// The height free under and over the lit part.
  (double, double) _room(Size size, Rect area) => (
    size.height - bottom - _edge - area.bottom - _gap,
    area.top - _gap - top - _edge,
  );

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final width = min(constraints.maxWidth - 32, 520.0);
    var height = constraints.maxHeight - top - bottom - 2 * _edge;
    if (hole case final area?) {
      final (under, over) = _room(constraints.biggest, area);
      if (max(under, over) >= _least) height = max(under, over);
    }
    return BoxConstraints(
      minWidth: width,
      maxWidth: width,
      maxHeight: max(0, height),
    );
  }

  @override
  Offset getPositionForChild(Size size, Size card) {
    final across = (size.width - card.width) / 2;
    final area = hole;
    if (area == null) return Offset(across, (size.height - card.height) / 2);
    final (under, over) = _room(size, area);
    if (max(under, over) >= _least) {
      return Offset(
        across,
        under >= over ? area.bottom + _gap : area.top - _gap - card.height,
      );
    }
    return Offset(
      across,
      area.center.dy < size.height / 2
          ? size.height - bottom - _edge - card.height
          : top + _edge,
    );
  }

  @override
  bool shouldRelayout(_Placement old) =>
      old.hole != hole || old.top != top || old.bottom != bottom;
}

/// Takes touches so that they go no further.
class _Barrier extends StatelessWidget {
  const _Barrier();

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    excludeFromSemantics: true,
    onTap: () {},
  );
}

class _Spotlight extends CustomPainter {
  _Spotlight(this.hole, this.color, this.pulse);

  final Rect? hole;
  final Color color;

  /// From 0 to 1, over and over, where a touch is asked for.
  final double pulse;

  @override
  void paint(Canvas canvas, Size size) {
    final shade = Paint()..color = const Color(0xC4050816);
    final area = hole;
    if (area == null) {
      canvas.drawRect(Offset.zero & size, shade);
      return;
    }
    final lit = RRect.fromRectAndRadius(area, const Radius.circular(18));
    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        Path()..addRect(Offset.zero & size),
        Path()..addRRect(lit),
      ),
      shade,
    );
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = color;
    canvas.drawRRect(lit, ring);
    if (pulse > 0) {
      canvas.drawRRect(
        lit.inflate(12 * pulse),
        ring..color = color.withValues(alpha: 1 - pulse),
      );
    }
  }

  @override
  bool shouldRepaint(_Spotlight old) =>
      old.hole != hole || old.pulse != pulse || old.color != color;
}
