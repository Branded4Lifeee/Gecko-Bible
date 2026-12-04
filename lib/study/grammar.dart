/// Turns the grammar codes on tagged words into plain English. Anything not
/// recognised is left out rather than guessed.
String describeGrammar(String code, {required bool greek}) =>
    greek ? _greek(code) : _hebrew(code);

const _greekParts = {
  'N': 'noun',
  'V': 'verb',
  'A': 'adjective',
  'T': 'article',
  'P': 'personal pronoun',
  'R': 'relative pronoun',
  'D': 'demonstrative',
  'ADV': 'adverb',
  'CONJ': 'conjunction',
  'COND': 'conditional',
  'PREP': 'preposition',
  'PRT': 'particle',
  'INJ': 'interjection',
};
const _case = {
  'N': 'nominative (subject)',
  'G': 'genitive (of)',
  'D': 'dative (to or for)',
  'A': 'accusative (object)',
  'V': 'vocative (address)',
};
const _number = {'S': 'singular', 'P': 'plural', 'D': 'dual'};
const _gender = {'M': 'masculine', 'F': 'feminine', 'N': 'neuter'};
const _tense = {
  'P': 'present',
  'I': 'imperfect',
  'F': 'future',
  'A': 'aorist',
  'R': 'perfect',
  'L': 'pluperfect',
};
const _voice = {
  'A': 'active',
  'M': 'middle',
  'P': 'passive',
  'E': 'middle or passive',
  'D': 'middle form',
  'O': 'passive form',
  'N': 'middle or passive form',
};
const _mood = {
  'I': 'indicative (statement)',
  'S': 'subjunctive (possibility)',
  'O': 'optative (wish)',
  'M': 'imperative (command)',
  'N': 'infinitive',
  'P': 'participle',
};

String _join(Iterable<String?> parts) => parts.nonNulls.join(', ');

String _greek(String code) {
  final parts = code.split('-');
  final kind = _greekParts[parts.first];
  if (kind == null) return '';
  if (parts.length < 2) return kind;
  final form = parts[1];
  // Case, number and gender; pronouns may start with a person.
  List<String?> nominal(String text) {
    final person = RegExp(r'^[123]').stringMatch(text);
    final rest = person == null ? text : text.substring(1);
    return [
      if (person != null) _person(person),
      if (rest.isNotEmpty) _case[rest[0]],
      if (rest.length > 1) _number[rest[1]],
      if (rest.length > 2) _gender[rest[2]],
    ];
  }

  if (parts.first != 'V') {
    if (!const {'N', 'A', 'T', 'P', 'R', 'D'}.contains(parts.first)) {
      return kind;
    }
    return _join([kind, ...nominal(form)]);
  }
  // Tense, voice, mood; a leading 2 marks a second form of the tense.
  final verb = form.startsWith('2') ? form.substring(1) : form;
  if (verb.length < 3) return kind;
  final ending = parts.length > 2 ? parts[2] : '';
  return _join([
    kind,
    _tense[verb[0]],
    _voice[verb[1]],
    _mood[verb[2]],
    if (RegExp(r'^[123][SP]$').hasMatch(ending)) ...[
      _person(ending[0]),
      _number[ending[1]],
    ] else if (ending.isNotEmpty)
      ...nominal(ending),
  ]);
}

String? _person(String digit) => const {
  '1': 'first person',
  '2': 'second person',
  '3': 'third person',
}[digit];

const _hebrewGender = {
  'm': 'masculine',
  'f': 'feminine',
  'b': 'either gender',
  'c': 'common',
};
const _hebrewNumber = {'s': 'singular', 'p': 'plural', 'd': 'dual'};
const _state = {'a': null, 'c': 'construct (… of)', 'd': 'definite'};
const _stems = {
  'q': 'simple (qal)',
  'N': 'niphal',
  'p': 'piel',
  'P': 'pual',
  'h': 'hiphil',
  'H': 'hophal',
  't': 'hithpael',
};
const _aspects = {
  'p': 'perfect',
  'q': 'perfect after "and"',
  'i': 'imperfect',
  'w': 'narrative past',
  'h': 'cohortative',
  'j': 'jussive',
  'v': 'imperative',
  'r': 'participle',
  's': 'passive participle',
  'a': 'infinitive absolute',
  'c': 'infinitive construct',
};

String _hebrew(String code) {
  if (code.length < 2) return '';
  final aramaic = code[0] == 'A';
  final described = [
    for (final piece in code.substring(1).split('/'))
      if (piece.isNotEmpty) _piece(piece, aramaic),
  ].where((text) => text.isNotEmpty).join(' + ');
  return aramaic && described.isNotEmpty ? 'Aramaic: $described' : described;
}

String _piece(String piece, bool aramaic) {
  String? at(Map<String, String?> table, int index) =>
      index < piece.length ? table[piece[index]] : null;
  switch (piece[0]) {
    case 'N':
      if (piece.length > 1 && piece[1] == 'p') return 'proper name';
      return _join([
        'noun',
        at(_hebrewGender, 2),
        at(_hebrewNumber, 3),
        at(_state, 4),
      ]);
    case 'A':
      return _join([
        'adjective',
        at(_hebrewGender, 2),
        at(_hebrewNumber, 3),
        at(_state, 4),
      ]);
    case 'V':
      final aspect = at(_aspects, 2);
      final participle =
          piece.length > 2 && (piece[2] == 'r' || piece[2] == 's');
      return _join([
        'verb',
        // Aramaic stems differ from the Hebrew ones.
        if (!aramaic) at(_stems, 1),
        aspect,
        if (participle) ...[
          at(_hebrewGender, 3),
          at(_hebrewNumber, 4),
        ] else ...[
          if (piece.length > 3) _person(piece[3]),
          at(_hebrewGender, 4),
          at(_hebrewNumber, 5),
        ],
      ]);
    case 'C' || 'c':
      return '"and"';
    case 'R':
      return 'preposition';
    case 'D':
      return 'adverb';
    case 'P':
      return 'pronoun';
    case 'S':
      if (piece.length > 1 && piece[1] == 'p') {
        return _join([
          'pronoun ending',
          if (piece.length > 2) _person(piece[2]),
          at(_hebrewGender, 3),
          at(_hebrewNumber, 4),
        ]);
      }
      return 'ending';
    case 'T':
      return switch (piece.length > 1 ? piece[1] : '') {
        'd' => '"the"',
        'o' => 'object marker',
        'n' => 'negative',
        'r' => 'relative',
        'i' => 'question word',
        _ => 'particle',
      };
    default:
      return '';
  }
}
