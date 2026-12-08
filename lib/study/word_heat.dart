import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/bible_repository.dart';

/// Every chapter of the books, in order, laid along a strip. A chapter's
/// place on the strip depends only on its position in the list, so the
/// drawing and a touch agree about where each chapter is.
class HeatLayout {
  HeatLayout(this.books) {
    var index = 0;
    for (final book in books) {
      firstCell.add(index);
      index += book.chapters;
    }
    cells = index;
  }

  /// The books on the strip, in Bible order.
  final List<Book> books;

  /// For each book, the number of the first of its chapters along the strip.
  final firstCell = <int>[];

  /// How many chapters there are in all.
  late final int cells;

  /// The space left between one book and the next.
  static const gap = 1.5;

  /// The width of one chapter on a strip [width] across.
  double cellWidth(double width) =>
      (width - gap * (books.length - 1)) / math.max(cells, 1);

  /// Where a chapter starts, and how wide it is.
  (double, double) span(int bookIndex, int chapter, double width) {
    final cell = cellWidth(width);
    final x = (firstCell[bookIndex] + chapter - 1) * cell + bookIndex * gap;
    return (x, cell);
  }

  /// The book and chapter under a touch at [x]; a touch in the small gap
  /// between two books counts as the last chapter of the book before.
  (Book, int)? at(double x, double width) {
    if (x < 0 || x > width) return null;
    final cell = cellWidth(width);
    // The last book that starts at or before this point.
    var low = 0;
    var high = books.length - 1;
    while (low < high) {
      final middle = (low + high + 1) ~/ 2;
      final start = firstCell[middle] * cell + middle * gap;
      if (start <= x) {
        low = middle;
      } else {
        high = middle - 1;
      }
    }
    final start = firstCell[low] * cell + low * gap;
    final chapter = ((x - start) / cell).floor() + 1;
    if (chapter < 1) return null;
    return (books[low], math.min(chapter, books[low].chapters));
  }
}

/// Where a word is used, drawn over the whole Bible: one thin bar for each
/// chapter, brighter where the word is used more. Touch a chapter to read it.
class WordHeat extends StatelessWidget {
  const WordHeat({
    super.key,
    required this.layout,
    required this.counts,
    required this.onChapter,
  });

  final HeatLayout layout;

  /// How many verses use the word, by (book id, chapter).
  final Map<(int, int), int> counts;

  final void Function(Book book, int chapter) onChapter;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth;
        return Semantics(
          label:
              'Where this word is used, across the Bible from Genesis to '
              'Revelation. Touch a chapter to read it.',
          child: GestureDetector(
            onTapUp: (details) {
              final hit = layout.at(details.localPosition.dx, width);
              if (hit != null) onChapter(hit.$1, hit.$2);
            },
            child: CustomPaint(
              size: Size(width, 44),
              painter: _HeatPainter(
                layout: layout,
                counts: counts,
                lit: theme.colorScheme.primary,
                base: theme.colorScheme.surfaceContainerHighest,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _HeatPainter extends CustomPainter {
  _HeatPainter({
    required this.layout,
    required this.counts,
    required this.lit,
    required this.base,
  });

  final HeatLayout layout;
  final Map<(int, int), int> counts;
  final Color lit;
  final Color base;

  @override
  void paint(Canvas canvas, Size size) {
    final most = counts.values.fold<int>(1, math.max);
    final paint = Paint();
    for (final (index, book) in layout.books.indexed) {
      final (start, cell) = layout.span(index, 1, size.width);
      paint.color = base;
      canvas.drawRect(
        Rect.fromLTWH(start, 0, cell * book.chapters, size.height),
        paint,
      );
      for (var chapter = 1; chapter <= book.chapters; chapter++) {
        final count = counts[(book.id, chapter)];
        if (count == null) continue;
        // Brightness grows with the square root, so a chapter that uses the
        // word once still shows beside one that uses it twenty times.
        final strength = math.sqrt(count / most);
        paint.color = lit.withValues(alpha: 0.35 + 0.65 * strength);
        final (x, width) = layout.span(index, chapter, size.width);
        canvas.drawRect(
          Rect.fromLTWH(x, 0, math.max(width, 1.2), size.height),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_HeatPainter old) =>
      old.counts != counts || old.lit != lit || old.base != base;
}
