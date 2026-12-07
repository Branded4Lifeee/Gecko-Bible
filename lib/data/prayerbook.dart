/// The Book of Common Prayer (1979) and its Daily Office lectionary, made by
/// tool/build_prayerbook.py into assets/prayerbook.db.gz.
///
/// The text is the public domain E-text of the 1979 Book of Common Prayer,
/// corrected against the printed book; the lectionary tables are from Reuben L.
/// Lillie's daily-office project (MIT).
library;

import 'dart:convert';

import 'package:sqlite3/sqlite3.dart';

import '../prayer/church_year.dart';

/// The line that goes with the prayer book wherever it is used.
const prayerBookCredit =
    'The Book of Common Prayer (1979), public domain. Text from the E-text '
    'edition of 1993, as corrected for the bcp reader by Vittv (MIT license). '
    'The Daily Office lectionary tables are from Reuben L. Lillie’s '
    'daily-office project (MIT license). The prayers, the catechism, the '
    'pastoral offices, Holy Baptism, the Holy Eucharist, the liturgies for '
    'special days and the episcopal services are read from the print pages '
    'of the bcponline BCP-Source project.';

/// One verse of a psalm.
class PsalmVerse {
  const PsalmVerse(this.number, this.text, {this.optional = false});

  final int number;

  /// The words, with a * where the verse is divided.
  final String text;

  /// Whether the book allows it to be left out.
  final bool optional;
}

/// A psalm, or some verses of it, as the lectionary names it: "119:1–24",
/// "110:1–5(6–7)", "[100]".
class PsalmRef {
  const PsalmRef(this.number, this.ranges, {this.optional = false});

  final int number;

  /// Verses to read, as (first, last, may be left out). Empty means the whole
  /// psalm.
  final List<(int, int, bool)> ranges;

  /// Whether the whole of it may be left out (it is in brackets).
  final bool optional;

  static PsalmRef? parse(String text) {
    var body = text.trim();
    final optional = body.startsWith('[') && body.endsWith(']');
    if (optional) body = body.substring(1, body.length - 1);
    body = body.replaceAll('–', '-').replaceAll('—', '-');
    final colon = body.indexOf(':');
    final number = int.tryParse(colon < 0 ? body : body.substring(0, colon));
    if (number == null) return null;
    final ranges = <(int, int, bool)>[];
    if (colon >= 0) {
      final rest = body.substring(colon + 1);
      for (final match in RegExp(
        r'(\()?(\d+)(?:-(\d+))?(\))?',
      ).allMatches(rest)) {
        final first = int.parse(match.group(2)!);
        final last = int.tryParse(match.group(3) ?? '') ?? first;
        ranges.add((first, last, match.group(1) != null));
      }
    }
    return PsalmRef(number, ranges, optional: optional);
  }

  /// "Psalm 119:1–24".
  String get label {
    final parts = [
      for (final (first, last, optional) in ranges)
        '${optional ? '(' : ''}$first${last == first ? '' : '–$last'}'
            '${optional ? ')' : ''}',
    ];
    return 'Psalm $number${parts.isEmpty ? '' : ':${parts.join()}'}';
  }
}

/// A reading with its place in the day's office, such as "Gospel".
class OfficeReading {
  const OfficeReading(this.label, this.citation);

  final String label;
  final String citation;
}

/// What one office (morning or evening) of a day appoints.
class OfficeAppointment {
  const OfficeAppointment(this.psalms, this.readings);

  final List<String> psalms;
  final List<OfficeReading> readings;

  bool get isEmpty => psalms.isEmpty && readings.isEmpty;
}

/// What the Daily Office appoints for one day.
class DayAppointment {
  const DayAppointment({
    required this.title,
    required this.morning,
    required this.evening,
    this.note = '',
  });

  final String title;
  final OfficeAppointment morning;
  final OfficeAppointment evening;

  /// A direction the book gives for the day, such as a psalm for Saturday.
  final String note;
}

/// One line of a service: a rubric, a heading, a prayer.
class ServiceItem {
  const ServiceItem(this.kind, this.text, {this.speaker, this.citation});

  /// `text`, `rubric`, `heading`, `option` ("or this"), `season`, or, in the
  /// catechism, `question` and `answer`.
  final String kind;
  final String text;

  /// `officiant`, `people` or `all`; null where one voice reads.
  final String? speaker;
  final String? citation;
}

class ServiceSection {
  const ServiceSection(this.key, this.items);

  final String key;
  final List<ServiceItem> items;
}

class Service {
  const Service(this.id, this.kind, this.name, this.sections);

  final String id;

  /// `office`, `devotion`, `litany`, or one of the rites of the book:
  /// `prayers`, `catechism`, `pastoral`, `baptism`, `eucharist`, `special`
  /// and `episcopal`.
  final String kind;
  final String name;
  final List<ServiceSection> sections;
}

class Canticle {
  const Canticle({
    required this.number,
    required this.title,
    required this.latin,
    required this.source,
    required this.note,
    required this.lines,
  });

  final int number;
  final String title;
  final String latin;
  final String source;
  final String note;

  /// One verse to a line; a line that begins with `# ` is a heading.
  final List<String> lines;
}

class CollectText {
  const CollectText({
    required this.group,
    required this.title,
    required this.text,
    required this.notes,
  });

  /// `church-year`, `holy-days`, `common-of-saints` or `various-occasions`.
  final String group;
  final String title;
  final String text;
  final String notes;
}

class PrayerBookRepository {
  PrayerBookRepository(this._db);

  /// Null where the database was not unpacked, and then nothing is offered.
  final Database? _db;

  bool get available => _db != null;

  void close() => _db?.close();

  // The Psalter.

  /// The verses of a psalm, or of the parts of it the reference asks for.
  List<PsalmVerse> psalm(PsalmRef ref) {
    final rows = _db?.select(
      'SELECT verse, text FROM psalm WHERE num = ? ORDER BY verse',
      [ref.number],
    );
    if (rows == null) return const [];
    final verses = <PsalmVerse>[];
    for (final row in rows) {
      final number = row['verse'] as int;
      var optional = false;
      var wanted = ref.ranges.isEmpty;
      for (final (first, last, maybe) in ref.ranges) {
        if (number >= first && number <= last) {
          wanted = true;
          optional = optional || maybe;
        }
      }
      if (wanted) {
        verses.add(
          PsalmVerse(number, row['text'] as String, optional: optional),
        );
      }
    }
    return verses;
  }

  /// How many verses a psalm has, or 0.
  int psalmLength(int number) =>
      _db?.select('SELECT COUNT(*) AS n FROM psalm WHERE num = ?', [
            number,
          ]).first['n']
          as int? ??
      0;

  /// The psalms of one day of the month in the 30-day Psalter, morning then
  /// evening.
  (List<String>, List<String>) psalmsOfMonthDay(int day) {
    final rows = _db?.select('SELECT am, pm FROM psalmday WHERE day = ?', [
      day,
    ]);
    if (rows == null || rows.isEmpty) return (const [], const []);
    List<String> split(Object? text) => (text as String).split(',');
    return (split(rows.first['am']), split(rows.first['pm']));
  }

  // Canticles.

  List<Canticle> canticles() => [
    for (final row
        in _db?.select('SELECT * FROM canticle ORDER BY num') ?? const <Row>[])
      _canticle(row),
  ];

  Canticle? canticle(int number) {
    final rows = _db?.select('SELECT * FROM canticle WHERE num = ?', [number]);
    return rows == null || rows.isEmpty ? null : _canticle(rows.first);
  }

  Canticle _canticle(Row row) => Canticle(
    number: row['num'] as int,
    title: row['title'] as String,
    latin: row['latin'] as String,
    source: row['source'] as String,
    note: row['note'] as String,
    lines: (row['body'] as String).split('\n'),
  );

  // Services.

  /// The names of the services of one kind, in the book's order.
  List<(String, String)> services(String kind) => [
    for (final row
        in _db?.select(
              'SELECT id, name FROM service WHERE kind = ? ORDER BY rowid',
              [kind],
            ) ??
            const <Row>[])
      (row['id'] as String, row['name'] as String),
  ];

  Service? service(String id) {
    final rows = _db?.select('SELECT * FROM service WHERE id = ?', [id]);
    if (rows == null || rows.isEmpty) return null;
    final row = rows.first;
    final body = jsonDecode(row['body'] as String) as Map<String, dynamic>;
    return Service(
      row['id'] as String,
      row['kind'] as String,
      row['name'] as String,
      [
        for (final section in body['sections'] as List)
          ServiceSection(section['key'] as String, [
            for (final item in section['items'] as List)
              ServiceItem(
                item['kind'] as String,
                item['text'] as String,
                speaker: item['speaker'] as String?,
                citation: item['citation'] as String?,
              ),
          ]),
      ],
    );
  }

  // Collects.

  /// The collects of one group, in the book's order, in the traditional
  /// language (Rite One) or the contemporary (Rite Two).
  List<CollectText> collects(String group, {required bool traditional}) => [
    for (final row
        in _db?.select(
              'SELECT grp, title, text, notes FROM collect '
              'WHERE rite = ? AND grp = ? ORDER BY ord',
              [traditional ? 'traditional' : 'contemporary', group],
            ) ??
            const <Row>[])
      CollectText(
        group: row['grp'] as String,
        title: row['title'] as String,
        text: row['text'] as String,
        notes: row['notes'] as String,
      ),
  ];

  CollectText? collectNamed(
    String title, {
    required bool traditional,
    String group = 'church-year',
  }) {
    final rows = _db?.select(
      'SELECT grp, title, text, notes FROM collect '
      'WHERE rite = ? AND grp = ? AND title = ?',
      [traditional ? 'traditional' : 'contemporary', group, title],
    );
    if (rows == null || rows.isEmpty) return null;
    final row = rows.first;
    return CollectText(
      group: row['grp'] as String,
      title: row['title'] as String,
      text: row['text'] as String,
      notes: row['notes'] as String,
    );
  }

  // The calendar and the Daily Office lectionary.

  bool _hasHoly(String key, {required bool eve}) =>
      (_db?.select('SELECT title FROM holyday WHERE day = ?', [key]) ??
              const <Row>[])
          .any((row) => (row['title'] as String).startsWith('Eve of') == eve);

  /// Where [date] stands in the church year.
  ChurchDay churchDay(DateTime date) => churchDayOf(
    date,
    hasHolyDay: (key) => _hasHoly(key, eve: false),
    hasEve: (key) => _hasHoly(key, eve: true),
  );

  Map<String, dynamic>? _data(String sql, List<Object?> parameters) {
    final rows = _db?.select(sql, parameters);
    if (rows == null || rows.isEmpty) return null;
    return jsonDecode(rows.first['data'] as String) as Map<String, dynamic>;
  }

  OfficeAppointment _office(Map<String, dynamic>? data, String which) {
    if (data == null) return const OfficeAppointment([], []);
    final psalms = ((data['psalms'] as Map)[which] as List).cast<String>();
    final read = (data['read'] as Map)[which] as List;
    return OfficeAppointment(psalms, [
      for (final pair in read)
        OfficeReading(pair[0] as String, pair[1] as String),
    ]);
  }

  /// The psalms and readings the Daily Office appoints for [day].
  DayAppointment appointment(ChurchDay day) {
    var base = _data(
      'SELECT data FROM dolect WHERE year = ? AND week = ? AND day = ?',
      [day.year, day.week, day.day],
    );
    var title = (base?['title'] as String?) ?? '';
    var morning = _office(base, 'am');
    var evening = _office(base, 'pm');
    var note = (base?['note'] as String?) ?? '';

    if (day.holyDay != null) {
      final holy = _data('SELECT data FROM holyday WHERE day = ?', [
        day.holyDay,
      ]);
      if (holy != null) {
        title = holy['title'] as String;
        morning = _office(holy, 'am');
        evening = _office(holy, 'pm');
        note = '';
      }
    }
    final eveWeek = day.eveWeek;
    final eveDay = day.eveDay;
    if (eveWeek != null && eveDay != null) {
      final eve = _data(
        'SELECT data FROM dolect WHERE year = ? AND week = ? AND day = ?',
        [day.year, eveWeek, eveDay],
      );
      if (eve != null) evening = _office(eve, 'pm');
    }
    if (day.eveOf != null) {
      final eve = _data('SELECT data FROM holyday WHERE day = ?', [day.eveOf]);
      if (eve != null) evening = _office(eve, 'pm');
    }
    if (title.isEmpty) {
      title = '${day.weekday} in ${day.weekName}';
    }
    return DayAppointment(
      title: title,
      morning: morning,
      evening: evening,
      note: note,
    );
  }

  /// The collect of the day, from the holy day when there is one.
  CollectText? collectOf(ChurchDay day, {required bool traditional}) {
    if (day.holyDay != null) {
      final rows = _db?.select('SELECT collect FROM holyday WHERE day = ?', [
        day.holyDay,
      ]);
      final title = rows == null || rows.isEmpty
          ? ''
          : rows.first['collect'] as String;
      final holy = title.isEmpty
          ? null
          : collectNamed(title, traditional: traditional, group: 'holy-days');
      if (holy != null) return holy;
    }
    return collectNamed(day.collect, traditional: traditional);
  }
}
