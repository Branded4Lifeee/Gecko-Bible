/// Joining the work of two devices for sync, as the website joins it
/// (web/src/lib/user/merge.ts and backup.ts), so both write the same copy.
/// Each device keeps the copy both sides last agreed on (the base). A thing
/// changed on one side only takes that side's change, deletions included. A
/// thing changed on both sides is joined: two different notes on the same
/// verse are both kept, one under the other, and an edit always wins over a
/// deletion. So nothing typed on either device is lost.
library;

import 'dart:convert';
import 'dart:math';

/// Values are kept as plain JSON (lists, maps, numbers, strings), in the
/// order the website keeps them, so two copies of the same work compare
/// equal.
typedef Json = Object?;

/// Everything a backup holds, checked.
class BackupData {
  BackupData({
    List<Map<String, Object?>>? marks,
    List<List<int>>? read,
    List<Map<String, Object?>>? lists,
    List<List<int>>? memory,
    List<List<Object?>>? steps,
    Map<String, List<int>>? plans,
    List<Map<String, Object?>>? ownPlans,
    List<String>? following,
    this.activePlan,
    this.vocab = '',
    List<Map<String, Object?>>? sermons,
    List<Map<String, Object?>>? prayers,
    this.studies,
  }) : marks = marks ?? [],
       read = read ?? [],
       lists = lists ?? [],
       memory = memory ?? [],
       steps = steps ?? [],
       plans = plans ?? {},
       ownPlans = ownPlans ?? [],
       following = following ?? [],
       sermons = sermons ?? [],
       prayers = prayers ?? [];

  /// {book, chapter, verse, mark: {highlight, bookmarked, note, folder}}.
  final List<Map<String, Object?>> marks;

  /// [book, chapter, at].
  final List<List<int>> read;

  /// {name, items: [[book, chapter, verse]]}.
  final List<Map<String, Object?>> lists;

  /// [book, chapter, verse, box, due].
  final List<List<int>> memory;

  /// [path, step, done (bool), answer].
  final List<List<Object?>> steps;
  final Map<String, List<int>> plans;

  /// {key, title, days, chapters: [[book, chapter]]}.
  final List<Map<String, Object?>> ownPlans;
  final List<String> following;
  final String? activePlan;
  final String vocab;

  /// {id, title, date, text, at}.
  final List<Map<String, Object?>> sermons;

  /// {id, text, date, answered, note, at}: the website's prayer journal.
  final List<Map<String, Object?>> prayers;

  /// {id, title, intro, steps, share, from, step, at}: studies made or
  /// followed. Null when the copy has no list at all (written by a version
  /// without studies), which must not count as deleting them.
  final List<Map<String, Object?>>? studies;
}

const _highlights = 4;
const _memoryBoxes = 7;
const _vocabTop = 5;

Never _damaged() => throw const FormatException('Damaged backup');

List<Object?> _list(Map<Object?, Object?> data, String key) =>
    switch (data[key]) {
      null => const [],
      final List<Object?> list => list,
      _ => _damaged(),
    };

bool _ints(Object? v, int length) =>
    v is List && v.length == length && v.every((x) => x is int);

/// Reads a backup's text. Throws [FormatException] if it is not a whole,
/// sound backup.
BackupData readBackup(String text) {
  final Object? data;
  try {
    data = jsonDecode(text);
  } on FormatException {
    throw const FormatException('Not a Branded 4 Life backup');
  }
  if (data is! Map || data['geckoBible'] != 1 || data['marks'] is! List) {
    throw const FormatException('Not a Branded 4 Life backup');
  }

  final ownPlans = [
    for (final e in _list(data, 'ownPlans'))
      if (e case {
        'key': final String key,
        'title': final String title,
        'days': final int days,
        'chapters': final List<Object?> chapters,
      } when key.startsWith('own.') && days > 0)
        <String, Object?>{
          'key': key,
          'title': title,
          'days': days,
          'chapters': [
            for (final c in chapters)
              if (_ints(c, 2)) [...(c as List).cast<int>()] else _damaged(),
          ],
        }
      else
        _damaged(),
  ];

  final savedPlans = data['plans'] ?? const <String, Object?>{};
  if (savedPlans is! Map) _damaged();
  final plans = <String, List<int>>{};
  for (final MapEntry(:key, :value) in savedPlans.entries) {
    if (key is! String || value is! List || value.any((x) => x is! int)) {
      _damaged();
    }
    plans[key] = [
      for (final x in value.cast<int>())
        if (x >= 0) x,
    ];
  }

  final folders = <String, String>{};
  for (final e in _list(data, 'folders')) {
    if (e case [final int b, final int c, final int v, final String folder]) {
      folders['$b.$c.$v'] = folder;
    } else {
      _damaged();
    }
  }

  final marks = [
    for (final e in _list(data, 'marks'))
      if (e case [
        final int book,
        final int chapter,
        final int verse,
        final int? highlight,
        final bool bookmarked,
        final String note,
      ] when highlight == null || (highlight >= 0 && highlight < _highlights))
        <String, Object?>{
          'book': book,
          'chapter': chapter,
          'verse': verse,
          'mark': <String, Object?>{
            'highlight': highlight,
            'bookmarked': bookmarked,
            'note': note,
            'folder': folders['$book.$chapter.$verse'] ?? '',
          },
        }
      else
        _damaged(),
  ];

  final read = [
    for (final e in _list(data, 'read'))
      if (_ints(e, 3)) [...(e as List).cast<int>()] else _damaged(),
  ];

  final lists = [
    for (final e in _list(data, 'lists'))
      if (e case {
        'name': final String name,
        'items': final List<Object?> items,
      })
        <String, Object?>{
          'name': name,
          'items': [
            for (final i in items)
              if (_ints(i, 3)) [...(i as List).cast<int>()] else _damaged(),
          ],
        }
      else
        _damaged(),
  ];

  final memory = [
    for (final e in _list(data, 'memory'))
      if (_ints(e, 5) &&
          (e as List)[3] as int >= 0 &&
          e[3] as int < _memoryBoxes)
        [...e.cast<int>()]
      else
        _damaged(),
  ];

  final steps = [
    for (final e in _list(data, 'steps'))
      if (e case [
        final String path,
        final int step,
        final int done,
        final String answer,
      ])
        <Object?>[path, step, done == 1, answer]
      else
        _damaged(),
  ];

  final following = [
    if (data['following'] case final List<Object?> keys)
      for (final k in keys)
        if (k is String) k,
  ];
  final activePlan = data['activePlan'] is String
      ? data['activePlan'] as String
      : null;
  final vocab = data['vocab'] is String ? data['vocab'] as String : '';

  final sermons = [
    if (data['sermons'] case final List<Object?> all)
      for (final e in all)
        if (e case {
          'id': final String id,
          'title': final String title,
          'text': final String text,
          'at': final int at,
        })
          <String, Object?>{
            'id': id,
            'title': title,
            'date': e['date'] is String ? e['date'] : '',
            'text': text,
            'at': at,
          },
  ];

  final prayers = [
    if (data['prayers'] case final List<Object?> all)
      for (final e in all)
        if (e case {
          'id': final String id,
          'text': final String text,
          'at': final int at,
        })
          <String, Object?>{
            'id': id,
            'text': text,
            'date': e['date'] is String ? e['date'] : '',
            'answered': e['answered'] is String ? e['answered'] : '',
            'note': e['note'] is String ? e['note'] : '',
            'at': at,
          },
  ];

  final studies = data['studies'] is List
      ? [
          for (final e in data['studies'] as List)
            if (e case {
              'id': final String id,
              'title': final String title,
              'steps': final List<Object?> parts,
              'at': final int at,
            })
              <String, Object?>{
                'id': id,
                'title': title,
                'intro': e['intro'] is String ? e['intro'] : '',
                'steps': [
                  for (final x in parts)
                    if (x case [
                      final int _,
                      final int _,
                      final int _,
                      final int _,
                      final int _,
                      final String _,
                    ])
                      x,
                ],
                'share': e['share'] is String ? e['share'] : '',
                'from': e['from'] is String ? e['from'] : '',
                'step': e['step'] is int ? e['step'] : 0,
                'at': at,
              },
        ]
      : null;

  return BackupData(
    marks: marks,
    read: read,
    lists: lists,
    memory: memory,
    steps: steps,
    plans: plans,
    ownPlans: ownPlans,
    following: following,
    activePlan: activePlan,
    vocab: vocab,
    sermons: sermons,
    prayers: prayers,
    studies: studies,
  );
}

int _verseOrder(Map<String, Object?> x, Map<String, Object?> y) {
  int n(Map<String, Object?> m, String k) => m[k] as int;
  final b = n(x, 'book').compareTo(n(y, 'book'));
  if (b != 0) return b;
  final c = n(x, 'chapter').compareTo(n(y, 'chapter'));
  return c != 0 ? c : n(x, 'verse').compareTo(n(y, 'verse'));
}

/// Writes a backup's text in the app's shape, as the website writes it.
String writeBackup(BackupData b) {
  final sorted = [...b.marks]..sort(_verseOrder);
  Map<String, Object?> mark(Map<String, Object?> m) =>
      m['mark'] as Map<String, Object?>;
  final data = <String, Object?>{
    'geckoBible': 1,
    'marks': [
      for (final m in sorted)
        [
          m['book'],
          m['chapter'],
          m['verse'],
          mark(m)['highlight'],
          mark(m)['bookmarked'],
          mark(m)['note'],
        ],
    ],
    'folders': [
      for (final m in sorted)
        if ((mark(m)['folder'] as String).isNotEmpty)
          [m['book'], m['chapter'], m['verse'], mark(m)['folder']],
    ],
    'read': b.read,
    'lists': b.lists,
    'memory': b.memory,
    'steps': [
      for (final s in b.steps) [s[0], s[1], s[2] == true ? 1 : 0, s[3]],
    ],
    'plans': {
      for (final MapEntry(:key, :value) in b.plans.entries)
        if (value.isNotEmpty) key: [...value]..sort(),
    },
    'ownPlans': b.ownPlans,
    'following': b.following,
    'activePlan': b.activePlan,
  };
  if (b.vocab.isNotEmpty) data['vocab'] = b.vocab;
  if (b.sermons.isNotEmpty) data['sermons'] = b.sermons;
  if (b.prayers.isNotEmpty) data['prayers'] = b.prayers;
  // Always written, even empty, as the website does.
  data['studies'] = b.studies ?? const <Map<String, Object?>>[];
  return jsonEncode(data);
}

Map<String, (int, int)> _parseVocab(String saved) {
  final out = <String, (int, int)>{};
  for (final piece in saved.split(';')) {
    final parts = piece.split(',');
    if (parts.length != 3 || parts[0].isEmpty) continue;
    final box = int.tryParse(parts[1]);
    final due = int.tryParse(parts[2]);
    if (box == null || due == null || box < 1 || box > _vocabTop) continue;
    out[parts[0]] = (box, due);
  }
  return out;
}

/// Keeps the further-along entry of each learning card.
String mergeVocab(String mine, String theirs) {
  final states = _parseVocab(mine);
  for (final MapEntry(:key, :value) in _parseVocab(theirs).entries) {
    final m = states[key];
    if (m == null || value.$1 > m.$1) states[key] = value;
  }
  return [
    for (final MapEntry(:key, value: (box, due)) in states.entries)
      '$key,$box,$due',
  ].join(';');
}

bool _same(Json a, Json b) => jsonEncode(a) == jsonEncode(b);

/// Two versions of a piece of writing, both kept unless one already holds the
/// other.
String joinText(String a, String b) {
  if (a.trim().isEmpty) return b;
  if (b.trim().isEmpty) return a;
  if (a.contains(b)) return a;
  if (b.contains(a)) return b;
  return '$a\n\n$b';
}

/// One field changed on one side takes that side; changed on both takes
/// [pick] (the local one unless told).
T _field<T>(T? b, bool hasBase, T l, T r, [T Function(T l, T r)? pick]) {
  if (_same(l, r)) return l;
  if (hasBase && _same(l, b)) return r;
  if (hasBase && _same(r, b)) return l;
  return pick == null ? l : pick(l, r);
}

String _text(String? b, bool hasBase, String l, String r) =>
    _field<String>(b, hasBase, l, r, joinText);

class _Joined {
  var conflicts = 0;
}

/// The three-way join of keyed things. Keys come out in the remote order, then
/// the local ones the remote does not have.
Map<String, T> _keyed<T extends Object>(
  Map<String, T> base,
  Map<String, T> local,
  Map<String, T> remote,
  T Function(T l, T r, T? b) both,
  _Joined j,
) {
  final out = <String, T>{};
  final keys = {...remote.keys, ...local.keys, ...base.keys};
  for (final k in keys) {
    final b = base[k];
    final l = local[k];
    final r = remote[k];
    T? v;
    if (_same(l, r)) {
      v = l;
    } else if (_same(l, b)) {
      v = r;
    } else if (_same(r, b)) {
      v = l;
    } else if (l == null) {
      // Deleted on one side and changed on the other: keep the change.
      v = r;
    } else if (r == null) {
      v = l;
    } else {
      v = both(l, r, b);
      if (!_same(v, l) && !_same(v, r)) j.conflicts++;
    }
    if (v != null) out[k] = v;
  }
  return out;
}

/// A three-way join of sets, in the remote order and then the local additions.
List<T> _set<T>(List<T> base, List<T> local, List<T> remote) {
  String key(T t) => jsonEncode(t);
  final b = {for (final t in base) key(t)};
  final l = {for (final t in local) key(t): t};
  final r = {for (final t in remote) key(t): t};
  return [
    for (final MapEntry(:key, :value) in r.entries)
      if (l.containsKey(key) || !b.contains(key)) value,
    for (final MapEntry(:key, :value) in l.entries)
      if (!r.containsKey(key) && !b.contains(key)) value,
  ];
}

Map<String, V> _byKey<T, V>(
  Iterable<T> list,
  String Function(T) key,
  V Function(T) value,
) => {for (final t in list) key(t): value(t)};

Map<String, Object?> _joinMark(
  Map<String, Object?> l,
  Map<String, Object?> r,
  Map<String, Object?>? b,
) {
  final has = b != null;
  return {
    'highlight': _field<Object?>(
      b?['highlight'],
      has,
      l['highlight'],
      r['highlight'],
    ),
    'bookmarked': _field<Object?>(
      b?['bookmarked'],
      has,
      l['bookmarked'],
      r['bookmarked'],
      (x, y) => x == true || y == true,
    ),
    'note': _text(
      b?['note'] as String?,
      has,
      l['note'] as String,
      r['note'] as String,
    ),
    'folder': _field<Object?>(b?['folder'], has, l['folder'], r['folder']),
  };
}

List<Map<String, Object?>> _lists(
  List<Map<String, Object?>> base,
  List<Map<String, Object?>> local,
  List<Map<String, Object?>> remote,
  _Joined j,
) {
  Map<String, List<Object?>> m(List<Map<String, Object?>> ls) {
    final out = <String, List<Object?>>{};
    for (final l in ls) {
      out[l['name'] as String] = [
        ...?out[l['name'] as String],
        ...l['items'] as List,
      ];
    }
    return out;
  }

  final b = m(base);
  final lm = m(local);
  final rm = m(remote);
  final joined = _keyed<List<Object?>>(b, lm, rm, (l, r, _) => r, j);
  return [
    for (final MapEntry(key: name, value: items) in joined.entries)
      {
        'name': name,
        'items': lm.containsKey(name) && rm.containsKey(name)
            ? _set(b[name] ?? const [], lm[name]!, rm[name]!)
            : items,
      },
  ];
}

Map<String, Object?> _newer(Map<String, Object?> l, Map<String, Object?> r) =>
    (l['at'] as int) >= (r['at'] as int) ? l : r;

Map<String, Object?> _sermon(
  Map<String, Object?> l,
  Map<String, Object?> r,
  Map<String, Object?>? b,
) {
  final newer = _newer(l, r);
  final has = b != null;
  return {
    'id': l['id'],
    'title': _field<Object?>(
      b?['title'],
      has,
      l['title'],
      r['title'],
      (_, _) => newer['title'],
    ),
    'date': _field<Object?>(
      b?['date'],
      has,
      l['date'],
      r['date'],
      (_, _) => newer['date'],
    ),
    'text': _text(
      b?['text'] as String?,
      has,
      l['text'] as String,
      r['text'] as String,
    ),
    'at': (l['at'] as int) > (r['at'] as int) ? l['at'] : r['at'],
  };
}

Map<String, Object?> _prayer(
  Map<String, Object?> l,
  Map<String, Object?> r,
  Map<String, Object?>? b,
) {
  final newer = _newer(l, r);
  final has = b != null;
  return {
    'id': l['id'],
    'text': _text(
      b?['text'] as String?,
      has,
      l['text'] as String,
      r['text'] as String,
    ),
    'date': _field<Object?>(
      b?['date'],
      has,
      l['date'],
      r['date'],
      (_, _) => newer['date'],
    ),
    'answered': _field<Object?>(
      b?['answered'],
      has,
      l['answered'],
      r['answered'],
      (_, _) => newer['answered'],
    ),
    'note': _text(
      b?['note'] as String?,
      has,
      l['note'] as String,
      r['note'] as String,
    ),
    'at': (l['at'] as int) > (r['at'] as int) ? l['at'] : r['at'],
  };
}

/// What a join made, and how many things changed differently on both
/// devices (where both versions were kept).
typedef MergeResult = ({BackupData data, int conflicts});

/// Joins [local] and [remote], given [base], the copy both last agreed on (an
/// empty [BackupData] at first).
MergeResult mergeSync(BackupData base, BackupData local, BackupData remote) {
  final j = _Joined();
  String verse(Map<String, Object?> x) =>
      '${x['book']}.${x['chapter']}.${x['verse']}';
  Map<String, Object?> markOf(Map<String, Object?> m) =>
      m['mark'] as Map<String, Object?>;

  final marks = _keyed<Map<String, Object?>>(
    _byKey(base.marks, verse, markOf),
    _byKey(local.marks, verse, markOf),
    _byKey(remote.marks, verse, markOf),
    _joinMark,
    j,
  );

  String chapter(List<int> r) => '${r[0]}.${r[1]}';
  List<int> self(List<int> r) => r;
  final read = _keyed<List<int>>(
    _byKey(base.read, chapter, self),
    _byKey(local.read, chapter, self),
    _byKey(remote.read, chapter, self),
    (l, r, _) => l[2] <= r[2] ? l : r,
    j,
  );

  String mem(List<int> m) => '${m[0]}.${m[1]}.${m[2]}';
  final memory = _keyed<List<int>>(
    _byKey(base.memory, mem, self),
    _byKey(local.memory, mem, self),
    _byKey(remote.memory, mem, self),
    // The further along wins: the higher box, then the later day.
    (l, r, _) => l[3] > r[3] || (l[3] == r[3] && l[4] >= r[4]) ? l : r,
    j,
  );

  String step(List<Object?> s) => '${s[0]}\u0000${s[1]}';
  List<Object?> selfStep(List<Object?> s) => s;
  final steps = _keyed<List<Object?>>(
    _byKey(base.steps, step, selfStep),
    _byKey(local.steps, step, selfStep),
    _byKey(remote.steps, step, selfStep),
    (l, r, b) => [
      l[0],
      l[1],
      _field<Object?>(
        b?[2],
        b != null,
        l[2],
        r[2],
        (x, y) => x == true || y == true,
      ),
      _text(b?[3] as String?, b != null, l[3] as String, r[3] as String),
    ],
    j,
  );

  final planKeys = {
    ...base.plans.keys,
    ...local.plans.keys,
    ...remote.plans.keys,
  }.toList()..sort();
  final plans = <String, List<int>>{};
  for (final k in planKeys) {
    final days = _set(
      base.plans[k] ?? const <int>[],
      local.plans[k] ?? const <int>[],
      remote.plans[k] ?? const <int>[],
    )..sort();
    if (days.isNotEmpty) plans[k] = days;
  }

  String keyOf(Map<String, Object?> p) => p['key'] as String;
  String idOf(Map<String, Object?> p) => p['id'] as String;
  Map<String, Object?> same(Map<String, Object?> p) => p;
  final own = _keyed<Map<String, Object?>>(
    _byKey(base.ownPlans, keyOf, same),
    _byKey(local.ownPlans, keyOf, same),
    _byKey(remote.ownPlans, keyOf, same),
    (l, _, _) => l,
    j,
  );
  final sermons = _keyed<Map<String, Object?>>(
    _byKey(base.sermons, idOf, same),
    _byKey(local.sermons, idOf, same),
    _byKey(remote.sermons, idOf, same),
    _sermon,
    j,
  );
  final prayers = _keyed<Map<String, Object?>>(
    _byKey(base.prayers, idOf, same),
    _byKey(local.prayers, idOf, same),
    _byKey(remote.prayers, idOf, same),
    _prayer,
    j,
  );

  // A study changes as a whole: the newer copy wins, keeping the furthest step.
  // A side with no list at all (an older version) changed nothing.
  final studies = _keyed<Map<String, Object?>>(
    _byKey<Map<String, Object?>, Map<String, Object?>>(
      base.studies ?? const [],
      idOf,
      same,
    ),
    _byKey<Map<String, Object?>, Map<String, Object?>>(
      local.studies ?? base.studies ?? const [],
      idOf,
      same,
    ),
    _byKey<Map<String, Object?>, Map<String, Object?>>(
      remote.studies ?? base.studies ?? const [],
      idOf,
      same,
    ),
    (l, r, _) => {
      ...((l['at'] as int) >= (r['at'] as int) ? l : r),
      'step': max(l['step'] as int, r['step'] as int),
    },
    j,
  );

  int order(List<int> a, List<int> b, List<int> idx) {
    for (final i in idx) {
      final c = a[i].compareTo(b[i]);
      if (c != 0) return c;
    }
    return 0;
  }

  final data = BackupData(
    marks: [
      for (final MapEntry(key: k, value: m) in marks.entries)
        if (m['highlight'] != null ||
            m['bookmarked'] == true ||
            (m['note'] as String).trim().isNotEmpty ||
            (m['folder'] as String).isNotEmpty)
          () {
            final [book, chapter, v] = k.split('.').map(int.parse).toList();
            return <String, Object?>{
              'book': book,
              'chapter': chapter,
              'verse': v,
              'mark': m,
            };
          }(),
    ],
    read: read.values.toList()..sort((a, b) => order(a, b, const [0, 1])),
    lists: _lists(base.lists, local.lists, remote.lists, j),
    memory: memory.values.toList()
      ..sort((a, b) => order(a, b, const [4, 0, 1, 2])),
    steps: steps.values.toList()
      ..sort((a, b) {
        final c = (a[0] as String).compareTo(b[0] as String);
        return c != 0 ? c : (a[1] as int).compareTo(b[1] as int);
      }),
    plans: plans,
    ownPlans: own.values.toList(),
    following: _set(base.following, local.following, remote.following),
    activePlan: _field<String?>(
      base.activePlan,
      true,
      local.activePlan,
      remote.activePlan,
    ),
    vocab: mergeVocab(remote.vocab, local.vocab),
    sermons: sermons.values.toList(),
    prayers: prayers.values.toList(),
    studies: studies.values.toList(),
  );
  return (data: data, conflicts: j.conflicts);
}

/// The same work, whatever order the lists, plans and notes are in?
bool sameWork(BackupData a, BackupData b) {
  int by(Map<String, Object?> x, Map<String, Object?> y, String key) =>
      (x[key] as String).compareTo(y[key] as String);
  String canon(BackupData d) => writeBackup(
    BackupData(
      marks: d.marks,
      read: d.read,
      lists: [...d.lists]..sort((x, y) => by(x, y, 'name')),
      memory: d.memory,
      steps: d.steps,
      plans: {
        for (final key in d.plans.keys.toList()..sort())
          if (d.plans[key]!.isNotEmpty) key: d.plans[key]!,
      },
      ownPlans: [...d.ownPlans]..sort((x, y) => by(x, y, 'key')),
      following: d.following,
      activePlan: d.activePlan,
      vocab: d.vocab,
      sermons: [...d.sermons]..sort((x, y) => by(x, y, 'id')),
      prayers: [...d.prayers]..sort((x, y) => by(x, y, 'id')),
      studies: [...?d.studies]..sort((x, y) => by(x, y, 'id')),
    ),
  );
  return canon(a) == canon(b);
}
