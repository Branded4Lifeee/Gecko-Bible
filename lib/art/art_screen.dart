import 'package:flutter/material.dart';

import '../data/bible_repository.dart';
import '../stories/picture_store.dart';
import '../study/paths_content.dart';
import '../ui/gallery.dart';
import 'art_content.dart';
import 'art_image.dart';
import 'art_places.dart';

/// One engraving, whole and large, over the words it pictures. Pops with a
/// [Passage] to open in the reader.
class ArtScreen extends StatefulWidget {
  const ArtScreen({
    super.key,
    required this.repository,
    required this.art,
    this.store,
    this.heroTag,
  });

  final BibleRepository repository;
  final Engraving art;

  /// Null where nothing can be downloaded.
  final PictureStore? store;

  /// Matches the picture on the page before, which then grows into this one.
  final String? heroTag;

  @override
  State<ArtScreen> createState() => _ArtScreenState();
}

class _ArtScreenState extends State<ArtScreen> {
  final _view = TransformationController();

  /// Dragging moves the picture only once it is zoomed; until then it scrolls
  /// the page.
  var _zoomed = false;
  var _fetching = false;
  String? _problem;

  @override
  void dispose() {
    _view.dispose();
    super.dispose();
  }

  /// Downloads the sharp copy of this one picture.
  Future<void> _fetch() async {
    setState(() {
      _fetching = true;
      _problem = null;
    });
    try {
      await widget.store!.item(PictureSet.art, widget.art.key);
    } on PictureProblem catch (problem) {
      if (mounted) setState(() => _problem = problem.message);
    }
    if (mounted) setState(() => _fetching = false);
  }

  /// The whole picture, which can be zoomed.
  Widget _picture() {
    final store = widget.store;
    final art = widget.art;
    return Hero(
      tag: widget.heroTag ?? 'art-page-${art.number}',
      child: InteractiveViewer(
        transformationController: _view,
        panEnabled: _zoomed,
        maxScale: 4,
        onInteractionEnd: (_) {
          final zoomed = _view.value.getMaxScaleOnAxis() > 1.01;
          if (zoomed != _zoomed) setState(() => _zoomed = zoomed);
        },
        child: store?.peek(PictureSet.art, art.key) == null && art.hero == null
            // Small copies are shown no larger than they stay clear.
            ? Center(
                child: FractionallySizedBox(
                  widthFactor: 0.72,
                  child: ArtImage(art, store: store, fit: BoxFit.contain),
                ),
              )
            : ArtImage(
                art,
                store: store,
                fit: BoxFit.contain,
                alignment: Alignment.center,
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final art = widget.art;
    final store = widget.store;
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(),
      body: ListenableBuilder(
        listenable: Listenable.merge([?store]),
        builder: (context, _) {
          final screen = MediaQuery.sizeOf(context);
          final wide = screen.width > screen.height;
          final here = store?.peek(PictureSet.art, art.key) != null;
          final words = [
            Semantics(
              header: true,
              child: Text(art.title, style: galleryTitle(context, 30)),
            ),
            const SizedBox(height: 4),
            Text(art.passage, style: TextStyle(color: scheme.primary)),
            Text(
              'Engraving by Gustave Doré (1832–1883). Pinch to look closer.',
              style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
            ),
            if (store != null && !here) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _fetching ? null : _fetch,
                  icon: const Icon(Icons.download_outlined),
                  label: Text(_fetching ? 'Downloading' : 'Get the sharp copy'),
                ),
              ),
            ],
            if (_fetching) const LinearProgressIndicator(),
            if (_problem case final problem?)
              Text(problem, style: TextStyle(color: scheme.error)),
            const SizedBox(height: 14),
            Text.rich(
              TextSpan(
                children: [
                  for (final verse in readingVerses(
                    widget.repository,
                    art.passage,
                  )) ...[
                    TextSpan(
                      text: '${verse.label} ',
                      style: TextStyle(color: scheme.primary, fontSize: 12),
                    ),
                    TextSpan(text: '${verse.english} '),
                  ],
                ],
              ),
              style: const TextStyle(
                fontFamily: 'Spectral',
                fontSize: 17.5,
                height: 1.6,
              ),
            ),
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton(
                onPressed: () {
                  final place = placeOf(widget.repository, art);
                  if (place == null) return;
                  Navigator.of(
                    context,
                  ).pop(Passage(place.book, place.chapter, place.from));
                },
                child: const Text('Open in the reader'),
              ),
            ),
          ];
          final padding = EdgeInsets.fromLTRB(
            20,
            14,
            20,
            MediaQuery.paddingOf(context).bottom + 24,
          );
          if (wide) {
            return Row(
              children: [
                Expanded(child: _picture()),
                Expanded(
                  child: ListView(padding: padding, children: words),
                ),
              ],
            );
          }
          return ListView(
            padding: EdgeInsets.zero,
            children: [
              SizedBox(height: screen.height * 0.6, child: _picture()),
              Padding(
                padding: padding,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: words,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
