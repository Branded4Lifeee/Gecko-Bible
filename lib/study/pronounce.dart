import 'greek_sound.dart';

/// How to say a tagged word: the sound guide, and for Greek the scholars'
/// spelling beside it. [hebrew] is true for the Hebrew and Aramaic books.
String soundOf({
  required bool hebrew,
  required String text,
  required String translit,
}) {
  if (hebrew) return sayIt(translit);
  final said = sayGreek(text);
  return translit.isEmpty || said.isEmpty ? said : '$said  ($translit)';
}

/// Turns the scholarly spelling of a Hebrew or Aramaic word, such as
/// "be.re.Shit", into one an English reader can say: "beh-reh-SHEET".
///
/// In the source, dots part the syllables and a capital marks the stress. Greek
/// spellings read well as they are and must not be passed in.
String sayIt(String spelling) => [
  for (final word in spelling.split(RegExp(r'[-\s]+')))
    if (_word(word) case final said when said.isNotEmpty) said,
].join(' ');

String _word(String word) {
  final syllables = [
    for (final each in word.split('.'))
      if (each.replaceAll(RegExp('[^A-Za-zōŌ]'), '') case final letters
          when letters.isNotEmpty)
        letters,
  ];
  // Names begin with a capital as well, so the last one marked is the stress.
  final stress = syllables.length < 2
      ? -1
      : syllables.lastIndexWhere((each) => each != each.toLowerCase());
  return [
    for (final (index, syllable) in syllables.indexed)
      index == stress
          ? _syllable(syllable.toLowerCase()).toUpperCase()
          : _syllable(syllable.toLowerCase()),
  ].join('-');
}

String _syllable(String syllable) {
  final sounds = syllable
      .replaceAll('ch', 'kh')
      .replaceAll('tz', 'ts')
      .replaceAll('ph', 'f')
      .replaceAll('q', 'k')
      .replaceAll('ō', 'o');
  return sounds.replaceAllMapped(RegExp('(ai|ei|oi|a|e|i|o|u)(h?)'), (match) {
    final before = sounds.substring(0, match.start);
    final open = match.end == sounds.length;
    final vowel = switch (match[1]!) {
      // Rhymes with "eye".
      'ai' => before.isEmpty ? 'eye' : 'ye',
      'ei' => 'ay',
      'oi' => 'oy',
      'a' => 'ah',
      'e' => match[2] == 'h' || open ? 'eh' : 'e',
      'i' => 'ee',
      'o' => match[2] == 'h' || open ? 'oh' : 'o',
      _ => 'oo',
    };
    // The silent h of the source is already in the vowel.
    final kept = match[2] == 'h' && !vowel.endsWith('h') ? 'h' : '';
    return '$vowel$kept';
  });
}
