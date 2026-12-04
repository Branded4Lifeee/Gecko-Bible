/// Hand-picked passages and study paths. Verse text always comes from the
/// database, never from this file.
class Feeling {
  const Feeling(this.name, this.words, this.references);

  final String name;

  /// Patterns for word beginnings that suggest this feeling in what the reader types.
  final List<String> words;
  final List<String> references;
}

const feelings = [
  Feeling(
    'Anxious',
    [
      'anxi',
      'worr',
      'stress',
      'nervous',
      'overwhelm',
      'panic',
      'restless',
      'on edge',
    ],
    [
      'Philippians 4:6',
      'Philippians 4:7',
      '1 Peter 5:7',
      'Matthew 6:34',
      'Psalm 94:19',
      'John 14:27',
    ],
  ),
  Feeling(
    'Afraid',
    ['afraid', 'fear', 'scared', 'terrif', 'frighten'],
    [
      'Psalm 56:3',
      'Isaiah 41:10',
      'Joshua 1:9',
      'Psalm 23:4',
      'Psalm 27:1',
      '2 Timothy 1:7',
    ],
  ),
  Feeling(
    'Sad',
    [
      r'sad(ness)?\b',
      'depress',
      'unhappy',
      'crying',
      'heartbr',
      'hurting',
      'miserable',
      'upset',
    ],
    ['Psalm 34:18', 'Psalm 42:11', 'Matthew 11:28', 'Psalm 30:5'],
  ),
  Feeling(
    'Grieving',
    [
      'griev',
      'grief',
      'mourn',
      'died',
      'death',
      'funeral',
      'passed away',
      'lost my (mom|mum|dad|mother|father|son|daughter|wife|husband|brother|sister|friend|baby|grand)',
    ],
    [
      'Matthew 5:4',
      'Psalm 147:3',
      '2 Corinthians 1:3',
      '2 Corinthians 1:4',
      'John 11:35',
      'Revelation 21:4',
    ],
  ),
  Feeling(
    'Lonely',
    ['lonely', 'alone', 'isolat', 'abandon', 'rejected'],
    [
      'Deuteronomy 31:8',
      'Hebrews 13:5',
      'Matthew 28:20',
      'Psalm 68:6',
      'Psalm 139:10',
    ],
  ),
  Feeling(
    'Angry',
    ['angry', 'anger', r'mad\b', 'furious', 'frustrat', 'resent'],
    [
      'James 1:19',
      'James 1:20',
      'Proverbs 15:1',
      'Ephesians 4:26',
      'Psalm 37:8',
    ],
  ),
  Feeling(
    'Guilty',
    ['guilt', 'asham', 'shame', 'regret', 'sorry', 'sinned'],
    ['1 John 1:9', 'Psalm 103:12', 'Romans 8:1', 'Psalm 51:10', 'Isaiah 1:18'],
  ),
  Feeling(
    'Tired',
    [
      'tired',
      'exhaust',
      'weary',
      r'burn(ed|t)? ?out',
      'drained',
      'worn out',
      'overwork',
    ],
    [
      'Matthew 11:28',
      'Isaiah 40:29',
      'Isaiah 40:31',
      'Exodus 33:14',
      'Galatians 6:9',
    ],
  ),
  Feeling(
    'Hopeless',
    ['hopeless', 'despair', 'give up', 'giving up', 'worthless', 'empty'],
    [
      'Psalm 34:18',
      'Lamentations 3:22',
      'Lamentations 3:23',
      'Psalm 40:1',
      'Romans 15:13',
      'Jeremiah 29:11',
    ],
  ),
  Feeling(
    'Doubting',
    ['doubt', 'confus', r'lost\b(?! my)', 'unsure'],
    ['Mark 9:24', 'James 1:5', 'Proverbs 3:5', 'John 20:27'],
  ),
  Feeling(
    'Thankful',
    ['thank', 'grateful', 'happy', 'joy', 'blessed'],
    ['Psalm 100:4', 'Psalm 107:1', '1 Thessalonians 5:18', 'James 1:17'],
  ),
];

/// The feelings suggested by what the reader typed, strongest first. A word
/// that is denied ("not anxious") does not count; "not happy" counts as sad.
List<Feeling> matchFeelings(String text) {
  final denial = RegExp(
    r"(\bnot|\bnever|\bno longer|n['’]t)\s+"
    r'((so|very|really|that|too|feeling|feel|been|being)\s+){0,2}$',
    caseSensitive: false,
  );
  final scores = <Feeling, int>{};
  void count(Feeling feeling) =>
      scores.update(feeling, (n) => n + 1, ifAbsent: () => 1);
  Feeling named(String name) => feelings.firstWhere((f) => f.name == name);
  for (final feeling in feelings) {
    for (final word in feeling.words) {
      for (final match in RegExp(
        '\\b$word',
        caseSensitive: false,
      ).allMatches(text)) {
        if (!denial.hasMatch(text.substring(0, match.start))) {
          count(feeling);
        } else if (feeling.name == 'Thankful') {
          count(named('Sad'));
        }
      }
    }
  }
  // Ties keep the order of the list above.
  return scores.keys.toList()..sort((a, b) {
    final difference = scores[b]! - scores[a]!;
    return difference != 0
        ? difference
        : feelings.indexOf(a) - feelings.indexOf(b);
  });
}

/// Whether the words suggest the reader may be in danger. It errs toward
/// showing help.
bool needsUrgentHelp(String text) => RegExp(
  r"suicid|kill(ing)? (my ?self|me)|end(ing)? (my life|it all)|"
  r"(want|wish|ready|going) (to )?(die|be dead)|better off (dead|without me)|"
  r"(hurt|harm|cut)(ting)? my ?self|self[- ]?harm|no reason to live|"
  r"(don['’]?t|do not) want to (live|be here|wake up)|can['’]?t go on",
  caseSensitive: false,
).hasMatch(text);

const urgentHelp =
    'If you might hurt yourself or you are in danger, please reach a person '
    'now. In the US, call or text 988 (Suicide & Crisis Lifeline). Anywhere '
    'else, call your local emergency number. Telling someone near you helps '
    'too.';

class Step {
  const Step(this.title, this.body, [this.references = const []]);

  final String title;
  final String body;
  final List<String> references;
}

class StudyPath {
  const StudyPath(this.question, this.opening, this.steps);

  final String question;
  final String opening;
  final List<Step> steps;
}

const studyPaths = [
  StudyPath(
    "Why isn't Enoch in most Bibles?",
    'No single recorded decision settles it. Follow the evidence.',
    [
      Step('It was read and quoted', 'Jude quotes words found in 1 Enoch.', [
        'Jude 1:14',
        '1 Enoch 1:9',
      ]),
      Step(
        'Christians disagreed',
        'Tertullian defended it (On the Apparel of Women 1.3). Augustine did '
            'not accept it as canonical (City of God 15.23).',
      ),
      Step(
        'The Jewish canon does not include it',
        'It is not part of the Hebrew Bible.',
      ),
      Step(
        'One tradition kept it',
        "The Ethiopian Orthodox canon includes it, and the complete text "
            "survives in Ge'ez.",
        ['1 Enoch 1:1'],
      ),
    ],
  ),
  StudyPath(
    'Why do some Bibles have more Old Testament books?',
    'The difference goes back to which Jewish writings Christians received.',
    [
      Step(
        'The Greek collection was wider',
        'Copies of the Greek Old Testament include books that are not in the '
            'Hebrew Bible, such as Tobit and Sirach.',
        ['Tobit 1:1', 'Sirach 1:1'],
      ),
      Step(
        'Jerome marked the difference',
        'Translating into Latin around AD 400, Jerome distinguished the books '
            'found in Hebrew from the others.',
      ),
      Step(
        'The Reformation set them apart',
        "Luther's 1534 Bible placed them in a separate section called "
            'Apocrypha. Many later Protestant Bibles leave them out.',
      ),
      Step(
        'Trent affirmed them',
        'In 1546 the Catholic Council of Trent listed them as Scripture. '
            'Orthodox churches also receive them, with some further books.',
        ['1 Maccabees 1:1'],
      ),
    ],
  ),
];
