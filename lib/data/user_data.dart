import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:sqlite3/sqlite3.dart';

import 'bible_repository.dart';

/// What the reader has attached to one verse.
class Mark {
  const Mark({
    this.highlight,
    this.bookmarked = false,
    this.note = '',
    this.folder = '',
  });

  /// Index into the highlight colours, or null when not highlighted.
  final int? highlight;
  final bool bookmarked;
  final String note;

  /// The reader's own folder for this mark; empty for none.
  final String folder;

  bool get isEmpty => highlight == null && !bookmarked && note.isEmpty;
}

/// A list the reader has made, with how many things are in it.
class ReadingList {
  const ReadingList(this.id, this.name, this.count);

  final int id;
  final String name;
  final int count;
}

/// A book, a chapter or one verse kept in a reading list.
class ListItem {
  const ListItem(this.book, [this.chapter = 0, this.verse = 0]);

  final int book;

  /// 0 for the whole book.
  final int chapter;

  /// 0 for the whole chapter.
  final int verse;

  Passage get start =>
      Passage(book, chapter == 0 ? 1 : chapter, verse == 0 ? null : verse);

  @override
  bool operator ==(Object other) =>
      other is ListItem &&
      other.book == book &&
      other.chapter == chapter &&
      other.verse == verse;

  @override
  int get hashCode => Object.hash(book, chapter, verse);
}

/// A verse being learned by heart.
class Memory {
  const Memory(this.passage, this.box, this.due);

  final Passage passage;

  /// How well it is known: the higher, the longer until it comes round again.
  final int box;

  /// The day it is next due, as a [dayNumber].
  final int due;
}

/// Days until a verse comes round again, by box.
const memoryGaps = [0, 1, 3, 7, 14, 30, 90];

/// The calendar day of [time], counted so that days can be compared.
int dayNumber(DateTime time) =>
    DateTime.utc(time.year, time.month, time.day).millisecondsSinceEpoch ~/
    Duration.millisecondsPerDay;

/// Highlights, notes, lists and progress, kept in their own database so that
/// content updates never touch them.
class UserData extends ChangeNotifier {
  UserData(this._db) {
    _db.execute(
      'CREATE TABLE IF NOT EXISTS mark('
      'book INTEGER, chapter INTEGER, verse INTEGER, highlight INTEGER, '
      'bookmarked INTEGER NOT NULL, note TEXT NOT NULL, '
      'PRIMARY KEY(book, chapter, verse))',
    );
    // Added after the first version.
    if (!_db
        .select('PRAGMA table_info(mark)')
        .any((row) => row['name'] == 'folder')) {
      _db.execute(
        "ALTER TABLE mark ADD COLUMN folder TEXT NOT NULL DEFAULT ''",
      );
    }
    _db.execute(
      'CREATE TABLE IF NOT EXISTS chapter_read('
      'book INTEGER, chapter INTEGER, at INTEGER NOT NULL, '
      'PRIMARY KEY(book, chapter))',
    );
    _db.execute(
      'CREATE TABLE IF NOT EXISTS list('
      'id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL)',
    );
    _db.execute(
      'CREATE TABLE IF NOT EXISTS item('
      'list INTEGER NOT NULL, pos INTEGER NOT NULL, book INTEGER NOT NULL, '
      'chapter INTEGER NOT NULL, verse INTEGER NOT NULL, '
      'PRIMARY KEY(list, book, chapter, verse))',
    );
    _db.execute(
      'CREATE TABLE IF NOT EXISTS memory('
      'book INTEGER, chapter INTEGER, verse INTEGER, box INTEGER NOT NULL, '
      'due INTEGER NOT NULL, PRIMARY KEY(book, chapter, verse))',
    );
    _db.execute(
      'CREATE TABLE IF NOT EXISTS step('
      'path TEXT, step INTEGER, done INTEGER NOT NULL, answer TEXT NOT NULL, '
      'PRIMARY KEY(path, step))',
    );
  }

  final Database _db;

  // Marks.

  Mark mark(Passage passage) {
    final rows = _db.select(
      'SELECT * FROM mark WHERE book = ? AND chapter = ? AND verse = ?',
      [passage.book, passage.chapter, passage.verse],
    );
    return rows.isEmpty ? const Mark() : _mark(rows.first);
  }

  /// Marks in one chapter, by verse number.
  Map<int, Mark> chapter(Passage passage) => {
    for (final row in _db.select(
      'SELECT * FROM mark WHERE book = ? AND chapter = ?',
      [passage.book, passage.chapter],
    ))
      row['verse'] as int: _mark(row),
  };

  List<(Passage, Mark)> all() => [
    for (final row in _db.select(
      'SELECT * FROM mark ORDER BY book, chapter, verse',
    ))
      (_passage(row), _mark(row)),
  ];

  /// The marks changed most recently, newest first.
  List<(Passage, Mark)> recent(int limit) => [
    // Saving replaces the row, which gives it the highest row number.
    for (final row in _db.select(
      'SELECT * FROM mark ORDER BY rowid DESC LIMIT ?',
      [limit],
    ))
      (_passage(row), _mark(row)),
  ];

  /// The folders in use, by name.
  List<String> folders() => [
    for (final row in _db.select(
      "SELECT DISTINCT folder FROM mark WHERE folder <> '' "
      'ORDER BY folder COLLATE NOCASE',
    ))
      row['folder'] as String,
  ];

  void save(Passage passage, Mark mark) {
    final key = [passage.book, passage.chapter, passage.verse];
    if (mark.isEmpty) {
      _db.execute(
        'DELETE FROM mark WHERE book = ? AND chapter = ? AND verse = ?',
        key,
      );
    } else {
      _db.execute(
        'INSERT OR REPLACE INTO mark'
        '(book, chapter, verse, highlight, bookmarked, note, folder) '
        'VALUES(?, ?, ?, ?, ?, ?, ?)',
        [
          ...key,
          mark.highlight,
          mark.bookmarked ? 1 : 0,
          mark.note,
          mark.folder,
        ],
      );
    }
    notifyListeners();
  }

  // Chapters read.

  /// When each chapter was last read, in milliseconds, by book and chapter.
  Map<(int, int), int> chaptersRead() => {
    for (final row in _db.select('SELECT * FROM chapter_read'))
      (row['book'] as int, row['chapter'] as int): row['at'] as int,
  };

  bool isRead(int book, int chapter) => _db.select(
    'SELECT 1 FROM chapter_read WHERE book = ? AND chapter = ?',
    [book, chapter],
  ).isNotEmpty;

  void markRead(int book, int chapter, {DateTime? at}) {
    _db.execute('INSERT OR REPLACE INTO chapter_read VALUES(?, ?, ?)', [
      book,
      chapter,
      (at ?? DateTime.now()).millisecondsSinceEpoch,
    ]);
    notifyListeners();
  }

  void markUnread(int book, int chapter) {
    _db.execute('DELETE FROM chapter_read WHERE book = ? AND chapter = ?', [
      book,
      chapter,
    ]);
    notifyListeners();
  }

  // Reading lists.

  List<ReadingList> lists() => [
    for (final row in _db.select(
      'SELECT list.id, list.name, COUNT(item.list) AS size FROM list '
      'LEFT JOIN item ON item.list = list.id '
      'GROUP BY list.id ORDER BY list.id',
    ))
      ReadingList(row['id'] as int, row['name'] as String, row['size'] as int),
  ];

  int createList(String name) {
    _db.execute('INSERT INTO list(name) VALUES(?)', [name]);
    final id = _db.lastInsertRowId;
    notifyListeners();
    return id;
  }

  void renameList(int list, String name) {
    _db.execute('UPDATE list SET name = ? WHERE id = ?', [name, list]);
    notifyListeners();
  }

  void deleteList(int list) {
    _db.execute('DELETE FROM item WHERE list = ?', [list]);
    _db.execute('DELETE FROM list WHERE id = ?', [list]);
    notifyListeners();
  }

  List<ListItem> items(int list) => [
    for (final row in _db.select(
      'SELECT * FROM item WHERE list = ? ORDER BY pos',
      [list],
    ))
      ListItem(row['book'] as int, row['chapter'] as int, row['verse'] as int),
  ];

  /// Puts [item] at the end of a list, unless it is there already.
  void addItem(int list, ListItem item) {
    _db.execute(
      'INSERT OR IGNORE INTO item VALUES(?, '
      '(SELECT IFNULL(MAX(pos), -1) + 1 FROM item WHERE list = ?), ?, ?, ?)',
      [list, list, item.book, item.chapter, item.verse],
    );
    notifyListeners();
  }

  void removeItem(int list, ListItem item) {
    _db.execute(
      'DELETE FROM item WHERE list = ? AND book = ? AND chapter = ? '
      'AND verse = ?',
      [list, item.book, item.chapter, item.verse],
    );
    notifyListeners();
  }

  /// Saves the order of a list's items.
  void reorder(int list, List<ListItem> ordered) {
    for (final (pos, item) in ordered.indexed) {
      _db.execute(
        'UPDATE item SET pos = ? WHERE list = ? AND book = ? '
        'AND chapter = ? AND verse = ?',
        [pos, list, item.book, item.chapter, item.verse],
      );
    }
    notifyListeners();
  }

  // Verses learned by heart.

  List<Memory> memories() => [
    for (final row in _db.select(
      'SELECT * FROM memory ORDER BY due, book, chapter, verse',
    ))
      Memory(_passage(row), row['box'] as int, row['due'] as int),
  ];

  bool isLearning(Passage passage) => _db.select(
    'SELECT 1 FROM memory WHERE book = ? AND chapter = ? AND verse = ?',
    [passage.book, passage.chapter, passage.verse],
  ).isNotEmpty;

  /// Starts learning a verse, due at once.
  void learn(Passage passage, {DateTime? now}) {
    _db.execute('INSERT OR IGNORE INTO memory VALUES(?, ?, ?, 0, ?)', [
      passage.book,
      passage.chapter,
      passage.verse,
      dayNumber(now ?? DateTime.now()),
    ]);
    notifyListeners();
  }

  void forget(Passage passage) {
    _db.execute(
      'DELETE FROM memory WHERE book = ? AND chapter = ? AND verse = ?',
      [passage.book, passage.chapter, passage.verse],
    );
    notifyListeners();
  }

  /// Moves a verse on after practice: further away when [knew], else back to
  /// the start.
  void practised(Memory memory, {required bool knew, DateTime? now}) {
    final box = knew ? (memory.box + 1).clamp(0, memoryGaps.length - 1) : 0;
    _db.execute(
      'UPDATE memory SET box = ?, due = ? '
      'WHERE book = ? AND chapter = ? AND verse = ?',
      [
        box,
        dayNumber(now ?? DateTime.now()) + memoryGaps[box],
        memory.passage.book,
        memory.passage.chapter,
        memory.passage.verse,
      ],
    );
    notifyListeners();
  }

  // Study paths.

  /// The steps of a path that have been finished or answered.
  Map<int, ({bool done, String answer})> steps(String path) => {
    for (final row in _db.select('SELECT * FROM step WHERE path = ?', [path]))
      row['step'] as int: (
        done: row['done'] == 1,
        answer: row['answer'] as String,
      ),
  };

  void saveStep(String path, int step, {bool? done, String? answer}) {
    final now = steps(path)[step];
    _db.execute('INSERT OR REPLACE INTO step VALUES(?, ?, ?, ?)', [
      path,
      step,
      (done ?? now?.done ?? false) ? 1 : 0,
      answer ?? now?.answer ?? '',
    ]);
    notifyListeners();
  }

  /// The paths with a step finished or written in.
  Set<String> startedPaths() => {
    for (final row in _db.select(
      "SELECT DISTINCT path FROM step WHERE done = 1 OR answer <> ''",
    ))
      row['path'] as String,
  };

  /// Every written answer, by path and step.
  List<(String, int, String)> answers() => [
    for (final row in _db.select(
      "SELECT * FROM step WHERE answer <> '' ORDER BY path, step",
    ))
      (row['path'] as String, row['step'] as int, row['answer'] as String),
  ];

  /// How many things here would be lost with the phone.
  int get kept =>
      _db
              .select(
                'SELECT (SELECT COUNT(*) FROM mark) + '
                '(SELECT COUNT(*) FROM item) + (SELECT COUNT(*) FROM memory) '
                "+ (SELECT COUNT(*) FROM step WHERE answer <> '') AS size",
              )
              .first['size']
          as int;

  // Backups.

  /// Everything here, as a map that [restore] can read back. The marks keep
  /// the shape that older versions read.
  Map<String, Object?> export() => {
    'geckoBible': 1,
    'marks': [
      for (final (passage, mark) in all())
        [
          passage.book,
          passage.chapter,
          passage.verse,
          mark.highlight,
          mark.bookmarked,
          mark.note,
        ],
    ],
    'folders': [
      for (final (passage, mark) in all())
        if (mark.folder.isNotEmpty)
          [passage.book, passage.chapter, passage.verse, mark.folder],
    ],
    'read': [
      for (final MapEntry(key: (book, chapter), value: at)
          in chaptersRead().entries)
        [book, chapter, at],
    ],
    'lists': [
      for (final list in lists())
        {
          'name': list.name,
          'items': [
            for (final item in items(list.id))
              [item.book, item.chapter, item.verse],
          ],
        },
    ],
    'memory': [
      for (final each in memories())
        [
          each.passage.book,
          each.passage.chapter,
          each.passage.verse,
          each.box,
          each.due,
        ],
    ],
    'steps': [
      for (final row in _db.select('SELECT * FROM step ORDER BY path, step'))
        [row['path'], row['step'], row['done'], row['answer']],
    ],
  };

  String backup() => jsonEncode(export());

  /// Adds what a backup holds, replacing marks on the same verses. Returns how
  /// many marks and lists were read; throws [FormatException] without changing
  /// anything if the text is not a backup.
  ///
  /// With [replace], what is here becomes exactly what the backup holds, as
  /// sync between devices needs: lists keep their place when their name is
  /// kept.
  ({int marks, int lists}) restore(String text, {bool replace = false}) {
    final data = jsonDecode(text);
    if (data is! Map || data['geckoBible'] != 1 || data['marks'] is! List) {
      throw const FormatException('Not a Branded 4 Life backup');
    }
    // Everything is checked before anything is changed.
    Never damaged() => throw const FormatException('Damaged backup');
    List<Object?> entries(String key) => switch (data[key]) {
      null => const [],
      final List<Object?> list => list,
      _ => damaged(),
    };
    final folders = <String, String>{};
    for (final entry in entries('folders')) {
      if (entry case [int book, int chapter, int verse, String folder]) {
        folders['$book.$chapter.$verse'] = folder;
      } else {
        damaged();
      }
    }
    final marks = <(Passage, Mark)>[];
    for (final entry in entries('marks')) {
      if (entry case [
        int book,
        int chapter,
        int verse,
        int? highlight,
        bool bookmarked,
        String note,
      ] when highlight == null || (highlight >= 0 && highlight < 4)) {
        marks.add((
          Passage(book, chapter, verse),
          Mark(
            highlight: highlight,
            bookmarked: bookmarked,
            note: note,
            folder: folders['$book.$chapter.$verse'] ?? '',
          ),
        ));
      } else {
        damaged();
      }
    }
    final read = <List<int>>[
      for (final entry in entries('read'))
        if (entry case [int book, int chapter, int at])
          [book, chapter, at]
        else
          damaged(),
    ];
    final lists = <(String, List<ListItem>)>[
      for (final entry in entries('lists'))
        if (entry case {'name': String name, 'items': List<Object?> items})
          (
            name,
            [
              for (final item in items)
                if (item case [int book, int chapter, int verse])
                  ListItem(book, chapter, verse)
                else
                  damaged(),
            ],
          )
        else
          damaged(),
    ];
    final memory = <List<int>>[
      for (final entry in entries('memory'))
        if (entry case [
          int book,
          int chapter,
          int verse,
          int box,
          int due,
        ] when box >= 0 && box < memoryGaps.length)
          [book, chapter, verse, box, due]
        else
          damaged(),
    ];
    final steps = <(String, int, bool, String)>[
      for (final entry in entries('steps'))
        if (entry case [String path, int step, int done, String answer])
          (path, step, done == 1, answer)
        else
          damaged(),
    ];

    _db.execute('BEGIN');
    try {
      if (replace) {
        for (final table in ['mark', 'chapter_read', 'memory', 'step']) {
          _db.execute('DELETE FROM $table');
        }
        final names = {for (final (name, _) in lists) name};
        for (final list in this.lists()) {
          if (names.contains(list.name)) {
            _db.execute('DELETE FROM item WHERE list = ?', [list.id]);
          } else {
            deleteList(list.id);
          }
        }
      }
      for (final (passage, mark) in marks) {
        if (mark.isEmpty && mark.folder.isNotEmpty) {
          // Kept in a folder only, as the website can keep it.
          _db.execute(
            'INSERT OR REPLACE INTO mark'
            '(book, chapter, verse, highlight, bookmarked, note, folder) '
            "VALUES(?, ?, ?, NULL, 0, '', ?)",
            [passage.book, passage.chapter, passage.verse, mark.folder],
          );
        } else {
          save(passage, mark);
        }
      }
      for (final row in read) {
        _db.execute('INSERT OR IGNORE INTO chapter_read VALUES(?, ?, ?)', row);
      }
      for (final (name, items) in lists) {
        // A list of the same name gains what it was missing.
        final id =
            this.lists().where((each) => each.name == name).firstOrNull?.id ??
            createList(name);
        for (final item in items) {
          addItem(id, item);
        }
      }
      for (final row in memory) {
        _db.execute('INSERT OR REPLACE INTO memory VALUES(?, ?, ?, ?, ?)', row);
      }
      for (final (path, step, done, answer) in steps) {
        saveStep(path, step, done: done, answer: answer);
      }
      _db.execute('COMMIT');
    } catch (_) {
      _db.execute('ROLLBACK');
      rethrow;
    }
    notifyListeners();
    return (marks: marks.length, lists: lists.length);
  }

  Passage _passage(Row row) =>
      Passage(row['book'] as int, row['chapter'] as int, row['verse'] as int);

  Mark _mark(Row row) => Mark(
    highlight: row['highlight'] as int?,
    bookmarked: row['bookmarked'] == 1,
    note: row['note'] as String,
    folder: row['folder'] as String,
  );

  void close() {
    _db.close();
    super.dispose();
  }
}
