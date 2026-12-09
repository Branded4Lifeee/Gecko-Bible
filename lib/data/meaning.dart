import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/services.dart';

import 'bible_repository.dart';

/// A verse found by what it means, and how close it is, from 0 to 1.
class MeaningHit {
  const MeaningHit(this.passage, this.score);

  final Passage passage;
  final double score;
}

/// Paragraphs worked out ahead of a search, one phrase each; see
/// [MeaningIndex.embedAll].
class MeaningDocs {
  MeaningDocs._(this.vectors, this.weights);

  final Int8List vectors;

  /// What each phrase was multiplied by; 0 where it has no known word.
  final List<double> weights;
}

/// Finds verses whose meaning is close to a few words, without the words
/// being the same. Everything is read from assets/meaning.bin and worked out
/// on the phone; nothing typed leaves it. See tool/build_meaning.py.
///
/// A word is split into pieces, each piece has a list of numbers, and a phrase
/// is the average of its pieces. Each verse had its average worked out when the
/// file was made, so a search is one pass over them.
class MeaningIndex {
  MeaningIndex._({
    required this.dims,
    required this.scale,
    required Map<String, int> vocabulary,
    required Int8List pieces,
    required Uint8List places,
    required Int8List vectors,
  }) : _vocabulary = vocabulary,
       _pieces = pieces,
       _places = places,
       _vectors = vectors,
       verses = places.length ~/ _placeSize;

  /// Numbers per word piece and per verse.
  final int dims;

  /// What a stored verse is multiplied by to be a length of one.
  final double scale;

  /// How many verses can be found.
  final int verses;

  final Map<String, int> _vocabulary;
  final Int8List _pieces;
  final Uint8List _places;
  final Int8List _vectors;

  static const _placeSize = 5;
  static const _longestWord = 100;

  /// Reads the file. [read] is how an asset is read.
  static Future<MeaningIndex> load([
    Future<ByteData> Function(String path)? read,
  ]) async {
    final data = await (read ?? rootBundle.load)('assets/meaning.bin');
    final bytes = data.buffer.asUint8List(
      data.offsetInBytes,
      data.lengthInBytes,
    );
    final head = ByteData.sublistView(bytes);
    if (bytes.length < 32 || utf8.decode(bytes.sublist(0, 4)) != 'GMNG') {
      throw const FormatException('Not a meaning file');
    }
    final version = head.getUint32(4, Endian.little);
    final dims = head.getUint32(8, Endian.little);
    final tokens = head.getUint32(12, Endian.little);
    final verses = head.getUint32(16, Endian.little);
    final vocabBytes = head.getUint32(20, Endian.little);
    final scale = head.getFloat32(24, Endian.little);
    if (version != 1 || dims == 0 || dims > 512) {
      throw const FormatException('A meaning file this version cannot read');
    }
    var at = 28;
    final words = utf8.decode(bytes.sublist(at, at + vocabBytes)).split('\n');
    at += vocabBytes;
    if (words.length != tokens) {
      throw const FormatException('Damaged meaning file');
    }
    final pieces = Int8List.sublistView(bytes, at, at + tokens * dims);
    at += tokens * dims;
    final places = Uint8List.sublistView(bytes, at, at + verses * _placeSize);
    at += verses * _placeSize;
    final vectors = Int8List.sublistView(bytes, at, at + verses * dims);
    return MeaningIndex._(
      dims: dims,
      scale: scale,
      vocabulary: {for (final (id, word) in words.indexed) word: id},
      pieces: pieces,
      places: places,
      vectors: vectors,
    );
  }

  static Future<MeaningIndex?>? _shared;

  /// The one copy kept while the app runs; null where the file cannot be read.
  static Future<MeaningIndex?> shared() => _shared ??= load()
      .then<MeaningIndex?>((index) => index)
      .catchError((Object _) => null);

  /// The ids of the word pieces of [text], as the model cuts it up: lower case,
  /// accents dropped, punctuation on its own. A word with no pieces in the
  /// list is left out.
  List<int> pieceIds(String text) {
    final ids = <int>[];
    for (final word in _words(text)) {
      final found = _cut(word);
      if (found != null) ids.addAll(found);
    }
    return ids;
  }

  List<int>? _cut(List<int> word) {
    if (word.length > _longestWord) return null;
    final found = <int>[];
    var start = 0;
    while (start < word.length) {
      var end = word.length;
      int? id;
      while (start < end) {
        final piece = String.fromCharCodes(word, start, end);
        id = _vocabulary[start > 0 ? '##$piece' : piece];
        if (id != null) break;
        end--;
      }
      if (id == null) return null;
      found.add(id);
      start = end;
    }
    return found;
  }

  /// [text] as a phrase: the average of its word pieces, made a length of one
  /// and kept as small whole numbers so that comparing is quick, with the
  /// number it was multiplied by. Null where no word of it is known.
  (Int32List, double)? _phrase(String text) {
    final ids = pieceIds(text);
    if (ids.isEmpty) return null;
    final sum = Float64List(dims);
    for (final id in ids) {
      final from = id * dims;
      for (var d = 0; d < dims; d++) {
        sum[d] += _pieces[from + d];
      }
    }
    var length = 0.0;
    for (final value in sum) {
      length += value * value;
    }
    if (length == 0) return null;
    // The phrase is made a length of one, then kept as small whole numbers
    // so that comparing it with each verse is quick.
    final unit = 1 / sqrt(length);
    var biggest = 0.0;
    for (final value in sum) {
      biggest = max(biggest, (value * unit).abs());
    }
    final weight = 127 / biggest;
    final phrase = Int32List(dims);
    for (var d = 0; d < dims; d++) {
      phrase[d] = (sum[d] * unit * weight).round();
    }
    return (phrase, weight);
  }

  /// Works out the phrase of each of [texts], to be searched with [rankDocs].
  /// This is quick enough to do on the phone for a few hundred paragraphs.
  MeaningDocs embedAll(List<String> texts) {
    final docs = MeaningDocs._(
      Int8List(texts.length * dims),
      List<double>.filled(texts.length, 0),
    );
    _embedRows(texts, docs, 0, texts.length);
    return docs;
  }

  /// Like [embedAll] for thousands of paragraphs: it works in steps and lets
  /// the screen draw between them, so typing is never held up.
  Future<MeaningDocs> embedAllInSteps(
    List<String> texts, {
    int step = 300,
  }) async {
    final docs = MeaningDocs._(
      Int8List(texts.length * dims),
      List<double>.filled(texts.length, 0),
    );
    for (var from = 0; from < texts.length; from += step) {
      _embedRows(texts, docs, from, min(from + step, texts.length));
      await Future<void>.delayed(Duration.zero);
    }
    return docs;
  }

  void _embedRows(List<String> texts, MeaningDocs docs, int from, int to) {
    for (var row = from; row < to; row++) {
      final made = _phrase(texts[row]);
      if (made == null) continue;
      docs.weights[row] = made.$2;
      for (var d = 0; d < dims; d++) {
        docs.vectors[row * dims + d] = made.$1[d];
      }
    }
  }

  /// The places in [docs] closest in meaning to [query] as (row, closeness),
  /// closest first, only those closer than [least].
  List<(int, double)> rankDocs(
    String query,
    MeaningDocs docs, {
    int limit = 5,
    double least = 0.45,
  }) {
    final made = _phrase(query);
    if (made == null) return const [];
    final (phrase, weight) = made;
    final found = <(int, double)>[];
    for (var row = 0; row < docs.weights.length; row++) {
      if (docs.weights[row] == 0) continue;
      var dot = 0;
      for (var d = 0; d < dims; d++) {
        dot += phrase[d] * docs.vectors[row * dims + d];
      }
      final score = dot / (weight * docs.weights[row]);
      if (score >= least) found.add((row, score));
    }
    found.sort((a, b) => b.$2.compareTo(a.$2));
    return found.take(limit).toList();
  }

  /// The verses closest in meaning to [query], closest first. [allow] says
  /// which books may be used. Verses closer than [least] are the only ones
  /// returned, so a phrase that means nothing here finds nothing.
  List<MeaningHit> find(
    String query, {
    int limit = 12,
    bool Function(int book)? allow,
    double least = 0.45,
  }) {
    final made = _phrase(query);
    if (made == null) return const [];
    final (phrase, weight) = made;
    // A stored verse is a length of `scale`; the phrase is `weight` times one.
    final cosine = 1 / (scale * weight);
    final book = ByteData.sublistView(_places);
    final best = <(double, int)>[];
    var floor = least;
    for (var row = 0; row < verses; row++) {
      if (allow != null && !allow(_places[row * _placeSize])) continue;
      var dot = 0;
      final from = row * dims;
      for (var d = 0; d < dims; d++) {
        dot += phrase[d] * _vectors[from + d];
      }
      final score = dot * cosine;
      if (score < floor) continue;
      var at = best.length;
      while (at > 0 && best[at - 1].$1 < score) {
        at--;
      }
      if (at >= limit) continue;
      best.insert(at, (score, row));
      if (best.length > limit) best.removeLast();
      if (best.length == limit) floor = max(floor, best.last.$1);
    }
    return [
      for (final (score, row) in best)
        MeaningHit(
          Passage(
            _places[row * _placeSize],
            book.getUint16(row * _placeSize + 1, Endian.little),
            book.getUint16(row * _placeSize + 3, Endian.little),
          ),
          score,
        ),
    ];
  }

  /// [text] cut into words, each as code points: lower case, accents dropped,
  /// punctuation alone, spaces between.
  static Iterable<List<int>> _words(String text) sync* {
    var word = <int>[];
    for (final rune in text.toLowerCase().runes) {
      var code = rune;
      if (_space(code)) {
        if (word.isNotEmpty) yield word;
        word = [];
        continue;
      }
      if (code == 0 || code == 0xFFFD || _control(code)) continue;
      // A mark on its own, as in text with the accent as a separate letter.
      if (code >= 0x300 && code <= 0x36F) continue;
      final plain = _accented.indexOf(String.fromCharCode(code));
      if (plain >= 0) code = _plain.codeUnitAt(plain);
      if (_punctuation(code) || _chinese(code)) {
        if (word.isNotEmpty) yield word;
        word = [];
        yield [code];
        continue;
      }
      word.add(code);
    }
    if (word.isNotEmpty) yield word;
  }

  static bool _space(int code) =>
      code == 0x20 ||
      code == 0x09 ||
      code == 0x0A ||
      code == 0x0D ||
      code == 0xA0 ||
      code == 0x1680 ||
      (code >= 0x2000 && code <= 0x200A) ||
      code == 0x202F ||
      code == 0x205F ||
      code == 0x3000;

  static bool _control(int code) =>
      code < 0x20 ||
      (code >= 0x7F && code < 0xA0) ||
      (code >= 0x200B && code <= 0x200F) ||
      (code >= 0x202A && code <= 0x202E) ||
      (code >= 0x2060 && code <= 0x2064) ||
      code == 0xFEFF ||
      code == 0xAD;

  static bool _punctuation(int code) =>
      (code >= 33 && code <= 47) ||
      (code >= 58 && code <= 64) ||
      (code >= 91 && code <= 96) ||
      (code >= 123 && code <= 126) ||
      code == 0xA1 ||
      code == 0xA7 ||
      code == 0xAB ||
      code == 0xB6 ||
      code == 0xB7 ||
      code == 0xBB ||
      code == 0xBF ||
      (code >= 0x2010 && code <= 0x2027) ||
      (code >= 0x2030 && code <= 0x205E) ||
      (code >= 0x3001 && code <= 0x3003) ||
      (code >= 0x3008 && code <= 0x3011) ||
      (code >= 0xFF01 && code <= 0xFF0F);

  static bool _chinese(int code) =>
      (code >= 0x4E00 && code <= 0x9FFF) ||
      (code >= 0x3400 && code <= 0x4DBF) ||
      (code >= 0x20000 && code <= 0x2A6DF) ||
      (code >= 0xF900 && code <= 0xFAFF);

  static const _accented =
      'ÀÁÂÃÄÅÇÈÉÊËÌÍÎÏÑÒÓÔÕÖÙÚÛÜÝàáâãäåçèéêëìíîïñòóôõöùúûüýÿĀāĂăĄąĆćĈĉĊċČčĎďĒēĔĕĖėĘęĚěĜĝĞğĠġĢģĤĥĨĩĪīĬĭĮįİĴĵĶķĹĺĻļĽľŃńŅņŇňŌōŎŏŐőŔŕŖŗŘřŚśŜŝŞşŠšŢţŤťŨũŪūŬŭŮůŰűŲųŴŵŶŷŸŹźŻżŽžƠơƯưǍǎǏǐǑǒǓǔǕǖǗǘǙǚǛǜǞǟǠǡǦǧǨǩǪǫǬǭǰǴǵǸǹǺǻȀȁȂȃȄȅȆȇȈȉȊȋȌȍȎȏȐȑȒȓȔȕȖȗȘșȚțȞȟȦȧȨȩȪȫȬȭȮȯȰȱȲȳḀḁḂḃḄḅḆḇḈḉḊḋḌḍḎḏḐḑḒḓḔḕḖḗḘḙḚḛḜḝḞḟḠḡḢḣḤḥḦḧḨḩḪḫḬḭḮḯḰḱḲḳḴḵḶḷḸḹḺḻḼḽḾḿṀṁṂṃṄṅṆṇṈṉṊṋṌṍṎṏṐṑṒṓṔṕṖṗṘṙṚṛṜṝṞṟṠṡṢṣṤṥṦṧṨṩṪṫṬṭṮṯṰṱṲṳṴṵṶṷṸṹṺṻṼṽṾṿẀẁẂẃẄẅẆẇẈẉẊẋẌẍẎẏẐẑẒẓẔẕẖẗẘẙẠạẢảẤấẦầẨẩẪẫẬậẮắẰằẲẳẴẵẶặẸẹẺẻẼẽẾếỀềỂểỄễỆệỈỉỊịỌọỎỏỐốỒồỔổỖỗỘộỚớỜờỞởỠỡỢợỤụỦủỨứỪừỬửỮữỰựỲỳỴỵỶỷỸỹ';
  static const _plain =
      'AAAAAACEEEEIIIINOOOOOUUUUYaaaaaaceeeeiiiinooooouuuuyyAaAaAaCcCcCcCcDdEeEeEeEeEeGgGgGgGgHhIiIiIiIiIJjKkLlLlLlNnNnNnOoOoOoRrRrRrSsSsSsSsTtTtUuUuUuUuUuUuWwYyYZzZzZzOoUuAaIiOoUuUuUuUuUuAaAaGgKkOoOojGgNnAaAaAaEeEeIiIiOoOoRrRrUuUuSsTtHhAaEeOoOoOoOoYyAaBbBbBbCcDdDdDdDdDdEeEeEeEeEeFfGgHhHhHhHhHhIiIiKkKkKkLlLlLlLlMmMmMmNnNnNnNnOoOoOoOoPpPpRrRrRrRrSsSsSsSsSsTtTtTtTtUuUuUuUuUuVvVvWwWwWwWwWwXxXxYyZzZzZzhtwyAaAaAaAaAaAaAaAaAaAaAaAaEeEeEeEeEeEeEeEeIiIiOoOoOoOoOoOoOoOoOoOoOoOoUuUuUuUuUuUuUuYyYyYyYy';
}
