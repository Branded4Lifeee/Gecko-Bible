import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../tour/tour_target.dart';

/// A floating frosted bar with a marker that slides between tabs.
class GlassNav extends StatelessWidget {
  const GlassNav({super.key, required this.index, required this.onChanged});

  final int index;
  final ValueChanged<int> onChanged;

  static const tabs = [
    (Icons.wb_twilight_outlined, 'Today'),
    (Icons.menu_book_outlined, 'Read'),
    (Icons.local_library_outlined, 'Library'),
    (Icons.hub_outlined, 'Connect'),
    (Icons.explore_outlined, 'Guide'),
  ];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SafeArea(
      minimum: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: Container(
            height: 64,
            decoration: BoxDecoration(
              color: scheme.surfaceContainer.withValues(alpha: 0.72),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: scheme.primary.withValues(alpha: 0.28)),
            ),
            child: Stack(
              children: [
                AnimatedAlign(
                  duration: const Duration(milliseconds: 380),
                  curve: Curves.easeOutBack,
                  alignment: Alignment(-1 + 2 * index / (tabs.length - 1), 0),
                  child: FractionallySizedBox(
                    widthFactor: 1 / tabs.length,
                    child: Container(
                      margin: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: scheme.primary.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(22),
                      ),
                    ),
                  ),
                ),
                Material(
                  type: MaterialType.transparency,
                  child: Row(
                    children: [
                      for (final (i, (icon, label)) in tabs.indexed)
                        Expanded(
                          child: TourTarget(
                            id: 'nav-${label.toLowerCase()}',
                            child: Semantics(
                              selected: i == index,
                              button: true,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(22),
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  onChanged(i);
                                },
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      icon,
                                      color: i == index
                                          ? scheme.primary
                                          : scheme.onSurfaceVariant,
                                    ),
                                    Text(
                                      label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: i == index
                                            ? scheme.primary
                                            : scheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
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
