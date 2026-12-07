import 'greek_marks.dart';

/// One letter of a Greek word without its marks.
class _Letter {
  _Letter(this.letter, this.marks);

  /// The plain lowercase letter, such as 'α'.
  final String letter;
  int marks;

  bool get stress => marks & 1 != 0;
  bool get diaeresis => marks & 4 != 0;
}

const _vowels = {'α', 'ε', 'η', 'ι', 'ο', 'υ', 'ω'};
const _stops = {'β', 'γ', 'δ', 'κ', 'π', 'τ', 'θ', 'φ', 'χ'};

/// The letters of [word], with the marks each carried, and nothing else.
List<_Letter> _letters(String word) {
  final letters = <_Letter>[];
  for (final rune in word.runes) {
    if (greekMarked[rune] case (final base, final marks)) {
      letters.add(_Letter(String.fromCharCode(base), marks));
    } else if (rune >= 0x03B1 && rune <= 0x03C9) {
      // The final sigma is a sigma.
      letters.add(_Letter(rune == 0x03C2 ? 'σ' : String.fromCharCode(rune), 0));
    } else if (rune >= 0x0391 && rune <= 0x03A9) {
      letters.add(_Letter(String.fromCharCode(rune + 32), 0));
    } else if (rune >= 0x0300 && rune <= 0x036F && letters.isNotEmpty) {
      // A mark that came apart from its letter.
      letters.last.marks |= switch (rune) {
        0x0300 || 0x0301 || 0x0342 => 1,
        0x0314 => 2,
        0x0308 => 4,
        0x0345 => 8,
        _ => 0,
      };
    }
  }
  return letters;
}

/// The letters of [word] alone: no accents, breathings or capitals, and no final
/// sigma. Two spellings of one form fold to the same string.
String plainGreek(String word) =>
    _letters(word).map((each) => each.letter).join();

/// Greek written the way a phone's Greek voice reads it: the breathing marks and
/// iota subscripts gone, and one stress mark where the old accents were.
///
/// Voices are made for the Greek of today, which has no breathings.
String speakableGreek(String text) => [
  for (final word in text.split(RegExp(r'[\s\-–—]+')))
    if (_speakable(word) case final said when said.isNotEmpty) said,
].join(' ');

const _toned = {
  'α': 'ά',
  'ε': 'έ',
  'η': 'ή',
  'ι': 'ί',
  'ο': 'ό',
  'υ': 'ύ',
  'ω': 'ώ',
};

String _speakable(String word) {
  final letters = _letters(word);
  final out = StringBuffer();
  for (final (index, each) in letters.indexed) {
    var c = each.letter;
    if (c == 'σ' && index == letters.length - 1) c = 'ς';
    if (each.diaeresis && (c == 'ι' || c == 'υ')) {
      c = switch ((c, each.stress)) {
        ('ι', true) => 'ΐ',
        ('ι', false) => 'ϊ',
        ('υ', true) => 'ΰ',
        _ => 'ϋ',
      };
    } else if (each.stress && _toned[c] != null) {
      c = _toned[c]!;
    }
    out.write(c);
  }
  return out.toString();
}

/// Respells a Greek word so that an English reader can say it, in the sounds of
/// Greek as it is spoken: "οὕτως" becomes "OO-tos" and "ἠγάπησεν" "ee-GAH-pee-sen".
///
/// The stressed syllable is in capitals. Greek of the first century was said
/// a little differently, and scholars teach other ways; this is a guide.
String sayGreek(String text) => [
  for (final word in text.split(RegExp(r'[\s\-–—]+')))
    if (_say(word) case final said when said.isNotEmpty) said,
].join(' ');

/// A letter or pair of letters as it is said, and which plain letter decides
/// how it joins a syllable.
class _Unit {
  _Unit.vowel(this.text, {this.stress = false}) : key = text, vowel = true;
  _Unit.consonant(this.key, this.text) : stress = false, vowel = false;

  /// The Greek letters of a vowel, or the plain letter of a consonant.
  final String key;

  /// A consonant's sound in English letters; a vowel's Greek letters.
  final String text;
  final bool vowel;
  final bool stress;
}

const _pairs = {'αι', 'ει', 'οι', 'υι', 'ου', 'αυ', 'ευ', 'ηυ'};
const _front = {'ε', 'η', 'ι', 'υ', 'αι', 'ει', 'οι', 'υι'};
const _voiceless = {'θ', 'κ', 'ξ', 'π', 'σ', 'τ', 'φ', 'χ', 'ψ'};

const _sounds = {
  'β': 'v',
  'δ': 'dh',
  'ζ': 'z',
  'θ': 'th',
  'κ': 'k',
  'λ': 'l',
  'μ': 'm',
  'ν': 'n',
  'ξ': 'ks',
  'π': 'p',
  'ρ': 'r',
  'σ': 's',
  'τ': 't',
  'φ': 'f',
  'χ': 'kh',
  'ψ': 'ps',
};

/// Whether the letter at [at] begins a front vowel, which softens a γ before it.
bool _soft(List<_Letter> letters, int at) {
  if (at >= letters.length) return false;
  final here = letters[at].letter;
  final next = at + 1 < letters.length ? letters[at + 1] : null;
  if (next != null && !next.diaeresis && _pairs.contains(here + next.letter)) {
    return _front.contains(here + next.letter);
  }
  return _front.contains(here);
}

bool _onset(List<_Unit> run) {
  final keys = [for (final unit in run) unit.key];
  return switch (keys.length) {
    1 => true,
    2 =>
      (_stops.contains(keys[0]) &&
              const {'λ', 'ρ', 'μ', 'ν'}.contains(keys[1])) ||
          (keys[0] == 'σ' && (_stops.contains(keys[1]) || keys[1] == 'μ')) ||
          (keys[0] == 'μ' && keys[1] == 'ν') ||
          const {'πτ', 'κτ', 'φθ', 'χθ'}.contains(keys.join()),
    3 =>
      keys[0] == 'σ' &&
          const {'κ', 'π', 'τ'}.contains(keys[1]) &&
          const {'ρ', 'λ'}.contains(keys[2]),
    _ => false,
  };
}

String _say(String word) {
  final letters = _letters(word);
  final units = <_Unit>[];
  for (var i = 0; i < letters.length; i++) {
    final here = letters[i];
    final next = i + 1 < letters.length ? letters[i + 1] : null;
    if (_vowels.contains(here.letter)) {
      if (next != null &&
          !next.diaeresis &&
          _pairs.contains(here.letter + next.letter)) {
        units.add(
          _Unit.vowel(
            here.letter + next.letter,
            stress: here.stress || next.stress,
          ),
        );
        i++;
      } else {
        units.add(_Unit.vowel(here.letter, stress: here.stress));
      }
      continue;
    }
    final c = here.letter;
    final start = units.isEmpty;
    if (c == 'γ' && !(start && next?.letter == 'κ') && next != null) {
      // γγ, γκ, γξ and γχ are an "ng" before the next sound.
      if (const {'γ', 'κ', 'ξ', 'χ'}.contains(next.letter)) {
        units.add(_Unit.consonant('ν', 'n'));
        if (next.letter == 'κ') {
          units.add(_Unit.consonant('γ', 'g'));
        } else if (next.letter == 'γ') {
          units.add(_Unit.consonant('γ', _soft(letters, i + 2) ? 'y' : 'g'));
        } else {
          units.add(_Unit.consonant(next.letter, _sounds[next.letter]!));
        }
        i++;
        continue;
      }
    }
    if (c == 'γ' && start && next?.letter == 'κ') {
      units.add(_Unit.consonant('γ', 'g'));
      i++;
      continue;
    }
    if (c == 'μ' && next?.letter == 'π') {
      if (!start) units.add(_Unit.consonant('μ', 'm'));
      units.add(_Unit.consonant('π', 'b'));
      i++;
      continue;
    }
    if (c == 'ν' && next?.letter == 'τ') {
      if (!start) units.add(_Unit.consonant('ν', 'n'));
      units.add(_Unit.consonant('τ', 'd'));
      i++;
      continue;
    }
    if (c == 'γ') {
      units.add(_Unit.consonant('γ', _soft(letters, i + 1) ? 'y' : 'g'));
      continue;
    }
    final sound = _sounds[c];
    if (sound != null) units.add(_Unit.consonant(c, sound));
  }

  // Divide into syllables: a vowel with the consonants that begin and end it.
  final nuclei = [
    for (final (index, unit) in units.indexed)
      if (unit.vowel) index,
  ];
  if (nuclei.isEmpty) return units.map((unit) => unit.text).join();
  // Where each syllable's own consonants begin.
  final onsets = <int>[0];
  for (var n = 1; n < nuclei.length; n++) {
    final between = units.sublist(nuclei[n - 1] + 1, nuclei[n]);
    // One consonant at least ends the syllable before, and the longest group
    // that can begin a word begins the next.
    var give = between.isEmpty ? 0 : 1;
    for (var take = 2; take < between.length; take++) {
      if (_onset(between.sublist(between.length - take))) give = take;
    }
    onsets.add(nuclei[n] - give);
  }
  final syllables = <String>[];
  var stressed = -1;
  for (var n = 0; n < nuclei.length; n++) {
    final from = onsets[n];
    final to = n + 1 < nuclei.length ? onsets[n + 1] : units.length;
    final onset = units.sublist(from, nuclei[n]);
    final coda = units.sublist(nuclei[n] + 1, to);
    final nucleus = units[nuclei[n]];
    final closed = coda.isNotEmpty;
    final next = to < units.length ? units[to] : null;
    final vowel = switch (nucleus.text) {
      'α' => 'ah',
      'ε' || 'αι' => closed ? 'e' : 'eh',
      'ο' || 'ω' => closed ? 'o' : 'oh',
      'ου' => 'oo',
      'αυ' => _glide('a', next),
      'ευ' => _glide('e', next),
      'ηυ' => _glide('ee', next),
      _ => 'ee',
    };
    if (nucleus.stress && stressed < 0) stressed = n;
    syllables.add(
      onset.map((unit) => unit.text).join() +
          vowel +
          coda.map((unit) => unit.text).join(),
    );
  }
  if (syllables.length > 1 && stressed >= 0) {
    syllables[stressed] = syllables[stressed].toUpperCase();
  }
  return syllables.join('-');
}

/// Where a "v" or an "f" ends a vowel: it follows the next sound.
String _glide(String vowel, _Unit? next) =>
    '$vowel${next != null && _voiceless.contains(next.key) ? 'f' : 'v'}';
