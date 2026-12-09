import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../data/bible_repository.dart';
import '../data/sections.dart';
import '../data/user_data.dart';
import '../ui/gallery.dart';

/// Where each period ends, and its name.
const _periods = [
  (-500, 'Before 500 BC'),
  (-200, '500 to 200 BC'),
  (1, '200 BC to the turn of the era'),
  (100, 'First century AD'),
  (200, 'Second century'),
  (400, 'Third and fourth centuries'),
  (700, 'Fifth to seventh centuries'),
  (9999, 'Later'),
];

const _start = -1000, _end = 1000;

int _periodOf(int year) => _periods.indexWhere((p) => year < p.$1);

double _along(num year) => ((year - _start) / (_end - _start)).clamp(0.0, 1.0);

/// Every book in the order it was probably written. The chart at the top
/// shows when the writing happened; touching it jumps there. Pops with a
/// [Passage].
class TimelineScreen extends StatefulWidget {
  const TimelineScreen({super.key, required this.repository, this.userData});

  final BibleRepository repository;

  /// Where a reading list in this order is kept, if the screen may make one.
  final UserData? userData;

  @override
  State<TimelineScreen> createState() => _TimelineScreenState();
}

class _TimelineScreenState extends State<TimelineScreen> {
  Canon? canon;
  final scroll = ScrollController();

  /// The heading of each period that has books.
  final headings = <int, GlobalKey>{};

  /// The period at the top of the list.
  final current = ValueNotifier(0);

  late final List<(int, List<Book>)> groups = _group();

  static const _undated = 8;

  List<(int, List<Book>)> _group() {
    final books = widget.repository.books;
    final dated = books.where((b) => b.from != null).toList()
      ..sort((a, b) {
        final difference = (a.from! + a.to!) - (b.from! + b.to!);
        return difference != 0 ? difference : a.id - b.id;
      });
    final groups = <(int, List<Book>)>[];
    for (final book in dated) {
      final period = _periodOf((book.from! + book.to!) ~/ 2);
      if (groups.isEmpty || groups.last.$1 != period) {
        groups.add((period, []));
      }
      groups.last.$2.add(book);
    }
    final undated = books.where((b) => b.from == null).toList();
    if (undated.isNotEmpty) groups.add((_undated, undated));
    for (final (period, _) in groups) {
      headings[period] = GlobalKey();
    }
    return groups;
  }

  @override
  void initState() {
    super.initState();
    current.value = groups.first.$1;
    scroll.addListener(_follow);
  }

  @override
  void dispose() {
    scroll.dispose();
    current.dispose();
    super.dispose();
  }

  /// Where a heading sits in the scrolling list.
  double _offsetOf(int period) {
    final box = headings[period]!.currentContext!.findRenderObject()!;
    return RenderAbstractViewport.of(box).getOffsetToReveal(box, 0).offset;
  }

  void _follow() {
    var shown = groups.first.$1;
    for (final (period, _) in groups) {
      if (_offsetOf(period) <= scroll.offset + 80) shown = period;
    }
    current.value = shown;
  }

  /// Scrolls to the period holding [year], or the next one with books.
  void _jump(int year) {
    final wanted = _periodOf(year);
    final (period, _) = groups.firstWhere(
      (group) => group.$1 >= wanted,
      orElse: () => groups.last,
    );
    scroll.animateTo(
      min(_offsetOf(period), scroll.position.maxScrollExtent),
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOutCubic,
    );
  }

  bool _included(Book book) => canon == null || book.inCanon(canon!);

  /// Keeps the books shown, oldest first, as a reading list.
  void _makeList() {
    final data = widget.userData!;
    final name = canon == null
        ? 'In the order written'
        : 'In the order written: ${canon!.title}';
    final books = [
      for (final (period, group) in groups)
        if (period != _undated)
          for (final book in group)
            if (_included(book)) book,
    ];
    final existing = data.lists().where((list) => list.name == name);
    final list = existing.isEmpty ? data.createList(name) : existing.first.id;
    for (final book in books) {
      data.addItem(list, ListItem(book.id));
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Saved ${books.length} books to your lists as “$name”.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GalleryScaffold(
      plain: true,
      title: 'Timeline',
      actions: [
        if (widget.userData != null)
          IconButton(
            tooltip: 'Make a reading list in this order',
            icon: const Icon(Icons.playlist_add),
            onPressed: _makeList,
          ),
      ],
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                for (final each in <Canon?>[null, ...Canon.values])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(each?.title ?? 'All'),
                      selected: each == canon,
                      showCheckmark: false,
                      onSelected: (_) => setState(() => canon = each),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: _chart(),
          ),
          Expanded(
            child: SingleChildScrollView(
              controller: scroll,
              padding: EdgeInsets.fromLTRB(
                16,
                0,
                16,
                MediaQuery.paddingOf(context).bottom + 24,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      '$dateNote Each bar runs from 1000 BC to AD 1000.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  for (final (period, books) in groups) ...[
                    _heading(period, books),
                    for (final book in books) _row(book),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _chart() {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: 'When the books were written. Touch to jump to a period.',
      child: LayoutBuilder(
        builder: (context, box) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (touch) => _jump(
            (_start + touch.localPosition.dx / box.maxWidth * (_end - _start))
                .round(),
          ),
          child: ValueListenableBuilder(
            valueListenable: current,
            builder: (context, period, _) => CustomPaint(
              size: Size(box.maxWidth, 96),
              painter: _Chart(
                books: [
                  for (final book in widget.repository.books)
                    if (book.from != null && _included(book)) book,
                ],
                period: period,
                bar: scheme.outlineVariant,
                lit: scheme.primary,
                // The theme's font; a painter does not inherit it.
                label: Theme.of(context).textTheme.labelSmall!.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontSize: 10,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _heading(int period, List<Book> books) {
    final theme = Theme.of(context);
    final count = books.where(_included).length;
    return Padding(
      key: headings[period],
      padding: const EdgeInsets.only(top: 24, bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Text(
              period == _undated
                  ? 'Date unknown or disputed'
                  : _periods[period].$2,
              style: TextStyle(
                fontFamily: 'Spectral',
                fontSize: 21,
                color: theme.colorScheme.primary,
              ),
            ),
          ),
          Text(
            '$count ${count == 1 ? 'book' : 'books'}',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  Widget _row(Book book) {
    final scheme = Theme.of(context).colorScheme;
    final included = _included(book);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.5)),
    );
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 300),
      opacity: included ? 1 : 0.35,
      child: CustomPaint(
        painter: _Spine(scheme.primary, scheme.surface, filled: included),
        child: Padding(
          padding: const EdgeInsets.only(left: 28, bottom: 8),
          child: Material(
            color: scheme.surfaceContainerLow,
            shape: shape,
            child: InkWell(
              customBorder: shape,
              onTap: () => Navigator.of(context).pop(Passage(book.id, 1)),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      book.name,
                      style: const TextStyle(
                        fontFamily: 'Spectral',
                        fontSize: 17,
                      ),
                    ),
                    Text(
                      book.date,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    if (book.from != null) ...[
                      const SizedBox(height: 8),
                      CustomPaint(
                        size: const Size.fromHeight(4),
                        painter: _Span(
                          _along(book.from!),
                          _along(book.to!),
                          scheme.outlineVariant.withValues(alpha: 0.45),
                          scheme.primary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The line down the left of the list, with a dot beside each book.
class _Spine extends CustomPainter {
  _Spine(this.colour, this.behind, {required this.filled});

  final Color colour;
  final Color behind;
  final bool filled;

  @override
  void paint(Canvas canvas, Size size) {
    const x = 9.0, y = 22.0;
    canvas.drawLine(
      const Offset(x, 0),
      Offset(x, size.height),
      Paint()
        ..color = colour.withValues(alpha: 0.35)
        ..strokeWidth = 1.5,
    );
    canvas.drawCircle(const Offset(x, y), 5, Paint()..color = behind);
    canvas.drawCircle(
      const Offset(x, y),
      4,
      Paint()
        ..color = colour
        ..style = filled ? PaintingStyle.fill : PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(_Spine old) =>
      old.filled != filled || old.colour != colour;
}

/// When one book was written, against the whole span.
class _Span extends CustomPainter {
  _Span(this.from, this.to, this.track, this.colour);

  final double from;
  final double to;
  final Color track;
  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    RRect bar(double left, double width) => RRect.fromRectAndRadius(
      Rect.fromLTWH(left, 0, width, size.height),
      const Radius.circular(2),
    );
    canvas.drawRRect(bar(0, size.width), Paint()..color = track);
    final left = min(from * size.width, size.width - 5);
    canvas.drawRRect(
      bar(left, max((to - from) * size.width, 5)),
      Paint()..color = colour,
    );
  }

  @override
  bool shouldRepaint(_Span old) =>
      old.from != from || old.to != to || old.colour != colour;
}

/// How much writing fell in each half century. A book with an uncertain date
/// is shared out over the whole range it might belong to.
class _Chart extends CustomPainter {
  _Chart({
    required this.books,
    required this.period,
    required this.bar,
    required this.lit,
    required this.label,
  });

  static const _years = 50;
  static const _bins = (_end - _start) ~/ _years;

  final List<Book> books;
  final int period;
  final Color bar;
  final Color lit;
  final TextStyle label;

  @override
  void paint(Canvas canvas, Size size) {
    final weight = List.filled(_bins, 0.0);
    for (final book in books) {
      final first = ((book.from! - _start) ~/ _years).clamp(0, _bins - 1);
      final last = ((book.to! - _start) ~/ _years).clamp(first, _bins - 1);
      for (var i = first; i <= last; i++) {
        weight[i] += 1 / (last - first + 1);
      }
    }
    final most = weight.fold(1.0, max);
    final base = size.height - 18;
    final step = size.width / _bins;
    for (var i = 0; i < _bins; i++) {
      // The square root keeps the quieter centuries visible.
      final height = max(2.0, sqrt(weight[i] / most) * base);
      final middle = _start + i * _years + _years ~/ 2;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(i * step + 1, base - height, step - 2, height),
          const Radius.circular(2),
        ),
        Paint()..color = _periodOf(middle) == period ? lit : bar,
      );
    }
    for (final (year, text) in const [
      (-1000, '1000 BC'),
      (-500, '500 BC'),
      (0, 'AD 1'),
      (500, 'AD 500'),
      (1000, 'AD 1000'),
    ]) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: label),
        textDirection: TextDirection.ltr,
      )..layout();
      final x = (_along(year) * size.width - painter.width / 2).clamp(
        0.0,
        size.width - painter.width,
      );
      painter.paint(canvas, Offset(x, size.height - painter.height));
      painter.dispose();
    }
  }

  @override
  bool shouldRepaint(_Chart old) =>
      old.period != period || old.lit != lit || !listEquals(old.books, books);
}
