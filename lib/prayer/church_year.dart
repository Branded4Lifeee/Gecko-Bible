/// The church year of the 1979 Book of Common Prayer: where a date falls in it,
/// and so which readings and which collect the Daily Office appoints.
library;

/// A calendar day with no time in it, counted from a fixed day so that sums are
/// whole days whatever the clocks do.
int _days(int year, int month, int day) =>
    DateTime.utc(year, month, day).millisecondsSinceEpoch ~/ 86400000;

DateTime _date(int days) =>
    DateTime.fromMillisecondsSinceEpoch(days * 86400000, isUtc: true);

/// 0 for Sunday through 6 for Saturday.
int _weekday(int days) => (days + 4) % 7;

const _weekdays = [
  'Sunday',
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
];

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

const _ordinals = [
  '',
  'First',
  'Second',
  'Third',
  'Fourth',
  'Fifth',
  'Sixth',
  'Seventh',
  'Eighth',
];

/// Easter Day by the Gregorian reckoning, as a day count.
int easterDays(int year) {
  final a = year % 19;
  final b = year ~/ 100;
  final c = year % 100;
  final d = b ~/ 4;
  final e = b % 4;
  final f = (b + 8) ~/ 25;
  final g = (b - f + 1) ~/ 3;
  final h = (19 * a + b - d - g + 15) % 30;
  final i = c ~/ 4;
  final k = c % 4;
  final l = (32 + 2 * e + 2 * i - h - k) % 7;
  final m = (a + 11 * h + 22 * l) ~/ 451;
  final month = (h + l - 7 * m + 114) ~/ 31;
  final day = (h + l - 7 * m + 114) % 31 + 1;
  return _days(year, month, day);
}

/// The First Sunday of Advent that begins the church year in [year]: four
/// Sundays before Christmas.
int adventDays(int year) {
  final eve = _days(year, 12, 24);
  return eve - _weekday(eve) - 21;
}

enum Season {
  advent('Advent'),
  christmas('Christmas'),
  epiphany('Epiphany'),
  lent('Lent'),
  holyWeek('Holy Week'),
  easter('Easter'),
  pentecost('Pentecost'),
  afterPentecost('The Season after Pentecost');

  const Season(this.title);

  final String title;
}

/// Where one date stands in the church year, and the keys that find its place in
/// the Daily Office lectionary (see tool/build_prayerbook.py).
class ChurchDay {
  const ChurchDay({
    required this.date,
    required this.season,
    required this.year,
    required this.week,
    required this.day,
    required this.collect,
    this.eveWeek,
    this.eveDay,
    this.holyDay,
    this.eveOf,
  });

  final DateTime date;
  final Season season;

  /// 1 or 2: the year of the two-year cycle of the Daily Office.
  final int year;

  /// The week and the day in the lectionary table, such as `advent1` and
  /// `Sunday`, or `christmas` and `Dec 29`.
  final String week;
  final String day;

  /// Where the evening's readings are somewhere else than the day's.
  final String? eveWeek;
  final String? eveDay;

  /// The fixed holy day kept on this date, as it is keyed in the holy days table
  /// (`Nov 30`), when it displaces the ordinary readings.
  final String? holyDay;

  /// The holy day whose Eve this evening is, as keyed there (`Aug 5`).
  final String? eveOf;

  /// The title of this day's collect among the collects of the church year.
  final String collect;

  /// The weekday, such as `Monday`.
  String get weekday => _weekdays[date.weekday % 7];

  /// "Week of 1 Advent", "Proper 25", "Easter Week"…
  String get weekName => weekLabel(week);

  bool get isSunday => date.weekday == DateTime.sunday;

  /// The key of the date as the holy days table has it, such as `Aug 6`.
  String get dateKey => '${_months[date.month - 1]} ${date.day}';

  @override
  String toString() => '$dateKey $season $week/$day year $year';
}

/// The name of a week in the lectionary, from its key.
String weekLabel(String week) {
  final numbered = RegExp(r'^(advent|epiphany|lent|easter)(\d)$');
  final match = numbered.firstMatch(week);
  if (match != null) {
    final season = match.group(1)!;
    final n = int.parse(match.group(2)!);
    if (season == 'easter' && n == 1) return 'Easter Week';
    return 'Week of $n ${season[0].toUpperCase()}${season.substring(1)}';
  }
  final proper = RegExp(r'^proper(\d+)$').firstMatch(week);
  if (proper != null) return 'Proper ${proper.group(1)}';
  return switch (week) {
    'christmas' => 'Christmas Day and following',
    'epiphany0' => 'The Epiphany and following',
    'epiphanyLast' => 'Week of the Last Epiphany',
    'ashwed' => 'Ash Wednesday and following',
    'holy' => 'Holy Week',
    'pentecost' => 'The Day of Pentecost',
    'trinity' => 'Trinity Sunday',
    _ => week,
  };
}

/// What kind of observance the date has in the Daily Office, for the place it
/// is read from.
ChurchDay churchDayOf(
  DateTime when, {
  required bool Function(String dateKey) hasHolyDay,
  required bool Function(String dateKey) hasEve,
}) {
  final today = _days(when.year, when.month, when.day);
  final date = _date(today);
  final weekday = _weekday(today);
  final sunday = today - weekday;

  // The church year begins at Advent.
  var start = when.year;
  if (today < adventDays(start)) start -= 1;
  final advent = adventDays(start);
  final nextAdvent = adventDays(start + 1);
  // Year One begins at Advent before an odd-numbered year; the church year
  // that Advent begins is named for the civil year it mostly lies in.
  final cycle = start.isEven ? 1 : 2;

  final easterYear = start + 1;
  final easter = easterDays(easterYear);
  final christmas = _days(start, 12, 25);
  final epiphany = _days(easterYear, 1, 6);
  final baptism = epiphany + (7 - _weekday(epiphany));
  final ashWednesday = easter - 46;
  final lent1 = ashWednesday + 4;
  final palm = easter - 7;
  final pentecost = easter + 49;
  final trinity = pentecost + 7;
  final ascension = easter + 39;

  String key(int days) {
    final d = _date(days);
    return '${_months[d.month - 1]} ${d.day}';
  }

  ChurchDay make(
    Season season,
    String week,
    String day,
    String collect, {
    String? eveWeek,
    String? eveDay,
  }) {
    // A holy day takes the place of the ordinary readings, except on a Sunday
    // (the Feasts of the Lord and All Saints' excepted) and in the great weeks.
    final dateKey = key(today);
    final greatWeek = today >= palm && today < easter + 7;
    const outranksSunday = {'Feb 2', 'Aug 6', 'Nov 1'};
    final observed =
        hasHolyDay(dateKey) &&
        !greatWeek &&
        (weekday != 0 || outranksSunday.contains(dateKey));
    final tomorrowKey = key(today + 1);
    final tomorrowGreat = today + 1 >= palm && today + 1 < easter + 7;
    final tomorrowSunday = _weekday(today + 1) == 0;
    final eve =
        hasEve(dateKey) &&
        !tomorrowGreat &&
        (!tomorrowSunday || outranksSunday.contains(tomorrowKey));
    return ChurchDay(
      date: date,
      season: season,
      year: cycle,
      week: week,
      day: day,
      collect: collect,
      eveWeek: eveWeek,
      eveDay: eveDay,
      holyDay: observed ? dateKey : null,
      eveOf: eve ? dateKey : null,
    );
  }

  String ordinalSunday(int n, String after) => '${_ordinals[n]} Sunday $after';

  // Advent, to Christmas Eve.
  if (today >= advent && today < christmas) {
    final n = ((sunday - advent) ~/ 7 + 1).clamp(1, 4);
    final collect = '${_ordinals[n]} Sunday of Advent';
    if (today == christmas - 1) {
      return make(Season.advent, 'advent4', 'Dec 24', collect);
    }
    return make(Season.advent, 'advent$n', _weekdays[weekday], collect);
  }

  // Christmas Day to the eve of the Epiphany: the days are kept by their dates.
  if (today >= christmas && today < epiphany) {
    final firstSunday = christmas + (7 - _weekday(christmas));
    final d = _date(today);
    String day;
    String collect;
    if (today == christmas) {
      day = 'Dec 25';
      collect = 'The Nativity of Our Lord: Christmas Day';
    } else if (weekday == 0 && !(d.month == 1 && d.day == 1)) {
      day = d.month == 12 ? 'sun1' : 'sun2';
      collect = d.month == 12
          ? 'First Sunday after Christmas Day'
          : 'Second Sunday after Christmas Day';
    } else {
      day = key(today);
      if (d.month == 1 && d.day == 1) {
        collect = 'The Holy Name';
      } else if (d.month == 1 && sunday > firstSunday) {
        collect = 'Second Sunday after Christmas Day';
      } else if (today > firstSunday) {
        collect = 'First Sunday after Christmas Day';
      } else {
        collect = 'The Nativity of Our Lord: Christmas Day';
      }
    }
    return make(Season.christmas, 'christmas', day, collect);
  }

  // From the Epiphany to the Sunday of the Baptism.
  if (today >= epiphany && today < baptism) {
    final eve = today == baptism - 1;
    return make(
      Season.epiphany,
      'epiphany0',
      key(today),
      'The Epiphany',
      eveWeek: eve ? 'epiphany0' : null,
      eveDay: eve ? 'Saturday' : null,
    );
  }

  // The weeks of the Epiphany, to Ash Wednesday.
  if (today >= baptism && today < ashWednesday) {
    final lastSunday = ashWednesday - 3;
    if (sunday == lastSunday) {
      return make(
        Season.epiphany,
        'epiphanyLast',
        _weekdays[weekday],
        'Last Sunday after the Epiphany',
      );
    }
    final n = (sunday - baptism) ~/ 7 + 1;
    final collect = n == 1
        ? 'First Sunday after the Epiphany: The Baptism of our Lord'
        : '${_ordinals[n]} Sunday after the Epiphany';
    return make(Season.epiphany, 'epiphany$n', _weekdays[weekday], collect);
  }

  // Ash Wednesday to the Saturday before the First Sunday in Lent, then Lent.
  if (today >= ashWednesday && today < palm) {
    if (today < lent1) {
      return make(Season.lent, 'ashwed', _weekdays[weekday], 'Ash Wednesday');
    }
    final n = (sunday - lent1) ~/ 7 + 1;
    return make(
      Season.lent,
      'lent$n',
      _weekdays[weekday],
      ordinalSunday(n, 'in Lent'),
    );
  }

  // Holy Week.
  if (today >= palm && today < easter) {
    final collect = switch (weekday) {
      0 => 'Sunday of the Passion: Palm Sunday',
      1 => 'Monday in Holy Week',
      2 => 'Tuesday in Holy Week',
      3 => 'Wednesday in Holy Week',
      4 => 'Maundy Thursday',
      5 => 'Good Friday',
      _ => 'Holy Saturday',
    };
    return make(Season.holyWeek, 'holy', _weekdays[weekday], collect);
  }

  // Easter Week.
  if (today >= easter && today < easter + 7) {
    final collect = weekday == 0
        ? 'Easter Day'
        : '${_weekdays[weekday]} in Easter Week';
    return make(Season.easter, 'easter1', _weekdays[weekday], collect);
  }

  // The rest of the Easter season.
  if (today > easter && today < pentecost) {
    final n = (sunday - easter) ~/ 7 + 1;
    // Ascension Day's collect serves until the Sunday after it.
    final collect = n == 6 && today >= ascension
        ? 'Ascension Day'
        : n == 7
        ? 'Seventh Sunday of Easter: The Sunday after Ascension Day'
        : '${_ordinals[n]} Sunday of Easter';
    return make(Season.easter, 'easter$n', _weekdays[weekday], collect);
  }

  // The Day of Pentecost.
  if (today == pentecost) {
    return make(
      Season.pentecost,
      'pentecost',
      'Sunday',
      'The Day of Pentecost: Whitsunday',
    );
  }

  // The season after Pentecost.
  if (today > pentecost && today < nextAdvent) {
    const trinityCollect = 'First Sunday after Pentecost: Trinity Sunday';
    if (today == trinity) {
      return make(Season.afterPentecost, 'trinity', 'Sunday', trinityCollect);
    }
    // The Proper nearest to the day the week follows: weekdays after Pentecost
    // go by Pentecost, the weeks of Trinity by Trinity, then by each Sunday.
    final may11 = _days(easterYear, 5, 11);
    final ref = today <= trinity + 6
        ? (today < trinity ? pentecost : trinity)
        : sunday;
    final n = (1 + ((ref - may11) / 7).round()).clamp(1, 29);
    final collect = today < trinity
        ? 'The Day of Pentecost: Whitsunday'
        : today <= trinity + 6
        ? trinityCollect
        : 'Proper $n';
    return make(
      Season.afterPentecost,
      'proper$n',
      _weekdays[weekday],
      collect,
      // The evening before Trinity Sunday has readings of its own.
      eveWeek: today == trinity - 1 ? 'trinity' : null,
      eveDay: today == trinity - 1 ? 'Saturday' : null,
    );
  }

  // Not reached: every day lies in some church year.
  throw StateError('$when is outside the church year');
}
