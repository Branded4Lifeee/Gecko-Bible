import 'dart:convert';
import 'dart:io' show gzip;

import 'package:flutter/services.dart';

/// How closely a New Testament verse follows a verse it points back to.
enum QuoteKind {
  /// Shares a long run of words with an Old Testament verse, or the same
  /// words after "it is written" or a phrase like it.
  quotation,

  /// Shares a shorter run of words.
  echo,

  /// A writer names a book outside the Old Testament.
  outsideQuoted,

  /// Points back to a book outside the Old Testament without naming it.
  outsideEcho;

  bool get outside => this == outsideQuoted || this == outsideEcho;

  String get title => switch (this) {
    quotation => 'Quotation',
    echo => 'Echo',
    outsideQuoted => 'Quoted',
    outsideEcho => 'Echo',
  };
}

/// One place where a New Testament verse draws on an older writing.
class Quote {
  const Quote({
    required this.book,
    required this.chapter,
    required this.verse,
    required this.sourceBook,
    required this.sourceChapter,
    required this.sourceVerse,
    required this.kind,
    required this.shared,
    this.sourceEnd,
  });

  final int book;
  final int chapter;
  final int verse;
  final int sourceBook;
  final int sourceChapter;
  final int sourceVerse;
  final int? sourceEnd;
  final QuoteKind kind;

  /// The words the two share, or for a book outside the Old Testament a
  /// sentence about the link.
  final String shared;
}

/// The links from the New Testament back to older writings, read from a file
/// inside the app.
class Quotes {
  const Quotes._(this.all);

  final List<Quote> all;

  static Quotes? _loaded;

  static Future<Quotes> load([AssetBundle? bundle]) async {
    final loaded = _loaded;
    if (loaded != null) return loaded;
    final data = await (bundle ?? rootBundle).load('assets/quotes.json.gz');
    return _loaded = parse(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    );
  }

  static Quotes parse(List<int> packed) {
    final rows = jsonDecode(utf8.decode(gzip.decode(packed))) as List;
    return Quotes._([
      for (final row in rows)
        Quote(
          book: (row as List)[0] as int,
          chapter: row[1] as int,
          verse: row[2] as int,
          sourceBook: row[3] as int,
          sourceChapter: row[4] as int,
          sourceVerse: row[5] as int,
          sourceEnd: row[6] as int?,
          kind: switch (row[7] as int) {
            1 => QuoteKind.quotation,
            2 => QuoteKind.outsideQuoted,
            3 => QuoteKind.outsideEcho,
            _ => QuoteKind.echo,
          },
          shared: row[8] as String,
        ),
    ]);
  }

  /// The links to the Old Testament.
  Iterable<Quote> get oldTestament => all.where((q) => !q.kind.outside);

  /// The links to books outside the Old Testament.
  Iterable<Quote> get outside => all.where((q) => q.kind.outside);
}
