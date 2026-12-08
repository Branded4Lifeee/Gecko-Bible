import 'package:flutter/material.dart';

import '../data/bible_repository.dart';
import '../data/charts.dart';
import '../theme.dart';
import '../ui/gallery.dart';

/// The passage a chart place points at, or null if the book is not here.
Passage? chartPassage(BibleRepository repository, ChartPlace place) {
  for (final book in repository.books) {
    if (book.code == place.code) {
      return Passage(book.id, place.chapter, place.verse);
    }
  }
  return null;
}

/// How a place reads, such as "1 Kings 14:21" or "Philemon 1".
String chartReference(BibleRepository repository, ChartPlace place) {
  for (final book in repository.books) {
    if (book.code == place.code) {
      return book.chapters == 1
          ? '${book.name} ${place.verse}'
          : '${book.name} ${place.chapter}:${place.verse}';
    }
  }
  return place.code;
}

/// Family trees and reference tables: kings, judges, tribes, feasts, Paul's
/// journeys, the Gospels side by side and more. Pops with a [Passage] when
/// one is chosen.
class ChartsScreen extends StatefulWidget {
  const ChartsScreen({super.key, required this.repository});

  final BibleRepository repository;

  @override
  State<ChartsScreen> createState() => _ChartsScreenState();
}

class _ChartsScreenState extends State<ChartsScreen> {
  late final Future<Charts> loading = Charts.load();

  Future<void> _open(Widget screen) async {
    final picked = await Navigator.of(
      context,
    ).push<Passage>(MaterialPageRoute(builder: (_) => screen));
    if (picked != null && mounted) Navigator.of(context).pop(picked);
  }

  Widget _heading(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 20, 20, 6),
    child: Semantics(
      header: true,
      child: Text(
        text,
        style: TextStyle(
          color: Theme.of(context).colorScheme.primary,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return GalleryScaffold(
      title: 'Charts and family trees',
      art: heroArt(63),
      body: SingleChildScrollView(
        padding: EdgeInsets.only(
          bottom: MediaQuery.paddingOf(context).bottom + 20,
        ),
        child: FutureBuilder<Charts>(
          future: loading,
          builder: (context, snapshot) {
            final charts = snapshot.data;
            if (charts == null) {
              return const Padding(
                padding: EdgeInsets.all(40),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _heading(context, 'Family trees'),
                for (final (index, tree) in charts.trees.indexed)
                  GalleryRow(
                    title: tree.title,
                    under: tree.under,
                    line: index > 0,
                    onTap: () => _open(
                      FamilyTreeScreen(
                        repository: widget.repository,
                        tree: tree,
                      ),
                    ),
                  ),
                _heading(context, 'Charts'),
                for (final (index, table) in charts.tables.indexed)
                  GalleryRow(
                    title: table.title,
                    under: table.under,
                    line: index > 0,
                    onTap: () => _open(
                      ChartTableScreen(
                        repository: widget.repository,
                        table: table,
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

Widget _intro(BuildContext context, String text) => Padding(
  padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
  child: Text(
    text,
    style: const TextStyle(fontFamily: serif, fontSize: 17, height: 1.55),
  ),
);

/// One family tree. A single line of descent runs straight down; a branch
/// indents. Tap a person to read where they are named.
class FamilyTreeScreen extends StatelessWidget {
  const FamilyTreeScreen({
    super.key,
    required this.repository,
    required this.tree,
  });

  final BibleRepository repository;
  final FamilyTree tree;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final line = theme.colorScheme.outlineVariant;
    return GalleryScaffold(
      title: tree.title,
      body: SingleChildScrollView(
        padding: EdgeInsets.only(
          bottom: MediaQuery.paddingOf(context).bottom + 24,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _intro(context, tree.intro),
            for (final row in tree.rows)
              if (row.heading != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
                  child: Semantics(
                    header: true,
                    child: Text(row.heading!, style: galleryTitle(context, 20)),
                  ),
                )
              else
                _person(context, row, line),
          ],
        ),
      ),
    );
  }

  Widget _person(BuildContext context, TreeRow row, Color line) {
    final theme = Theme.of(context);
    final place = row.place;
    final passage = place == null ? null : chartPassage(repository, place);
    return Padding(
      padding: EdgeInsets.only(left: 26.0 + row.depth * 22, right: 16),
      child: Container(
        decoration: BoxDecoration(
          border: Border(left: BorderSide(color: line, width: 2)),
        ),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: -6,
              top: 17,
              child: Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary,
                  shape: BoxShape.circle,
                ),
              ),
            ),
            InkWell(
              onTap: passage == null
                  ? null
                  : () => Navigator.of(context).pop(passage),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 8, 4, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      row.name,
                      style: const TextStyle(
                        fontFamily: serif,
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (row.note.isNotEmpty)
                      Text(row.note, style: const TextStyle(height: 1.4)),
                    if (place != null)
                      Text(
                        chartReference(repository, place),
                        style: TextStyle(
                          color: theme.colorScheme.primary,
                          fontSize: 13,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One table. Each row is a block: its first box is the title, the rest are
/// labeled by their column, and a place can be tapped to read it.
class ChartTableScreen extends StatelessWidget {
  const ChartTableScreen({
    super.key,
    required this.repository,
    required this.table,
  });

  final BibleRepository repository;
  final ChartTable table;

  Widget _link(BuildContext context, ChartCell cell, {String? prefix}) {
    final place = cell.place!;
    final passage = chartPassage(repository, place);
    final label = prefix == null ? cell.text : '$prefix ${cell.text}';
    final color = Theme.of(context).colorScheme.primary;
    return InkWell(
      onTap: passage == null ? null : () => Navigator.of(context).pop(passage),
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
        child: Text(
          label,
          style: TextStyle(color: color, fontWeight: FontWeight.w500),
        ),
      ),
    );
  }

  Widget _row(BuildContext context, List<ChartCell> cells, bool first) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final details = <Widget>[];
    final links = <Widget>[];
    for (var i = 1; i < cells.length; i++) {
      final cell = cells[i];
      if (cell.isEmpty) continue;
      if (table.chips) {
        links.add(_link(context, cell, prefix: table.columns[i]));
        continue;
      }
      final last = i == cells.length - 1;
      if (last && cell.place != null) {
        links.add(_link(context, cell));
        continue;
      }
      details.add(
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '${table.columns[i]}: ',
                  style: TextStyle(color: muted),
                ),
                TextSpan(text: cell.text),
                if (cell.place != null) const TextSpan(text: '  '),
              ],
            ),
            style: const TextStyle(height: 1.4),
          ),
        ),
      );
      if (cell.place != null) details.add(_link(context, cell));
    }
    return Container(
      decoration: BoxDecoration(
        border: first
            ? null
            : Border(top: BorderSide(color: theme.colorScheme.outlineVariant)),
      ),
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            cells.first.text,
            style: const TextStyle(
              fontFamily: serif,
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
          ...details,
          if (links.isNotEmpty)
            Wrap(spacing: 14, runSpacing: 0, children: links),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GalleryScaffold(
      title: table.title,
      body: SingleChildScrollView(
        padding: EdgeInsets.only(
          bottom: MediaQuery.paddingOf(context).bottom + 24,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _intro(context, table.intro),
            for (final group in table.groups) ...[
              if (group.title.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 4),
                  child: Semantics(
                    header: true,
                    child: Text(group.title, style: galleryTitle(context, 20)),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (index, row) in group.rows.indexed)
                      _row(context, row, index == 0),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
