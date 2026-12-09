/// The feasts of the church year and of the Jewish year, with the day each
/// falls on and a few readings for it.
///
/// Church feasts follow the Western churches (Easter by the Gregorian reckoning;
/// the Eastern churches often keep it on another Sunday). Jewish feasts follow
/// the fixed Hebrew calendar and begin at sundown the evening before the date
/// shown.
library;

import '../prayer/church_year.dart';

enum FeastKind {
  church('Church'),
  jewish('Jewish');

  const FeastKind(this.title);

  final String title;
}

/// One passage to read for a feast. [ref] is a reference the book list can
/// find (see `resolveRef`); [label] is what to show when that reads badly.
class Reading {
  const Reading(this.ref, [String? label]) : label = label ?? ref;

  final String ref;
  final String label;
}

class Feast {
  const Feast(this.id, this.name, this.kind, this.about, this.readings);

  final String id;
  final String name;
  final FeastKind kind;
  final String about;
  final List<Reading> readings;
}

/// A feast on a day. [date] is a calendar day, kept in UTC so that no clock
/// change moves it.
class FeastDay {
  const FeastDay(this.feast, this.date);

  final Feast feast;
  final DateTime date;
}

const feasts = <Feast>[
  Feast(
    'advent',
    'Advent begins',
    FeastKind.church,
    'The church year starts on the fourth Sunday before Christmas. Advent is a '
        'season of waiting: looking back to the first coming of Jesus and '
        'forward to his return.',
    [
      Reading('Isaiah 64:1-9'),
      Reading('Mark 13:24-37'),
      Reading('Isaiah 40:1-11'),
    ],
  ),
  Feast(
    'christmas',
    'Christmas',
    FeastKind.church,
    'The birth of Jesus. Christmas Day opens twelve days of celebration that '
        'end with Epiphany.',
    [Reading('Luke 2:1-20'), Reading('Isaiah 9:2-7'), Reading('John 1:1-14')],
  ),
  Feast(
    'epiphany',
    'Epiphany',
    FeastKind.church,
    'The day the church remembers the wise men coming to the child Jesus, and '
        'with them the light of Christ shown to every nation.',
    [
      Reading('Matthew 2:1-12'),
      Reading('Isaiah 60:1-6'),
      Reading('Ephesians 3:1-12'),
    ],
  ),
  Feast(
    'ashwed',
    'Ash Wednesday',
    FeastKind.church,
    'The first day of Lent, forty days of turning back to God before Easter '
        '(Sundays are not counted). Many churches mark the day with ashes and '
        'prayers of sorrow for sin.',
    [
      Reading('Joel 2:12-17'),
      Reading('Psalms 51:1-17'),
      Reading('Matthew 6:1-21'),
    ],
  ),
  Feast(
    'palm',
    'Palm Sunday',
    FeastKind.church,
    'The Sunday before Easter, when Jesus rode into Jerusalem and the crowds '
        'spread branches and cloaks on the road. It opens Holy Week.',
    [
      Reading('Matthew 21:1-11'),
      Reading('Psalms 118:19-29'),
      Reading('Philippians 2:5-11'),
    ],
  ),
  Feast(
    'maundy',
    'Maundy Thursday',
    FeastKind.church,
    'The evening of the Last Supper, when Jesus washed his disciples\' feet '
        'and gave a new command to love one another. “Maundy” comes from the '
        'Latin word for command.',
    [
      Reading('John 13:1-17'),
      Reading('1 Corinthians 11:23-26'),
      Reading('Exodus 12:1-14'),
    ],
  ),
  Feast(
    'goodfriday',
    'Good Friday',
    FeastKind.church,
    'The day the church remembers the trial and death of Jesus on the cross.',
    [
      Reading('Isaiah 52:13-53:12'),
      Reading('John 18:1-19:42'),
      Reading('Psalms 22:1-21'),
    ],
  ),
  Feast(
    'easter',
    'Easter',
    FeastKind.church,
    'The resurrection of Jesus, the center of the Christian year. Easter is '
        'the first Sunday after the first full moon of spring, and it opens a '
        'fifty-day season that ends at Pentecost.',
    [
      Reading('Matthew 28:1-10'),
      Reading('John 20:1-18'),
      Reading('1 Corinthians 15:1-11'),
    ],
  ),
  Feast(
    'ascension',
    'Ascension Day',
    FeastKind.church,
    'Forty days after Easter, when Jesus was taken up into heaven in front of '
        'his disciples.',
    [
      Reading('Acts 1:1-11'),
      Reading('Luke 24:44-53'),
      Reading('Ephesians 1:15-23'),
    ],
  ),
  Feast(
    'pentecost',
    'Pentecost',
    FeastKind.church,
    'Fifty days after Easter, when the Holy Spirit came on the first '
        'followers of Jesus in Jerusalem. Many churches call it the birthday of '
        'the church.',
    [Reading('Acts 2:1-21'), Reading('John 14:8-17'), Reading('Joel 2:28-32')],
  ),
  Feast(
    'trinity',
    'Trinity Sunday',
    FeastKind.church,
    'The Sunday after Pentecost, given to the belief that God is one God in '
        'three persons: Father, Son and Holy Spirit.',
    [
      Reading('Isaiah 6:1-8'),
      Reading('Matthew 28:16-20'),
      Reading('Romans 8:12-17'),
    ],
  ),
  Feast(
    'purim',
    'Purim',
    FeastKind.jewish,
    'Remembers how Esther and Mordecai saved the Jews of Persia from Haman\'s '
        'plot. The Book of Esther is read aloud, and gifts are given to friends '
        'and to people in need.',
    [
      Reading('Esther 4:1-17'),
      Reading('Esther 9:20-32'),
      Reading('Exodus 17:8-16'),
    ],
  ),
  Feast(
    'passover',
    'Passover (Pesach)',
    FeastKind.jewish,
    'Remembers the night the Lord passed over the houses of Israel in Egypt '
        'and brought the people out of slavery. It lasts seven days, with a '
        'meal on the first night. The Last Supper was a Passover meal.',
    [
      Reading('Exodus 12:1-14'),
      Reading('Deuteronomy 16:1-8'),
      Reading('Luke 22:7-20'),
    ],
  ),
  Feast(
    'shavuot',
    'Shavuot (Feast of Weeks)',
    FeastKind.jewish,
    'Seven weeks after Passover. It marks the wheat harvest and, in Jewish '
        'tradition, the giving of the law at Mount Sinai. The Book of Ruth is '
        'read. In the New Testament it is called Pentecost.',
    [
      Reading('Exodus 19:1-20:17'),
      Reading('Leviticus 23:15-22'),
      Reading('Ruth 1:1-22'),
      Reading('Acts 2:1-13'),
    ],
  ),
  Feast(
    'roshhashanah',
    'Rosh Hashanah',
    FeastKind.jewish,
    'The Jewish New Year, on the first day of the seventh month. The ram\'s '
        'horn (shofar) is blown, and ten days of turning back to God follow.',
    [
      Reading('Leviticus 23:23-25'),
      Reading('Genesis 22:1-19'),
      Reading('Psalms 81:1-5'),
    ],
  ),
  Feast(
    'yomkippur',
    'Yom Kippur (Day of Atonement)',
    FeastKind.jewish,
    'The holiest day of the Jewish year, a day of fasting, prayer and asking '
        'forgiveness, ten days after Rosh Hashanah. Leviticus 16 describes '
        'the first Day of Atonement.',
    [
      Reading('Leviticus 16:1-34'),
      Reading('Isaiah 58:1-14'),
      Reading('Hebrews 9:1-14'),
    ],
  ),
  Feast(
    'sukkot',
    'Sukkot (Feast of Booths)',
    FeastKind.jewish,
    'A week of living in temporary shelters, remembering how Israel lived in '
        'tents in the wilderness, and giving thanks for the harvest. Jesus '
        'spoke at this feast in Jerusalem.',
    [
      Reading('Leviticus 23:33-43'),
      Reading('Nehemiah 8:13-18'),
      Reading('John 7:37-39'),
    ],
  ),
  Feast(
    'hanukkah',
    'Hanukkah (Feast of Dedication)',
    FeastKind.jewish,
    'Eight days of lighting candles, remembering how the temple in Jerusalem '
        'was cleansed and given back to God after the Maccabean revolt, in '
        '164 BC. John 10:22 says Jesus was in the temple at this feast.',
    [
      Reading('1MA 4:36-59', '1 Maccabees 4:36-59'),
      Reading('2MA 10:1-8', '2 Maccabees 10:1-8'),
      Reading('AJ12 7', 'Josephus, Antiquities 12:7'),
      Reading('John 10:22-39'),
    ],
  ),
];

Feast feast(String id) => feasts.firstWhere((feast) => feast.id == id);

// ---------------------------------------------------------------------------
// The Hebrew calendar (the fixed rules of the Talmudic calendar, as set out by
// Dershowitz and Reingold). Days are counted from 1 January of year 1 of the
// Gregorian calendar.

const _hebrewEpoch = -1373427;
const _unixEpoch = 719163;

bool _leap(int year) => (7 * year + 1) % 19 < 7;

int _elapsed(int year) {
  final months = (235 * year - 234) ~/ 19;
  final parts = 12084 + 13753 * months;
  var days = 29 * months + parts ~/ 25920;
  if ((3 * (days + 1)) % 7 < 3) days += 1;
  return days;
}

int _correction(int year) {
  final before = _elapsed(year - 1);
  final now = _elapsed(year);
  final after = _elapsed(year + 1);
  if (after - now == 356) return 2;
  if (now - before == 382) return 1;
  return 0;
}

/// The day Hebrew [year] begins (1 Tishri, Rosh Hashanah), as a day count.
int _newYear(int year) => _hebrewEpoch + _elapsed(year) + _correction(year);

int _length(int year) => _newYear(year + 1) - _newYear(year);

int _marheshvan(int year) => const {355, 385}.contains(_length(year)) ? 30 : 29;

int _kislev(int year) => const {353, 383}.contains(_length(year)) ? 29 : 30;

DateTime _date(int days) => DateTime.fromMillisecondsSinceEpoch(
  (days - _unixEpoch) * 86400000,
  isUtc: true,
);

DateTime _unix(int unixDays) =>
    DateTime.fromMillisecondsSinceEpoch(unixDays * 86400000, isUtc: true);

/// Every feast that falls in the civil [year], earliest first.
List<FeastDay> feastsOfYear(int year) {
  final spring = year + 3760;
  final autumn = year + 3761;
  // 1 Nisan: after Tishri to Adar (a leap year has two Adars).
  final nisan =
      _newYear(spring) +
      30 +
      _marheshvan(spring) +
      _kislev(spring) +
      29 +
      30 +
      (_leap(spring) ? 59 : 29);
  final newYear = _newYear(autumn);
  final easter = easterDays(year);
  final found = <String, DateTime>{
    'epiphany': DateTime.utc(year, 1, 6),
    'ashwed': _unix(easter - 46),
    'palm': _unix(easter - 7),
    'maundy': _unix(easter - 3),
    'goodfriday': _unix(easter - 2),
    'easter': _unix(easter),
    'ascension': _unix(easter + 39),
    'pentecost': _unix(easter + 49),
    'trinity': _unix(easter + 56),
    'advent': _unix(adventDays(year)),
    'christmas': DateTime.utc(year, 12, 25),
    'purim': _date(nisan - 16),
    'passover': _date(nisan + 14),
    'shavuot': _date(nisan + 64),
    'roshhashanah': _date(newYear),
    'yomkippur': _date(newYear + 9),
    'sukkot': _date(newYear + 14),
    'hanukkah': _date(newYear + 30 + _marheshvan(autumn) + 24),
  };
  return [
    for (final entry in found.entries) FeastDay(feast(entry.key), entry.value),
  ]..sort((a, b) => a.date.compareTo(b.date));
}

/// The next [count] feasts on or after [from], of the kinds in [kinds].
List<FeastDay> upcomingFeasts(
  DateTime from, {
  int count = 14,
  Set<FeastKind> kinds = const {FeastKind.church, FeastKind.jewish},
}) {
  final today = DateTime.utc(from.year, from.month, from.day);
  return [
    for (final year in [from.year, from.year + 1, from.year + 2])
      for (final day in feastsOfYear(year))
        if (!day.date.isBefore(today) && kinds.contains(day.feast.kind)) day,
  ].take(count).toList();
}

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
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// "Sunday, April 5, 2026".
String feastDate(DateTime date) =>
    '${_weekdays[date.weekday % 7]}, ${_months[date.month - 1]} ${date.day}, '
    '${date.year}';

/// "April 5".
String feastShort(DateTime date) => '${_months[date.month - 1]} ${date.day}';

/// "today", "tomorrow" or "in 12 days", counting from [from].
String daysUntil(DateTime date, DateTime from) {
  final days = date
      .difference(DateTime.utc(from.year, from.month, from.day))
      .inDays;
  return switch (days) {
    0 => 'today',
    1 => 'tomorrow',
    _ => 'in $days days',
  };
}
