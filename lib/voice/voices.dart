/// Who can read to you.
enum VoiceKind {
  /// The phone's own speech, which works for everything without a download.
  phone,

  /// A person's recording.
  person,

  /// Made ahead of time by a speech engine and downloaded.
  computer,
}

class Voice {
  const Voice(this.id, this.name, this.kind, this.about);

  /// Also names the files and the release they come from.
  final String id;
  final String name;
  final VoiceKind kind;
  final String about;

  static const phone = Voice(
    'phone',
    'Phone voice',
    VoiceKind.phone,
    'Your phone reads every book, with nothing to download.',
  );
  static const barry = Voice(
    'hays',
    'Barry Hays',
    VoiceKind.person,
    "A person's recording of the 66 books.",
  );
  static const bob = Voice(
    'souer',
    'Bob Souer',
    VoiceKind.person,
    "A person's recording of the 66 books.",
  );
  static const jordan = Voice(
    'gilbert',
    'Jordan Gilbert',
    VoiceKind.person,
    "A person's recording of the 66 books.",
  );
  static const hannah = Voice(
    'af_heart',
    'Hannah',
    VoiceKind.computer,
    'A computer voice, American. Reads every book.',
  );
  static const bella = Voice(
    'af_bella',
    'Bella',
    VoiceKind.computer,
    'A computer voice, American. Reads every book.',
  );
  static const emma = Voice(
    'bf_emma',
    'Emma',
    VoiceKind.computer,
    'A computer voice, British. Reads every book.',
  );

  /// Stands in for the men where there is no recording of them.
  static const michael = Voice(
    'am_michael',
    'Michael',
    VoiceKind.computer,
    'A computer voice, American.',
  );

  /// The voices to choose from.
  static const choices = [phone, barry, bob, jordan, hannah, bella, emma];

  static Voice byId(String? id) =>
      choices.firstWhere((voice) => voice.id == id, orElse: () => phone);

  /// Who actually reads the book with [code] when this voice is chosen.
  Voice forBook(String code) =>
      kind == VoiceKind.person && !recordedBooks.containsKey(code)
      ? michael
      : this;
}

/// The books people have recorded, in their order, with the short names the
/// recordings use for them.
const recordedBooks = {
  'GEN': 'Gen', 'EXO': 'Exo', 'LEV': 'Lev', 'NUM': 'Num', 'DEU': 'Deu', //
  'JOS': 'Jos', 'JDG': 'Jdg', 'RUT': 'Rut', '1SA': '1Sa', '2SA': '2Sa',
  '1KI': '1Ki', '2KI': '2Ki', '1CH': '1Ch', '2CH': '2Ch', 'EZR': 'Ezr',
  'NEH': 'Neh', 'EST': 'Est', 'JOB': 'Job', 'PSA': 'Psa', 'PRO': 'Pro',
  'ECC': 'Ecc', 'SNG': 'Sng', 'ISA': 'Isa', 'JER': 'Jer', 'LAM': 'Lam',
  'EZK': 'Ezk', 'DAN': 'Dan', 'HOS': 'Hos', 'JOL': 'Jol', 'AMO': 'Amo',
  'OBA': 'Oba', 'JON': 'Jon', 'MIC': 'Mic', 'NAM': 'Nam', 'HAB': 'Hab',
  'ZEP': 'Zep', 'HAG': 'Hag', 'ZEC': 'Zec', 'MAL': 'Mal', 'MAT': 'Mat',
  'MRK': 'Mrk', 'LUK': 'Luk', 'JHN': 'Jhn', 'ACT': 'Act', 'ROM': 'Rom',
  '1CO': '1Co', '2CO': '2Co', 'GAL': 'Gal', 'EPH': 'Eph', 'PHP': 'Php',
  'COL': 'Col', '1TH': '1Th', '2TH': '2Th', '1TI': '1Ti', '2TI': '2Ti',
  'TIT': 'Tts', 'PHM': 'Phm', 'HEB': 'Heb', 'JAS': 'Jas', '1PE': '1Pe',
  '2PE': '2Pe', '1JN': '1Jn', '2JN': '2Jn', '3JN': '3Jn', 'JUD': 'Jud',
  'REV': 'Rev',
};

/// Where a person's recording of a chapter is kept. The recordings are in the
/// public domain.
Uri recordingAddress(Voice voice, String code, int chapter) {
  final number = recordedBooks.keys.toList().indexOf(code) + 1;
  final end = switch (voice.id) {
    'hays' => '_H',
    'gilbert' => '_G',
    _ => '',
  };
  String pad(int value, int width) => '$value'.padLeft(width, '0');
  return Uri.parse(
    'https://openbible.com/audio/${voice.id}/BSB_${pad(number, 2)}_'
    '${recordedBooks[code]}_${pad(chapter, 3)}$end.mp3',
  );
}
