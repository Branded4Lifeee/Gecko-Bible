import 'dart:convert';
import 'dart:io' show gzip;

import 'package:flutter/services.dart';

/// One stretch of a book in its outline: a title and where it starts.
class GuidePart {
  const GuidePart({
    required this.label,
    required this.chapter,
    required this.verse,
    required this.show,
  });

  final String label;
  final int chapter;

  /// Null when the part starts at the top of a chapter.
  final int? verse;

  /// The stretch as it is written, such as "chapters 1–11" or "12:1–25:11".
  final String show;
}

/// A verse worth knowing, or a few verses in a row.
class GuideVerse {
  const GuideVerse({required this.chapter, required this.verse, this.end});

  final int chapter;
  final int? verse;

  /// The last verse of the stretch, when it is more than one.
  final int? end;
}

/// The short guide to one book: who wrote it and when, what it is, an
/// outline, verses to know and one thing to look for.
class BookGuide {
  const BookGuide({
    required this.who,
    required this.about,
    required this.watch,
    required this.parts,
    required this.verses,
  });

  final String who;
  final String about;
  final String watch;
  final List<GuidePart> parts;
  final List<GuideVerse> verses;
}

/// The guides to all the books, read from a file inside the app.
class BookGuides {
  const BookGuides._(this._byCode);

  final Map<String, BookGuide> _byCode;

  static BookGuides? _loaded;

  /// Reads the file once, then keeps it for the rest of the session.
  static Future<BookGuides> load([AssetBundle? bundle]) async {
    final loaded = _loaded;
    if (loaded != null) return loaded;
    final data = await (bundle ?? rootBundle).load('assets/guides.json.gz');
    return _loaded = parse(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    );
  }

  static BookGuides parse(List<int> packed) {
    final map = jsonDecode(utf8.decode(gzip.decode(packed))) as Map;
    return BookGuides._({
      for (final entry in map.entries)
        entry.key as String: _guide(entry.value as List),
    });
  }

  static BookGuide _guide(List fields) => BookGuide(
    who: fields[0] as String,
    about: fields[1] as String,
    watch: fields[2] as String,
    parts: [
      for (final part in fields[3] as List)
        GuidePart(
          label: (part as List)[0] as String,
          chapter: part[1] as int,
          verse: part[2] as int?,
          show: part[3] as String,
        ),
    ],
    verses: [
      for (final verse in fields[4] as List)
        GuideVerse(
          chapter: (verse as List)[0] as int,
          verse: verse[1] as int?,
          end: verse[2] as int?,
        ),
    ],
  );

  /// The guide for the book with this short code, such as "GEN".
  BookGuide? of(String code) => _byCode[code];

  int get length => _byCode.length;
}
