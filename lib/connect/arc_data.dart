/// Every cross-reference of the app, read from assets/arcs.bin.gz (made by
/// tool/make_arcs.py), and the drawing of them all as arcs over one line that
/// runs from Genesis to Revelation. Plain Dart, so it can run in the
/// background and in tools.
library;

import 'dart:convert';
import 'dart:io' show gzip;
import 'dart:math' as math;
import 'dart:typed_data';

/// What a link joins, which decides the color it is drawn in.
enum ArcKind {
  oldOld('Old Testament to Old Testament', 0xffe6bd62),
  newNew('New Testament to New Testament', 0xff72aeff),
  mixed('Old Testament to New Testament', 0xffff8fa8),
  apocrypha('Apocrypha, either end', 0xff5fdcae);

  const ArcKind(this.title, this.color);

  final String title;
  final int color;
}

class ArcBook {
  const ArcBook(
    this.code,
    this.name,
    this.section,
    this.start,
    this.count,
    this.chapters,
  );

  final String code;
  final String name;
  final String section;

  /// Where the book begins on the line, counted in verses.
  final int start;
  final int count;

  /// How many verses each chapter has.
  final List<int> chapters;

  int get end => start + count;
}

class ArcData {
  ArcData._(this.books, this.verses, this.from, this.to, this.weight)
    : bookOf = _bookOf(books, verses),
      kinds = _kinds(books, verses, from, to);

  /// Reads the file: the gzip of the header and the three lists.
  factory ArcData.parse(Uint8List packed) {
    final bytes = Uint8List.fromList(gzip.decode(packed));
    final view = ByteData.sublistView(bytes);
    if (utf8.decode(bytes.sublist(0, 4)) != 'GBA1') {
      throw const FormatException('Not a link file');
    }
    final headerLength = view.getUint32(4, Endian.little);
    final header =
        jsonDecode(utf8.decode(bytes.sublist(8, 8 + headerLength)))
            as Map<String, dynamic>;
    final count = header['links'] as int;
    final at = 8 + headerLength;
    Uint16List shorts(int offset) {
      final list = Uint16List(count);
      for (var i = 0; i < count; i++) {
        list[i] = view.getUint16(offset + 2 * i, Endian.little);
      }
      return list;
    }

    return ArcData._(
      [
        for (final book in header['books'] as List)
          ArcBook(
            book[0] as String,
            book[1] as String,
            book[2] as String,
            book[3] as int,
            book[4] as int,
            [for (final n in book[5] as List) n as int],
          ),
      ],
      header['verses'] as int,
      shorts(at),
      shorts(at + 2 * count),
      Uint8List.sublistView(bytes, at + 4 * count, at + 5 * count),
    );
  }

  final List<ArcBook> books;

  /// The number of places on the line: one for each verse.
  final int verses;

  /// Where each link starts and ends on the line (never before the start),
  /// and how well attested it is, 1 to 255.
  final Uint16List from;
  final Uint16List to;
  final Uint8List weight;

  /// The book at each place on the line.
  final Uint8List bookOf;

  /// The [ArcKind] of each link, by its index in [ArcKind.values].
  final Uint8List kinds;

  int get links => from.length;

  static Uint8List _bookOf(List<ArcBook> books, int verses) {
    final of = Uint8List(verses);
    for (final (i, book) in books.indexed) {
      of.fillRange(book.start, book.end, i);
    }
    return of;
  }

  static Uint8List _kinds(
    List<ArcBook> books,
    int verses,
    Uint16List from,
    Uint16List to,
  ) {
    final of = _bookOf(books, verses);
    int side(int place) => switch (books[of[place]].section) {
      'Old Testament' => 0,
      'New Testament' => 1,
      _ => 2,
    };
    final kinds = Uint8List(from.length);
    for (var i = 0; i < from.length; i++) {
      final a = side(from[i]), b = side(to[i]);
      kinds[i] =
          (a == 2 || b == 2
                  ? ArcKind.apocrypha
                  : a != b
                  ? ArcKind.mixed
                  : a == 0
                  ? ArcKind.oldOld
                  : ArcKind.newNew)
              .index;
    }
    return kinds;
  }

  /// How many links there are of each kind.
  Map<ArcKind, int> get kindCounts {
    final counts = List.filled(ArcKind.values.length, 0);
    for (final kind in kinds) {
      counts[kind]++;
    }
    return {for (final kind in ArcKind.values) kind: counts[kind.index]};
  }

  /// The book that holds a place on the line, by its index in [books].
  int bookAt(int place) => bookOf[place.clamp(0, verses - 1)];

  /// For one book: how many links begin or end in it, and with how many of
  /// them each book (including itself) is at the other end.
  (int, List<int>) partners(int book) {
    final others = List.filled(books.length, 0);
    var total = 0;
    for (var i = 0; i < links; i++) {
      final a = bookOf[from[i]], b = bookOf[to[i]];
      if (a == book) {
        others[b]++;
        total++;
      } else if (b == book) {
        others[a]++;
        total++;
      }
    }
    return (total, others);
  }
}

/// What to draw: all the links, on a picture [width] by [height] pixels. With
/// a [highlight] (a book's index in [ArcData.books]) the links that touch that
/// book stand out and the rest fade.
class ArcDrawing {
  const ArcDrawing(this.data, this.width, this.height, {this.highlight = -1});

  final ArcData data;
  final int width;
  final int height;
  final int highlight;
}

/// The look of the picture: how deep the sky is, and how arcs are shaped.
const arcBackground = 0xff0b1330;
const arcHeightOfHalfSpan = 0.6;

/// Draws every link as an arc over the baseline at the foot of the picture,
/// longer links higher, and returns the pixels (RGBA, one row after another).
/// Where arcs overlap they build up, so the crowded places glow.
Uint8List drawArcs(ArcDrawing job) {
  final data = job.data;
  final width = job.width, height = job.height;
  final base = height - 4;
  final scale = width / data.verses;
  final density = [for (final _ in ArcKind.values) Uint32List(width * height)];
  final highlight = job.highlight;
  const step = 1.3; // pixels along the curve between dots
  for (var i = 0; i < data.links; i++) {
    final a = data.from[i], b = data.to[i];
    var w = data.weight[i];
    if (highlight >= 0 &&
        data.bookOf[a] != highlight &&
        data.bookOf[b] != highlight) {
      w = (w >> 3) + 1;
    }
    final cells = density[data.kinds[i]];
    final xa = (a + 0.5) * scale, xb = (b + 0.5) * scale;
    final r = (xb - xa) / 2;
    if (r < 0.75) {
      // Too short to curve: a dot above the baseline.
      cells[(base - 1) * width + xa.toInt()] += w;
      continue;
    }
    final centre = xa + r;
    final high = r * arcHeightOfHalfSpan;
    final turn = step / r;
    final cd = math.cos(turn), sd = math.sin(turn);
    var c = -1.0, s = 0.0;
    final steps = (math.pi / turn).ceil();
    for (var n = 0; n <= steps; n++) {
      cells[(base - (high * s).toInt()) * width + (centre + r * c).toInt()] +=
          w;
      final next = c * cd + s * sd;
      s = s * cd - c * sd;
      c = next;
    }
  }
  final pixels = Uint8List(width * height * 4);
  final bg = arcBackground;
  final back = [(bg >> 16) & 255, (bg >> 8) & 255, bg & 255];
  final tint = [
    for (final kind in ArcKind.values)
      [(kind.color >> 16) & 255, (kind.color >> 8) & 255, kind.color & 255],
  ];
  // How bright a place is depends on how many arcs cross it, measured
  // against the busiest few: a crowd glows, a single arc is a thread.
  final total = Uint32List(width * height);
  final sample = <int>[];
  for (var p = 0; p < width * height; p++) {
    var sum = 0;
    for (final cells in density) {
      sum += cells[p];
    }
    total[p] = sum;
    if (sum > 0 && p % 5 == 0) sample.add(sum);
  }
  sample.sort();
  final top = sample.isEmpty
      ? 1.0
      : sample[(sample.length * 0.985).toInt()] + 1.0;
  for (var p = 0; p < width * height; p++) {
    final sum = total[p];
    final o = p * 4;
    pixels[o + 3] = 255;
    if (sum == 0) {
      pixels[o] = back[0];
      pixels[o + 1] = back[1];
      pixels[o + 2] = back[2];
      continue;
    }
    final level = math.min(1.0, math.pow(sum / top, 0.5)) * 0.97 + 0.03;
    var red = 0.0, green = 0.0, blue = 0.0;
    for (var k = 0; k < tint.length; k++) {
      final share = density[k][p] / sum;
      red += tint[k][0] * share;
      green += tint[k][1] * share;
      blue += tint[k][2] * share;
    }
    pixels[o] = (back[0] + (red - back[0]) * level).toInt();
    pixels[o + 1] = (back[1] + (green - back[1]) * level).toInt();
    pixels[o + 2] = (back[2] + (blue - back[2]) * level).toInt();
  }
  return pixels;
}
