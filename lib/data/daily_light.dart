/// Daily Light on the Daily Path: a morning and an evening reading for every
/// day of the year, made of Bible verses set one after another. The text is
/// made by tool/build_daily.py into assets/daily_light.json.gz.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

import 'bible_repository.dart';

/// Where a quotation comes from.
class DailyPlace {
  const DailyPlace(this.book, this.chapter, this.verse, this.label);

  final int book;
  final int chapter;
  final int? verse;

  /// Such as "Psalms 37:23,24".
  final String label;

  Passage get target => Passage(book, chapter, verse);
}

/// Some words of the Bible, and where they are from where that is known.
class DailyQuote {
  const DailyQuote(this.text, this.place);

  final String text;
  final DailyPlace? place;
}

class DailyReading {
  const DailyReading({
    required this.month,
    required this.day,
    required this.evening,
    required this.key,
    required this.paragraphs,
    required this.places,
  });

  final int month;
  final int day;
  final bool evening;

  /// The verse the reading is built around.
  final DailyQuote key;

  /// Each paragraph is a run of quotations.
  final List<List<DailyQuote>> paragraphs;

  /// Every place quoted, in order.
  final List<DailyPlace> places;

  /// Whether each quotation is tied to its place. Where it is not, [places]
  /// are shown together.
  bool get matched => key.place != null;
}

class DailyLight {
  DailyLight._(this._readings);

  /// Reads the file as it is in assets/daily_light.json.gz.
  factory DailyLight.parse(List<int> packed) {
    final list = jsonDecode(utf8.decode(gzip.decode(packed))) as List;
    final readings = <int, DailyReading>{};
    for (final each in list.cast<Map<String, dynamic>>()) {
      final places = [
        for (final place in (each['r'] as List).cast<Map<String, dynamic>>())
          DailyPlace(
            place['b'] as int,
            place['c'] as int,
            place['v'] as int?,
            place['l'] as String,
          ),
      ];
      DailyQuote quote(List<dynamic> pair) => DailyQuote(
        pair[0] as String,
        pair[1] == null ? null : places[pair[1] as int],
      );
      final evening = each['p'] == 'E';
      final month = each['m'] as int;
      final day = each['d'] as int;
      readings[_slot(month, day, evening)] = DailyReading(
        month: month,
        day: day,
        evening: evening,
        key: quote(each['k'] as List),
        paragraphs: [
          for (final paragraph in each['q'] as List)
            [for (final pair in paragraph as List) quote(pair as List)],
        ],
        places: places,
      );
    }
    return DailyLight._(readings);
  }

  static Future<DailyLight>? _loaded;

  /// Opens the bundled readings, once.
  static Future<DailyLight> load([AssetBundle? bundle]) =>
      _loaded ??= (bundle ?? rootBundle)
          .load('assets/daily_light.json.gz')
          .then(
            (data) => DailyLight.parse(
              data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
            ),
          );

  final Map<int, DailyReading> _readings;

  static int _slot(int month, int day, bool evening) =>
      (month * 100 + day) * 2 + (evening ? 1 : 0);

  /// The reading for a day. On 29 February there is one of its own.
  DailyReading of(DateTime date, {required bool evening}) =>
      _readings[_slot(date.month, date.day, evening)]!;

  int get length => _readings.length;
}
