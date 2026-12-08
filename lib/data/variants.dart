/// Places where the old copies of the New Testament differ by a whole verse
/// or more. The main text follows the oldest Greek manuscripts; each entry
/// says what the early copies show, what later copies add, and what this
/// app does. test/variants_test.dart checks every place against the text.
library;

class Variant {
  const Variant({
    required this.title,
    required this.code,
    required this.chapter,
    required this.verse,
    required this.show,
    required this.early,
    required this.later,
    required this.inApp,
    this.note = '',
  });

  final String title;

  /// Book code, with the chapter and verse where the passage starts.
  final String code;
  final int chapter;
  final int verse;

  /// The stretch as written, such as "Mark 16:9–20".
  final String show;

  /// What the oldest copies have.
  final String early;

  /// What later copies have, and where it spread.
  final String later;

  /// What the main text here does with it.
  final String inApp;

  /// A last remark, if there is one.
  final String note;
}

const variantsIntro =
    'Until printing, every copy of the New Testament was written out by '
    'hand, and the copies do not match word for word. Most differences are '
    'spelling or word order and change nothing. A few are a whole verse or '
    'more, and those are listed here, with what the early copies show and '
    'what came later. The main text of this app follows the oldest Greek '
    'manuscripts.';

const variants = <Variant>[
  Variant(
    title: 'The ending of Mark',
    code: 'MRK',
    chapter: 16,
    verse: 9,
    show: 'Mark 16:9–20',
    early:
        'Two of the oldest Greek copies, Sinaiticus and Vaticanus, both from '
        'the fourth century, end the Gospel at verse 8, with the women '
        'afraid and saying nothing to anyone.',
    later:
        'Many later copies, and the Syriac Peshitta, add verses 9–20. A few '
        'have a shorter ending of two sentences instead, and some have both.',
    inApp: 'The main text includes verses 9–20.',
    note: 'Most modern translations set these verses apart with a note.',
  ),
  Variant(
    title: 'The woman caught in adultery',
    code: 'JHN',
    chapter: 7,
    verse: 53,
    show: 'John 7:53–8:11',
    early:
        'The oldest copies leave it out, including the papyri P66 and P75 '
        'and the fourth-century Sinaiticus and Vaticanus.',
    later:
        'Codex Bezae, from the fifth century, and most later copies have '
        'it, but not always in the same place. A few set it after John 7:36 '
        'or at the end of John, and one family of copies puts it after Luke '
        '21:38.',
    inApp: 'The main text includes the story where most Bibles put it.',
    note:
        'Translators and teachers differ on whether it was in John when he '
        'first wrote.',
  ),
  Variant(
    title: 'The three that testify',
    code: '1JN',
    chapter: 5,
    verse: 7,
    show: '1 John 5:7–8',
    early:
        'No early Greek copy has the longer form. They read, “there are '
        'three that testify: the Spirit, the water, and the blood.”',
    later:
        'The King James Bible has a longer form that adds the Father, the '
        'Word and the Holy Spirit “in heaven.” It is found in the Latin '
        'tradition and in a few very late Greek copies, and it reached the '
        'King James Bible through the printed Greek text of the sixteenth '
        'century.',
    inApp: 'The main text has the shorter form.',
  ),
  Variant(
    title: 'The angel and the sweat like blood',
    code: 'LUK',
    chapter: 22,
    verse: 43,
    show: 'Luke 22:43–44',
    early:
        'Some very old copies leave the two verses out, among them the '
        'papyrus P75 and Codex Vaticanus.',
    later:
        'Other copies have them. Justin Martyr, writing in the second '
        'century, refers to the sweat like drops of blood.',
    inApp: 'The main text includes both verses.',
  ),
  Variant(
    title: '“Father, forgive them”',
    code: 'LUK',
    chapter: 23,
    verse: 34,
    show: 'Luke 23:34',
    early:
        'The papyrus P75 and Codex Vaticanus do not have the first sentence '
        'of this verse, where Jesus prays for those who crucified him.',
    later: 'Many other copies have it, including Codex Bezae.',
    inApp: 'The main text includes it.',
  ),
  Variant(
    title: 'The end of the Lord’s Prayer',
    code: 'MAT',
    chapter: 6,
    verse: 13,
    show: 'Matthew 6:13',
    early:
        'The oldest Greek copies, such as Sinaiticus and Vaticanus, stop at '
        '“deliver us from the evil one.”',
    later:
        'Many later copies add, “For Yours is the kingdom and the power and '
        'the glory forever.” A similar line ends the prayer in the Didache, '
        'a very early handbook of the church.',
    inApp: 'The main text stops at “the evil one.”',
    note: 'The longer ending is the one many churches still say.',
  ),
];

/// Why the main text skips a verse number, shown above the list of them.
const skippedIntro =
    'The King James Bible has sixteen verses that the oldest Greek '
    'manuscripts do not. The main text here skips their numbers, and the '
    'reader marks each place. Tap one to open it and read the verse as an '
    'older text gives it.';
