/// The shared pieces of the gallery look: large pictures that fade into the
/// page, large headings, and rows parted by fine lines instead of boxes.
library;

import 'package:flutter/material.dart';

import '../art/art_content.dart';
import '../theme.dart';

/// The large picture of one of the engravings that ships with the app.
ImageProvider heroArt(int number) => AssetImage(engraving(number).hero!);

/// The style of a large heading over a page or a picture.
TextStyle galleryTitle(BuildContext context, double size) => TextStyle(
  fontFamily: headingFont(context),
  fontFamilyFallback: const ['GeckoMarks'],
  fontSize: size,
  fontWeight: FontWeight.w600,
  height: 1.1,
  color: Theme.of(context).colorScheme.onSurface,
);

/// Fades a picture into the page, so that words can sit over its foot.
class ArtFade extends StatelessWidget {
  const ArtFade({super.key, this.from = 0.35, this.top = false});

  /// How far down, as a share of the picture, the fading starts.
  final double from;

  /// Whether the head of the picture is darkened too, for words there.
  final bool top;

  @override
  Widget build(BuildContext context) {
    final page = Theme.of(context).colorScheme.surface;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: [0, if (top) 0.2, from, from + (1 - from) * 0.7, 1],
          colors: [
            page.withValues(alpha: top ? 0.75 : 0),
            if (top) page.withValues(alpha: 0),
            page.withValues(alpha: 0),
            page.withValues(alpha: 0.9),
            page,
          ],
        ),
      ),
    );
  }
}

/// A page pushed over the app: a slim bar with the way back, then a large
/// heading, over a picture where the page has one, which scrolls away.
class GalleryScaffold extends StatefulWidget {
  const GalleryScaffold({
    super.key,
    required this.title,
    required this.body,
    this.art,
    this.artAlignment = const Alignment(0, -0.4),
    this.heroTag,
    this.actions,
    this.plain = false,
    this.bottom,
  });

  final String title;
  final Widget body;
  final ImageProvider? art;
  final Alignment artAlignment;

  /// Carries the picture over from the page before.
  final Object? heroTag;
  final List<Widget>? actions;

  /// Only the bar with the title, for pages that turn, fill the screen or
  /// keep something at their foot.
  final bool plain;

  /// Stays at the foot while the page scrolls.
  final Widget? bottom;

  @override
  State<GalleryScaffold> createState() => _GalleryScaffoldState();
}

class _GalleryScaffoldState extends State<GalleryScaffold> {
  final _outer = ScrollController();

  /// Whether the large heading has scrolled out of sight.
  var _folded = false;

  @override
  void initState() {
    super.initState();
    _outer.addListener(() {
      final folded = _outer.offset > (widget.art == null ? 36 : 150);
      if (folded != _folded) setState(() => _folded = folded);
    });
  }

  @override
  void dispose() {
    _outer.dispose();
    super.dispose();
  }

  Widget _heading() {
    final title = Padding(
      padding: EdgeInsets.fromLTRB(20, widget.art == null ? 0 : 128, 20, 14),
      child: SizedBox(
        width: double.infinity,
        child: Semantics(
          header: true,
          child: Text(widget.title, style: galleryTitle(context, 34)),
        ),
      ),
    );
    final art = widget.art;
    if (art == null) return title;
    Widget picture = Image(
      image: art,
      fit: BoxFit.cover,
      alignment: widget.artAlignment,
      excludeFromSemantics: true,
    );
    if (widget.heroTag case final tag?) {
      picture = Hero(tag: tag, child: picture);
    }
    return Stack(
      children: [
        Positioned.fill(child: picture),
        const Positioned.fill(child: ArtFade(from: 0.25)),
        title,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final plain = widget.plain;
    return Scaffold(
      bottomNavigationBar: widget.bottom == null
          ? null
          // As tall as it needs, not as tall as the page lets it be.
          : SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [widget.bottom!],
              ),
            ),
      appBar: AppBar(
        title: plain
            ? Text(widget.title)
            : AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                child: _folded
                    ? Text(widget.title, overflow: TextOverflow.ellipsis)
                    : const SizedBox.shrink(),
              ),
        actions: widget.actions,
      ),
      body: plain
          ? widget.body
          : NestedScrollView(
              controller: _outer,
              headerSliverBuilder: (context, _) => [
                SliverToBoxAdapter(child: _heading()),
              ],
              body: widget.body,
            ),
    );
  }
}

/// The head of one of the five tabs: a large name, over a picture where the
/// tab has one.
class TabHeader extends StatelessWidget {
  const TabHeader({
    super.key,
    required this.title,
    this.art,
    this.artAlignment = const Alignment(0, -0.5),
    this.trailing,
  });

  final String title;
  final ImageProvider? art;
  final Alignment artAlignment;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final art = this.art;
    final row = Padding(
      padding: EdgeInsets.fromLTRB(20, top + (art == null ? 16 : 120), 8, 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(title, style: galleryTitle(context, 40)),
            ),
          ),
          ?trailing,
        ],
      ),
    );
    if (art == null) return row;
    return Stack(
      children: [
        Positioned.fill(
          child: Image(
            image: art,
            fit: BoxFit.cover,
            alignment: artAlignment,
            excludeFromSemantics: true,
          ),
        ),
        const Positioned.fill(child: ArtFade(from: 0.2, top: true)),
        row,
      ],
    );
  }
}

/// A row of a list: a title, a line under it and perhaps something beside.
class GalleryRow extends StatelessWidget {
  const GalleryRow({
    super.key,
    required this.title,
    this.under,
    this.leading,
    this.trailing,
    this.onTap,
    this.line = true,
  });

  final String title;
  final String? under;
  final Widget? leading;

  /// Defaults to an arrow where the row can be tapped.
  final Widget? trailing;
  final VoidCallback? onTap;

  /// Whether a fine line parts it from what is above.
  final bool line;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: line
                  ? Border(
                      top: BorderSide(color: scheme.outlineVariant, width: 0.8),
                    )
                  : null,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 13),
              child: Row(
                children: [
                  if (leading case final leading?) ...[
                    IconTheme(
                      data: IconThemeData(color: scheme.primary),
                      child: leading,
                    ),
                    const SizedBox(width: 16),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontFamily: headingFont(context),
                            fontSize: 19,
                            height: 1.25,
                          ),
                        ),
                        if (under case final under?)
                          Text(
                            under,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13.5,
                              height: 1.4,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (trailing case final trailing?) ...[
                    const SizedBox(width: 12),
                    trailing,
                  ] else if (onTap != null)
                    Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A wide strip of a picture with a heading over it, as a way into a page.
class ArtBand extends StatelessWidget {
  const ArtBand({
    super.key,
    required this.art,
    required this.title,
    required this.under,
    required this.onTap,
    this.heroTag,
    this.alignment = const Alignment(0, -0.4),
  });

  final ImageProvider art;
  final String title;
  final String under;
  final VoidCallback onTap;
  final Object? heroTag;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final page = scheme.surface;
    Widget picture = Image(
      image: art,
      fit: BoxFit.cover,
      alignment: alignment,
      excludeFromSemantics: true,
    );
    if (heroTag case final tag?) picture = Hero(tag: tag, child: picture);
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Stack(
        children: [
          Positioned.fill(child: picture),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  stops: const [0, 0.55, 1],
                  colors: [
                    page.withValues(alpha: 0.96),
                    page.withValues(alpha: 0.72),
                    page.withValues(alpha: 0.2),
                  ],
                ),
              ),
            ),
          ),
          Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: onTap,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 96),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 72, 18),
                  child: SizedBox(
                    width: double.infinity,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: galleryTitle(context, 24)),
                        const SizedBox(height: 2),
                        Text(
                          under,
                          style: TextStyle(
                            fontSize: 13.5,
                            color: scheme.onSurface.withValues(alpha: 0.85),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
