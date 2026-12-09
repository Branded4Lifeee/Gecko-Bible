import 'dart:math';

import 'package:flutter/material.dart';

/// Lays the faint grain of weathered boards over everything in the woodsy
/// look. It is drawn once and never moves, and it takes no touches, so it
/// costs nothing while reading.
class WoodGrain extends StatelessWidget {
  const WoodGrain({super.key, required this.on, required this.child});

  /// Whether the grain is shown; it is only for the woodsy look.
  final bool on;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!on) return child;
    return Stack(
      fit: StackFit.passthrough,
      children: [
        child,
        const Positioned.fill(
          child: IgnorePointer(
            child: ExcludeSemantics(
              child: RepaintBoundary(
                child: CustomPaint(painter: GrainPainter()),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Grain lines running across the page with a few knots, always the same.
class GrainPainter extends CustomPainter {
  const GrainPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final random = Random(1857);
    final dark = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final warm = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    var y = -6.0;
    while (y < size.height + 12) {
      y += 5 + random.nextDouble() * 13;
      final wave = 1.5 + random.nextDouble() * 5;
      final length = 90 + random.nextDouble() * 140;
      final phase = random.nextDouble() * pi * 2;
      final lean = (random.nextDouble() - 0.5) * 14;
      final path = Path();
      for (var x = 0.0; x <= size.width + 8; x += 8) {
        final at = Offset(
          x,
          y + sin(x / length * pi * 2 + phase) * wave + x / size.width * lean,
        );
        x == 0 ? path.moveTo(at.dx, at.dy) : path.lineTo(at.dx, at.dy);
      }
      // Mostly dark streaks, now and then a pale one where the board is worn.
      final pale = random.nextDouble() < 0.22;
      final paint = pale ? warm : dark
        ..strokeWidth = pale
            ? 0.6 + random.nextDouble() * 1.4
            : 0.5 + random.nextDouble() * 2.2
        ..color = pale
            ? const Color(0xFFD9A066).withValues(alpha: 0.025)
            : Colors.black.withValues(
                alpha: 0.035 + random.nextDouble() * 0.04,
              );
      canvas.drawPath(path, paint);
    }
    // A few knots, as rings that thin out.
    final rings = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;
    for (var knot = 0; knot < max(2, size.height ~/ 380); knot++) {
      final centre = Offset(
        size.width * (0.12 + random.nextDouble() * 0.76),
        size.height * (0.1 + random.nextDouble() * 0.8),
      );
      for (var ring = 1; ring <= 5; ring++) {
        rings.color = Colors.black.withValues(alpha: 0.075 - ring * 0.01);
        canvas.drawOval(
          Rect.fromCenter(
            center: centre,
            width: 14.0 * ring + 6,
            height: 6.0 * ring + 3,
          ),
          rings,
        );
      }
    }
  }

  @override
  bool shouldRepaint(GrainPainter old) => false;
}
