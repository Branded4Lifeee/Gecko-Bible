import 'dart:async';

import 'package:flutter/material.dart';

import '../data/bible_repository.dart';
import '../ui/gallery.dart';
import 'bible_map.dart';
import 'name_screen.dart';

/// The lands of the Bible: south and west edges, in degrees.
const _south = 8.0;
const _north = 46.0;
const _west = 10.0;
const _east = 52.0;

/// Degrees of longitude are narrower than degrees of latitude here.
const _narrow = 0.85;

/// The places of the Bible appearing on the map in the order the Bible first
/// names them, a slider and a play button moving through it. Pops with a
/// [Passage] when a place is opened and a verse is chosen there.
class AtlasScreen extends StatefulWidget {
  const AtlasScreen({super.key, required this.repository});

  final BibleRepository repository;

  @override
  State<AtlasScreen> createState() => _AtlasScreenState();
}

class _AtlasScreenState extends State<AtlasScreen> {
  /// Each place that falls on the map with the verse that first names it.
  late final List<(Name, Passage)> _debuts = [
    for (final each in widget.repository.placeDebuts())
      if (each.$1.place case final place?
          when place.latitude >= _south &&
              place.latitude <= _north &&
              place.longitude >= _west &&
              place.longitude <= _east)
        each,
  ];

  /// How many places have appeared.
  var _shown = 0;
  Timer? _timer;

  bool get _playing => _timer != null;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _play() {
    if (_playing) {
      _stop();
      return;
    }
    if (_shown >= _debuts.length) _shown = 0;
    // The whole Bible takes about fifteen seconds to unfold.
    final step = (_debuts.length / 200).ceil().clamp(1, 1000);
    setState(() {
      _timer = Timer.periodic(const Duration(milliseconds: 75), (_) {
        if (_shown >= _debuts.length) {
          _stop();
          return;
        }
        setState(
          () => _shown = (_shown + step).clamp(0, _debuts.length).toInt(),
        );
      });
    });
  }

  void _stop() {
    _timer?.cancel();
    if (mounted) setState(() => _timer = null);
  }

  Future<void> _open(Name name) async {
    _stop();
    final navigator = Navigator.of(context);
    final picked = await navigator.push<Passage>(
      MaterialPageRoute(
        builder: (_) => NameScreen(repository: widget.repository, name: name),
      ),
    );
    if (picked != null && mounted) navigator.pop(picked);
  }

  String _where(Passage passage) {
    final book = widget.repository.book(passage.book);
    return '${book.name} ${passage.chapter}:${passage.verse ?? 1}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final latest = _shown == 0 ? null : _debuts[_shown - 1];
    return GalleryScaffold(
      title: 'Atlas in motion',
      art: heroArt(59),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          20,
          4,
          20,
          MediaQuery.paddingOf(context).bottom + 24,
        ),
        children: [
          Text(
            'Watch the Bible spread across the land. Each place appears at '
            'the verse that first names it.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          AspectRatio(
            aspectRatio: (_east - _west) * _narrow / (_north - _south),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: ColoredBox(
                color: theme.colorScheme.surfaceContainer,
                child: FutureBuilder(
                  future: loadMap(),
                  builder: (context, snapshot) => CustomPaint(
                    key: const Key('atlas.map'),
                    size: Size.infinite,
                    painter: _AtlasPainter(snapshot.data, [
                      for (final each in _debuts.take(_shown)) each.$1,
                    ], theme.colorScheme),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              IconButton.filledTonal(
                tooltip: _playing ? 'Pause' : 'Play',
                icon: Icon(_playing ? Icons.pause : Icons.play_arrow),
                onPressed: _debuts.isEmpty ? null : _play,
              ),
              Expanded(
                child: Slider(
                  key: const Key('atlas.slider'),
                  value: _shown.toDouble(),
                  max: _debuts.isEmpty ? 1 : _debuts.length.toDouble(),
                  divisions: _debuts.isEmpty ? null : _debuts.length,
                  onChangeStart: (_) => _stop(),
                  onChanged: _debuts.isEmpty
                      ? null
                      : (value) => setState(() => _shown = value.round()),
                ),
              ),
            ],
          ),
          Semantics(
            liveRegion: true,
            child: Text(
              _shown == 0
                  ? 'Press play or drag the slider.'
                  : '$_shown of ${_debuts.length} places',
              style: theme.textTheme.titleMedium,
            ),
          ),
          if (latest != null) ...[
            const SizedBox(height: 12),
            Material(
              color: theme.colorScheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(16),
              child: ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                title: Text(latest.$1.name.replaceAll('_', ' ')),
                subtitle: Text(
                  'First named in ${_where(latest.$2)}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _open(latest.$1),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _AtlasPainter extends CustomPainter {
  const _AtlasPainter(this.lines, this.places, this.scheme);

  final MapLines? lines;

  /// The places that have appeared, the newest last.
  final List<Name> places;
  final ColorScheme scheme;

  @override
  void paint(Canvas canvas, Size size) {
    Offset at(double latitude, double longitude) => Offset(
      (longitude - _west) / (_east - _west) * size.width,
      (_north - latitude) / (_north - _south) * size.height,
    );
    for (final (layer, color, width) in [
      ('coast', scheme.onSurfaceVariant, 1.0),
      ('lake', scheme.tertiary, 1.0),
      ('river', scheme.tertiary.withValues(alpha: 0.6), 0.8),
    ]) {
      final paint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = width;
      for (final line in lines?[layer] ?? const <List<double>>[]) {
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
    final recent = places.length - 6;
    for (final (index, name) in places.indexed) {
      final place = name.place!;
      final point = at(place.latitude, place.longitude);
      final fresh = index >= recent;
      canvas.drawCircle(
        point,
        fresh ? 4.5 : 2.6,
        Paint()
          ..color = fresh
              ? scheme.primary
              : scheme.primary.withValues(alpha: 0.5),
      );
      if (index == places.length - 1) {
        canvas.drawCircle(
          point,
          9,
          Paint()
            ..color = scheme.primary
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
        final text = TextPainter(
          text: TextSpan(
            text: name.name.replaceAll('_', ' '),
            style: TextStyle(
              color: scheme.onSurface,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        final x = (point.dx + 12).clamp(2.0, size.width - text.width - 2);
        text.paint(canvas, Offset(x.toDouble(), point.dy - text.height / 2));
      }
    }
  }

  @override
  bool shouldRepaint(_AtlasPainter old) =>
      old.places.length != places.length || old.lines != lines;
}
