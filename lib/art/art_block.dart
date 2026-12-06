import 'package:flutter/material.dart';

import '../data/bible_repository.dart';
import '../stories/picture_store.dart';
import 'art_content.dart';
import 'art_image.dart';
import 'art_screen.dart';

/// An engraving standing beside the verses it pictures: wide where there is a
/// large copy and room for it, else a small one with its name. Tapping shows it
/// whole.
class ArtBlock extends StatelessWidget {
  const ArtBlock({
    super.key,
    required this.repository,
    required this.art,
    required this.onGo,
    this.compact = false,
  });

  final BibleRepository repository;
  final Engraving art;

  /// Called when the reader asks to read what it pictures.
  final ValueChanged<Passage> onGo;

  /// Keeps to the small row, where something else needs the screen.
  final bool compact;

  Future<void> _open(BuildContext context, PictureStore? store) async {
    final picked = await Navigator.of(context).push<Passage>(
      MaterialPageRoute(
        builder: (_) => ArtScreen(
          repository: repository,
          art: art,
          store: store,
          heroTag: 'art-block-${art.number}',
        ),
      ),
    );
    if (picked != null && context.mounted) onGo(picked);
  }

  @override
  Widget build(BuildContext context) {
    final store = Pictures.of(context);
    if (store == null) return _build(context, null);
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) => _build(context, store),
    );
  }

  Widget _build(BuildContext context, PictureStore? store) {
    final scheme = Theme.of(context).colorScheme;
    final large = !compact && artIsLarge(art, store);
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          art.title,
          style: const TextStyle(
            fontFamily: 'Spectral',
            fontSize: 17,
            height: 1.3,
          ),
        ),
        Text(
          large
              ? 'Gustave Doré. Tap to see it whole.'
              : 'Engraving by Gustave Doré. Tap to see it.',
          style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
        ),
      ],
    );
    final picture = Hero(
      tag: 'art-block-${art.number}',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: ArtImage(art, store: store),
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Semantics(
        button: true,
        child: InkWell(
          onTap: () => _open(context, store),
          child: large
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(height: 250, child: picture),
                    const SizedBox(height: 8),
                    words,
                  ],
                )
              : Row(
                  children: [
                    SizedBox(width: 72, height: 90, child: picture),
                    const SizedBox(width: 14),
                    Expanded(child: words),
                  ],
                ),
        ),
      ),
    );
  }
}
