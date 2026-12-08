import 'dart:convert';
import 'dart:io' show gzip;

import 'package:flutter/services.dart';

/// A place in the text, by book code, such as ("GEN", 5, 1).
class ChartPlace {
  const ChartPlace(this.code, this.chapter, this.verse);

  final String code;
  final int chapter;
  final int verse;
}

/// One line of a family tree: a person with a note and where to read of
/// them, or a heading that starts a new stretch of the list.
class TreeRow {
  const TreeRow({
    this.heading,
    this.depth = 0,
    this.name = '',
    this.note = '',
    this.place,
  });

  /// Set for a heading; the other fields are then unused.
  final String? heading;

  /// How far the line is indented. A branch indents; a single line does not.
  final int depth;
  final String name;
  final String note;
  final ChartPlace? place;
}

class FamilyTree {
  const FamilyTree({
    required this.id,
    required this.title,
    required this.under,
    required this.intro,
    required this.rows,
  });

  final String id;
  final String title;
  final String under;
  final String intro;
  final List<TreeRow> rows;

  /// The people in the tree, not counting headings.
  int get people => rows.where((row) => row.heading == null).length;
}

/// One box of a table: words, and sometimes a place to read.
class ChartCell {
  const ChartCell(this.text, [this.place]);

  final String text;
  final ChartPlace? place;

  bool get isEmpty => text.isEmpty && place == null;
}

class ChartGroup {
  const ChartGroup({required this.title, required this.rows});

  final String title;
  final List<List<ChartCell>> rows;
}

class ChartTable {
  const ChartTable({
    required this.id,
    required this.title,
    required this.under,
    required this.intro,
    required this.columns,
    required this.chips,
    required this.groups,
  });

  final String id;
  final String title;
  final String under;
  final String intro;
  final List<String> columns;

  /// True when each place is shown as a button named by its column, as in
  /// the Gospels side by side.
  final bool chips;
  final List<ChartGroup> groups;

  int get rows => groups.fold(0, (sum, group) => sum + group.rows.length);
}

/// The family trees and tables, read from a file inside the app.
class Charts {
  const Charts._(this.trees, this.tables);

  final List<FamilyTree> trees;
  final List<ChartTable> tables;

  static Charts? _loaded;

  /// Reads the file once, then keeps it for the rest of the session.
  static Future<Charts> load([AssetBundle? bundle]) async {
    final loaded = _loaded;
    if (loaded != null) return loaded;
    final data = await (bundle ?? rootBundle).load('assets/charts.json.gz');
    return _loaded = parse(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    );
  }

  static Charts parse(List<int> packed) {
    final map = jsonDecode(utf8.decode(gzip.decode(packed))) as Map;
    return Charts._(
      [
        for (final tree in map['trees'] as List)
          FamilyTree(
            id: (tree as Map)['id'] as String,
            title: tree['title'] as String,
            under: tree['under'] as String,
            intro: tree['intro'] as String,
            rows: [for (final row in tree['rows'] as List) _row(row as Map)],
          ),
      ],
      [
        for (final table in map['tables'] as List)
          ChartTable(
            id: (table as Map)['id'] as String,
            title: table['title'] as String,
            under: table['under'] as String,
            intro: table['intro'] as String,
            columns: [for (final c in table['columns'] as List) c as String],
            chips: table['chips'] as bool,
            groups: [
              for (final group in table['groups'] as List)
                ChartGroup(
                  title: (group as Map)['title'] as String,
                  rows: [
                    for (final row in group['rows'] as List)
                      [for (final cell in row as List) _cell(cell)],
                  ],
                ),
            ],
          ),
      ],
    );
  }

  static ChartPlace? _place(List? parts) => parts == null || parts.isEmpty
      ? null
      : ChartPlace(parts[0] as String, parts[1] as int, parts[2] as int);

  static TreeRow _row(Map row) {
    if (row.containsKey('h')) return TreeRow(heading: row['h'] as String);
    return TreeRow(
      depth: row['d'] as int,
      name: row['n'] as String,
      note: row['t'] as String,
      place: _place(row['r'] as List?),
    );
  }

  static ChartCell _cell(Object? cell) {
    if (cell is String) return ChartCell(cell);
    final parts = cell as List;
    return ChartCell(parts[0] as String, _place(parts.sublist(1)));
  }

  FamilyTree? tree(String id) {
    for (final tree in trees) {
      if (tree.id == id) return tree;
    }
    return null;
  }

  ChartTable? table(String id) {
    for (final table in tables) {
      if (table.id == id) return table;
    }
    return null;
  }
}
