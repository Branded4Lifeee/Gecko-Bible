import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../i18n/i18n.dart';
import '../tour/tour_target.dart';

/// The bar along the foot with the four places of the app.
class GalleryNav extends StatelessWidget {
  const GalleryNav({super.key, required this.index, required this.onChanged});

  final int index;
  final ValueChanged<int> onChanged;

  /// Each place: its gold icon in assets/brand/nav/ and its name. The open
  /// place shows the icon's glowing version.
  static final tabs = [
    ('today', msg('Today')),
    ('read', msg('Read')),
    ('study', msg('Explore')),
    ('yours', msg('Yours')),
  ];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainerLowest,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: scheme.outlineVariant, width: 0.8),
          ),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 64,
            child: Row(
              children: [
                for (final (i, (icon, label)) in tabs.indexed)
                  Expanded(
                    child: TourTarget(
                      id: 'nav-${label.toLowerCase()}',
                      child: Semantics(
                        selected: i == index,
                        button: true,
                        child: InkResponse(
                          containedInkWell: true,
                          highlightShape: BoxShape.rectangle,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            onChanged(i);
                          },
                          child: _Place(
                            icon: icon,
                            lit: i == index,
                            label: t(label),
                            colour: i == index
                                ? scheme.primary
                                : scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Place extends StatelessWidget {
  const _Place({
    required this.icon,
    required this.lit,
    required this.label,
    required this.colour,
  });

  final String icon;
  final bool lit;
  final String label;
  final Color colour;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        child: Image.asset(
          'assets/brand/nav/$icon${lit ? '-on' : ''}.png',
          key: ValueKey(lit),
          width: lit ? 32 : 28,
          height: lit ? 32 : 28,
          filterQuality: FilterQuality.medium,
        ),
      ),
      const SizedBox(height: 2),
      // The bar keeps its height, so its words grow only so far.
      MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.3,
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 11.5, color: colour),
        ),
      ),
    ],
  );
}
