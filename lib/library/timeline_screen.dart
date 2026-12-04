import 'package:flutter/material.dart';

import '../data/bible_repository.dart';
import '../data/sections.dart';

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

/// Every book in the order it was probably written. Pops with a [Passage].
class TimelineScreen extends StatefulWidget {
  const TimelineScreen({super.key, required this.repository});

  final BibleRepository repository;

  @override
  State<TimelineScreen> createState() => _TimelineScreenState();
}

class _TimelineScreenState extends State<TimelineScreen> {
  Canon? canon;

  static const _start = -1000, _end = 1000;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dated = widget.repository.books.where((b) => b.from != null).toList()
      ..sort((a, b) {
        final difference = (a.from! + a.to!) - (b.from! + b.to!);
        return difference != 0 ? difference : a.id - b.id;
      });
    final rows = <Object>[];
    var period = -1;
    for (final book in dated) {
      final middle = (book.from! + book.to!) ~/ 2;
      final next = _periods.indexWhere((p) => middle < p.$1);
      if (next != period) {
        period = next;
        rows.add(_periods[next].$2);
      }
      rows.add(book);
    }
    final undated = widget.repository.books.where((b) => b.from == null);
    if (undated.isNotEmpty) {
      rows
        ..add('Date unknown or disputed')
        ..addAll(undated);
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Timeline')),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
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
          Expanded(
            child: ListView.builder(
              padding: EdgeInsets.fromLTRB(
                16,
                8,
                16,
                MediaQuery.paddingOf(context).bottom + 16,
              ),
              itemCount: rows.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return Text(
                    '$dateNote Each bar runs from 1000 BC to AD 1000.',
                    style: theme.textTheme.bodySmall,
                  );
                }
                final row = rows[index - 1];
                if (row is String) {
                  return Padding(
                    padding: const EdgeInsets.only(top: 20, bottom: 6),
                    child: Text(
                      row,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  );
                }
                return _row(row as Book);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(Book book) {
    final scheme = Theme.of(context).colorScheme;
    final included = canon == null || book.inCanon(canon!);
    double along(int year) =>
        ((year - _start) / (_end - _start)).clamp(0.0, 1.0);
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 300),
      opacity: included ? 1 : 0.3,
      child: InkWell(
        onTap: () => Navigator.of(context).pop(Passage(book.id, 1)),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                book.name,
                style: const TextStyle(fontFamily: 'Spectral', fontSize: 17),
              ),
              Text(book.date, style: Theme.of(context).textTheme.bodySmall),
              if (book.from != null) ...[
                const SizedBox(height: 4),
                SizedBox(
                  height: 6,
                  child: LayoutBuilder(
                    builder: (context, box) {
                      final left = along(book.from!) * box.maxWidth;
                      final width = (along(book.to!) * box.maxWidth - left)
                          .clamp(4.0, box.maxWidth);
                      return Stack(
                        children: [
                          Positioned.fill(
                            child: ColoredBox(color: scheme.surfaceContainer),
                          ),
                          Positioned(
                            left: left,
                            width: width,
                            top: 0,
                            bottom: 0,
                            child: ColoredBox(color: scheme.primary),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
