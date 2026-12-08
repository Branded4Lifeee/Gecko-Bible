import 'dart:convert';
import 'dart:io' show gzip;

import 'package:flutter/services.dart';

/// One letter of the Greek or Hebrew alphabet, with a word to meet it in.
class AlphabetLetter {
  const AlphabetLetter({
    required this.mark,
    required this.alternate,
    required this.name,
    required this.sound,
    required this.strong,
    required this.word,
    required this.translit,
    required this.gloss,
  });

  /// The capital in Greek, the letter itself in Hebrew.
  final String mark;

  /// The small letter in Greek, the form used at the end of a word in
  /// Hebrew; empty where there is none.
  final String alternate;
  final String name;
  final String sound;

  /// The example word: its Strong's number, as written, how it is said in
  /// the lexicon's spelling, and what it means.
  final String strong;
  final String word;
  final String translit;
  final String gloss;
}

/// A common word to practice: its dictionary form and meaning, and how many
/// times the Bible text uses it.
class VocabWord {
  const VocabWord({
    required this.strong,
    required this.lemma,
    required this.translit,
    required this.gloss,
    required this.uses,
  });

  final String strong;
  final String lemma;
  final String translit;
  final String gloss;
  final int uses;
}

/// The letters and the words to practice for one language.
class VocabLanguage {
  const VocabLanguage({required this.letters, required this.words});

  final List<AlphabetLetter> letters;
  final List<VocabWord> words;
}

/// The Greek and Hebrew alphabets and word lists, read from a file inside
/// the app.
class Vocab {
  const Vocab._(this.greek, this.hebrew);

  final VocabLanguage greek;
  final VocabLanguage hebrew;

  static Vocab? _loaded;

  /// Reads the file once, then keeps it for the rest of the session.
  static Future<Vocab> load([AssetBundle? bundle]) async {
    final loaded = _loaded;
    if (loaded != null) return loaded;
    final data = await (bundle ?? rootBundle).load('assets/vocab.json.gz');
    return _loaded = parse(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    );
  }

  static Vocab parse(List<int> packed) {
    final map = jsonDecode(utf8.decode(gzip.decode(packed))) as Map;
    return Vocab._(
      _language(map['greek'] as Map),
      _language(map['hebrew'] as Map),
    );
  }

  static VocabLanguage _language(Map map) => VocabLanguage(
    letters: [
      for (final row in map['letters'] as List)
        AlphabetLetter(
          mark: (row as List)[0] as String,
          alternate: row[1] as String,
          name: row[2] as String,
          sound: row[3] as String,
          strong: row[4] as String,
          word: row[5] as String,
          translit: row[6] as String,
          gloss: row[7] as String,
        ),
    ],
    words: [
      for (final row in map['words'] as List)
        VocabWord(
          strong: (row as List)[0] as String,
          lemma: row[1] as String,
          translit: row[2] as String,
          gloss: row[3] as String,
          uses: row[4] as int,
        ),
    ],
  );
}
