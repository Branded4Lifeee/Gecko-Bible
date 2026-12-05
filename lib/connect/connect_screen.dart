import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/bible_repository.dart';
import '../tour/tour_target.dart';
import '../ui/backdrop.dart';

/// A verse with its strongest cross-references around it. Choosing one moves
/// there, leaving a trail to walk back along.
class ConnectScreen extends StatefulWidget {
  const ConnectScreen({
    super.key,
    required this.repository,
    required this.start,
    required this.onGo,
  });

  final BibleRepository repository;
  final Passage start;
  final ValueChanged<Passage> onGo;

  @override
  State<ConnectScreen> createState() => _ConnectScreenState();
}

class _ConnectScreenState extends State<ConnectScreen> {
  static const _count = 7;

  late final trail = [widget.start];

  String _label(Passage p) =>
      '${widget.repository.book(p.book).name} ${p.chapter}:${p.verse}';

  void _travel(Passage to) {
    HapticFeedback.lightImpact();
    setState(() => trail.add(to));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final here = trail.last;
    final links = widget.repository.crossReferences(here, limit: _count);
    return Backdrop(
      child: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            MediaQuery.paddingOf(context).bottom + 20,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Connect',
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontFamily: 'Spectral',
                      ),
                    ),
                  ),
                  if (trail.length > 1)
                    TextButton.icon(
                      icon: const Icon(Icons.undo),
                      label: Text(_label(trail[trail.length - 2])),
                      onPressed: () => setState(trail.removeLast),
                    ),
                ],
              ),
              TourTarget(
                id: 'web',
                child: links.isEmpty
                    ? const Padding(
                        padding: EdgeInsets.symmetric(vertical: 32),
                        child: Text(
                          'No cross-references for this verse yet. Open a verse '
                          'in the Old or New Testament, then come back.',
                        ),
                      )
                    : AspectRatio(aspectRatio: 0.92, child: _map(here, links)),
              ),
              const SizedBox(height: 8),
              Text(
                _label(here),
                style: TextStyle(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                child: Text(
                  widget.repository.verseText(here),
                  key: ValueKey(_label(here)),
                  style: const TextStyle(
                    fontFamily: 'Spectral',
                    fontSize: 20,
                    height: 1.5,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => widget.onGo(here),
                child: const Text('Read in context'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _map(Passage here, List<CrossReference> links) {
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, box) {
        final size = box.biggest;
        final centre = size.center(Offset.zero);
        final points = [
          for (var i = 0; i < links.length; i++)
            centre +
                Offset(
                  cos(2 * pi * i / links.length - pi / 2) * size.width * 0.36,
                  sin(2 * pi * i / links.length - pi / 2) * size.height * 0.40,
                ),
        ];
        return TweenAnimationBuilder<double>(
          key: ValueKey(_label(here)),
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 700),
          curve: Curves.easeOutCubic,
          builder: (context, t, _) => Stack(
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _Threads(centre, points, t, scheme.primary),
                ),
              ),
              _node(centre, _label(here), 128, null, filled: true),
              for (final (i, link) in links.indexed)
                _node(
                  Offset.lerp(centre, points[i], t)!,
                  link.label,
                  92,
                  () => _travel(link.target),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _node(
    Offset at,
    String label,
    double width,
    VoidCallback? onTap, {
    bool filled = false,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final height = filled ? 76.0 : 52.0;
    return Positioned(
      left: at.dx - width / 2,
      top: at.dy - height / 2,
      width: width,
      height: height,
      child: Material(
        color: filled ? scheme.primary : scheme.surfaceContainerHigh,
        elevation: filled ? 16 : 4,
        shadowColor: filled ? scheme.primary : Colors.black,
        shape: StadiumBorder(
          side: BorderSide(color: scheme.primary.withValues(alpha: 0.5)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                style: TextStyle(
                  fontFamily: 'Spectral',
                  fontSize: filled ? 16 : 12,
                  color: filled ? scheme.onPrimary : scheme.onSurface,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Curved lines from the centre, drawn out as [progress] rises.
class _Threads extends CustomPainter {
  _Threads(this.centre, this.points, this.progress, this.color);

  final Offset centre;
  final List<Offset> points;
  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    for (final (i, point) in points.indexed) {
      final middle = (centre + point) / 2;
      final away = point - centre;
      final bend = middle + Offset(-away.dy, away.dx) * 0.18;
      final path = Path()
        ..moveTo(centre.dx, centre.dy)
        ..quadraticBezierTo(bend.dx, bend.dy, point.dx, point.dy);
      final metric = path.computeMetrics().firstOrNull;
      if (metric == null) continue;
      // Earlier links are stronger, so they are drawn brighter.
      final strength = 1 - i / (points.length + 2);
      canvas.drawPath(
        metric.extractPath(0, metric.length * progress),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1 + 1.5 * strength
          ..color = color.withValues(alpha: 0.25 + 0.6 * strength),
      );
    }
  }

  @override
  bool shouldRepaint(_Threads old) =>
      old.progress != progress || old.centre != centre || old.color != color;
}
