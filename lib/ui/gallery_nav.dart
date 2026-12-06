import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../tour/tour_target.dart';

/// The bar along the foot with the five places of the app.
class GalleryNav extends StatelessWidget {
  const GalleryNav({super.key, required this.index, required this.onChanged});

  final int index;
  final ValueChanged<int> onChanged;

  static const tabs = [
    (Icons.wb_twilight_outlined, Icons.wb_twilight, 'Today'),
    (Icons.menu_book_outlined, Icons.menu_book, 'Read'),
    (Icons.auto_stories_outlined, Icons.auto_stories, 'Study'),
    (Icons.local_library_outlined, Icons.local_library, 'Library'),
    (Icons.bookmarks_outlined, Icons.bookmarks, 'Mine'),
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
                for (final (i, (icon, filled, label)) in tabs.indexed)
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
                            icon: i == index ? filled : icon,
                            label: label,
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
  const _Place({required this.icon, required this.label, required this.colour});

  final IconData icon;
  final String label;
  final Color colour;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Icon(icon, color: colour, size: 24),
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
