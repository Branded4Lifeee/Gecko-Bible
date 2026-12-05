import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/bible_repository.dart';

/// Coasts, rivers and lakes, each line as longitude, latitude pairs.
typedef MapLines = Map<String, List<List<double>>>;

MapLines decodeMap(List<int> packed) {
  final data = jsonDecode(utf8.decode(gzip.decode(packed))) as Map;
  return {
    for (final MapEntry(:key, :value) in data.entries)
      key as String: [
        for (final line in value as List)
          [for (final number in line as List) (number as num).toDouble()],
      ],
  };
}

Future<MapLines>? _loaded;

/// The map's lines, read once.
Future<MapLines> loadMap() => _loaded ??= rootBundle
    .load('assets/map.json.gz')
    .then((data) => decodeMap(data.buffer.asUint8List()));

/// An offline map with one place marked among well-known towns.
class BibleMap extends StatelessWidget {
  const BibleMap({super.key, required this.name, required this.place});

  final String name;
  final Place place;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AspectRatio(
      aspectRatio: 1,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: ColoredBox(
          color: scheme.surfaceContainer,
          child: FutureBuilder(
            future: loadMap(),
            builder: (context, snapshot) => snapshot.data == null
                ? const SizedBox.expand()
                : InteractiveViewer(
                    maxScale: 8,
                    child: CustomPaint(
                      size: Size.infinite,
                      painter: _MapPainter(snapshot.data!, name, place, scheme),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class _MapPainter extends CustomPainter {
  const _MapPainter(this.lines, this.name, this.place, this.scheme);

  final MapLines lines;
  final String name;
  final Place place;
  final ColorScheme scheme;

  static const _landmarks = [
    ('Jerusalem', Place(31.78, 35.23)),
    ('Damascus', Place(33.51, 36.29)),
    ('Babylon', Place(32.54, 44.42)),
    ('Memphis', Place(29.85, 31.25)),
    ('Rome', Place(41.89, 12.49)),
    ('Athens', Place(37.98, 23.73)),
    ('Antioch', Place(36.20, 36.16)),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    // Wide enough to show the place and Jerusalem together.
    final far = [
      (place.latitude - 31.78).abs(),
      (place.longitude - 35.23).abs(),
    ].reduce((a, b) => a > b ? a : b);
    final span = (far * 2.4).clamp(5.0, 56.0);
    final scale = size.width / span;
    // Degrees of longitude are narrower than degrees of latitude here.
    Offset at(double latitude, double longitude) => Offset(
      size.width / 2 + (longitude - place.longitude) * scale * 0.85,
      size.height / 2 - (latitude - place.latitude) * scale,
    );
    for (final (layer, color, width) in [
      ('coast', scheme.onSurfaceVariant, 1.2),
      ('lake', scheme.tertiary, 1.2),
      ('river', scheme.tertiary.withValues(alpha: 0.6), 0.9),
    ]) {
      final paint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = width;
      for (final line in lines[layer] ?? const <List<double>>[]) {
        final path = Path();
        for (var i = 0; i < line.length; i += 2) {
          final point = at(line[i + 1], line[i]);
          i == 0
              ? path.moveTo(point.dx, point.dy)
              : path.lineTo(point.dx, point.dy);
        }
        canvas.drawPath(path, paint);
      }
    }
    void mark(String label, Offset point, Color color, double radius) {
      canvas.drawCircle(point, radius, Paint()..color = color);
      final text = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(color: color, fontSize: radius > 4 ? 15 : 11),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      text.paint(canvas, point + Offset(radius + 3, -text.height / 2));
      text.dispose();
    }

    final here = at(place.latitude, place.longitude);
    for (final (label, landmark) in _landmarks) {
      final point = at(landmark.latitude, landmark.longitude);
      // Leave room around the place itself.
      if ((point - here).distance > 36) {
        mark(label, point, scheme.onSurfaceVariant, 3);
      }
    }
    mark(name, here, scheme.primary, 6);
  }

  @override
  bool shouldRepaint(_MapPainter old) =>
      old.place != place || old.scheme != scheme;
}
