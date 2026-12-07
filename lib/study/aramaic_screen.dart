import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/bible_repository.dart';
import 'peshitta_screen.dart';
import '../voice/original_speech.dart';
import 'word_speaker.dart';

/// An Aramaic word the Gospels, Acts or Paul keep in the language itself.
class AramaicWord {
  const AramaicWord({
    required this.aramaic,
    required this.gospel,
    required this.guide,
    required this.meaning,
    required this.reference,
    this.note,
  });

  /// The word in Aramaic letters, written as the Hebrew-style square script.
  final String aramaic;

  /// How the New Testament spells it in Greek.
  final String gospel;

  /// An English sound guide. It is an approximation.
  final String guide;
  final String meaning;
  final String reference;
  final String? note;
}

/// The Aramaic words kept in the New Testament, first those of Jesus himself.
const jesusWords = [
  AramaicWord(
    aramaic: 'טליתא קום',
    gospel: 'ταλιθα κουμ',
    guide: 'tah-lee-thah koom',
    meaning: 'Little girl, get up!',
    reference: 'Mark 5:41',
    note:
        'Said to the daughter of Jairus. Mark gives the Aramaic and then its '
        'meaning.',
  ),
  AramaicWord(
    aramaic: 'אתפתח',
    gospel: 'εφφαθα',
    guide: 'et-pat-takh',
    meaning: 'Be opened!',
    reference: 'Mark 7:34',
    note:
        'Said to a man who could not hear. Mark writes it "ephphatha", which '
        'is how it sounded to Greek ears; the "kh" is the throat sound of '
        '"Bach".',
  ),
  AramaicWord(
    aramaic: 'אלהי אלהי למה שבקתני',
    gospel: 'ελωι ελωι λεμα σαβαχθανι',
    guide: 'eh-loh-ee eh-loh-ee leh-mah sah-bakh-thah-nee',
    meaning: 'My God, my God, why have you forsaken me?',
    reference: 'Mark 15:34',
    note:
        'Jesus on the cross, in the words of Psalm 22:1. The guide follows '
        "Mark's Greek spelling. It has an o where the written Aramaic word "
        'has an a, which some scholars take as a sign of the Galilean way of '
        'speaking. Matthew has the first words as "Eli, Eli", which is '
        'Hebrew.',
  ),
  AramaicWord(
    aramaic: 'אבא',
    gospel: 'αββα',
    guide: 'ab-bah',
    meaning: 'Father',
    reference: 'Mark 14:36',
    note:
        'Jesus praying in Gethsemane. Paul keeps it in Greek letters in '
        'Romans 8:15 and Galatians 4:6.',
  ),
  AramaicWord(
    aramaic: 'רבוני',
    gospel: 'ραββουνι',
    guide: 'rab-boo-nee',
    meaning: 'My teacher',
    reference: 'John 20:16',
    note:
        'What Mary Magdalene said when she knew him. Blind Bartimaeus also '
        'says it in Mark 10:51.',
  ),
  AramaicWord(
    aramaic: 'כיפא',
    gospel: 'Κηφᾶς',
    guide: 'kay-fah',
    meaning: 'Rock',
    reference: 'John 1:42',
    note: 'The name Jesus gave Simon. Peter is its Greek form.',
  ),
  AramaicWord(
    aramaic: 'ריקא',
    gospel: 'ῥακά',
    guide: 'ray-kah',
    meaning: 'Empty-headed, a fool',
    reference: 'Matthew 5:22',
    note: 'A word of contempt, which Jesus warns against.',
  ),
  AramaicWord(
    aramaic: 'ממונא',
    gospel: 'μαμωνᾷ',
    guide: 'mah-moh-nah',
    meaning: 'Wealth, money',
    reference: 'Matthew 6:24',
    note: '"You cannot serve God and mammon."',
  ),
  AramaicWord(
    aramaic: 'גולגלתא',
    gospel: 'Γολγοθᾶ',
    guide: 'gool-gol-tah',
    meaning: 'Skull',
    reference: 'Matthew 27:33',
    note: 'The place of the Skull, where he was crucified.',
  ),
  AramaicWord(
    aramaic: 'חקל דמא',
    gospel: 'Ἁκελδαμάχ',
    guide: 'khah-kal dah-mah',
    meaning: 'Field of blood',
    reference: 'Acts 1:19',
    note: 'The name of the field bought with the money paid to Judas.',
  ),
  AramaicWord(
    aramaic: 'מרנא תא',
    gospel: 'μαράνα θά',
    guide: 'mah-rah-nah tah',
    meaning: 'Our Lord, come!',
    reference: '1 Corinthians 16:22',
    note:
        'A prayer of the first Aramaic-speaking Christians, which Paul kept. '
        'It can also be read "Our Lord has come".',
  ),
];

/// A passage of the Old Testament written in Aramaic.
class AramaicPassage {
  const AramaicPassage(this.title, this.reference, this.about);

  final String title;
  final String reference;
  final String about;
}

const aramaicPassages = [
  AramaicPassage(
    'Daniel',
    'Daniel 2:4',
    'From the middle of 2:4 to the end of chapter 7 the book is written in '
        'Aramaic. It is the longest stretch of Aramaic in the Bible.',
  ),
  AramaicPassage(
    'Ezra',
    'Ezra 4:8',
    'Letters to and from the king of Persia, and the story around them, from '
        "4:8 to 6:18, and the king's decree in 7:12 to 26.",
  ),
  AramaicPassage(
    'Jeremiah',
    'Jeremiah 10:11',
    'One verse, the only one of the book in Aramaic: what the exiles were '
        'to say about the gods of the nations.',
  ),
  AramaicPassage(
    'Genesis',
    'Genesis 31:47',
    'Two names for one heap of stones. Laban said it in Aramaic and Jacob in '
        'Hebrew.',
  ),
];

/// A place to read or hear more.
class _Link {
  const _Link(this.title, this.about, this.url);

  final String title;
  final String about;
  final String url;
}

const _links = [
  _Link(
    '"Our Father" from Maaloula',
    'The Lord\'s Prayer spoken in Western Neo-Aramaic, in the Syrian village '
        'where it is still a living language. Pro Terra Sancta.',
    'https://www.proterrasancta.org/en/?p=114320',
  ),
  _Link(
    'The Maaloula Aramaic Speech Corpus',
    'Recordings of Maaloula speakers from the 1980s, with the words written '
        'out. Free for research, from Heinrich Heine University.',
    'https://zenodo.org/record/6496714',
  ),
  _Link(
    'Assyrian Neo-Aramaic Bible',
    'The New Testament and Psalms in a living Eastern Aramaic language, on '
        'eBible.org.',
    'https://ebible.org/details.php?id=aii',
  ),
  _Link(
    'Aramaic recordings',
    'Bible stories and teaching in Aramaic, from Global Recordings Network.',
    'https://www.globalrecordings.net/en/language/aii',
  ),
  _Link(
    'What Jesus\'s last words probably sounded like',
    'An interview with Holger Gzella, who studies Aramaic, from the '
        'University of Munich.',
    'https://lmu.de/en/newsroom/news-overview/news/the-first-universal-language.html',
  ),
];

/// What can be known of the language Jesus spoke, with his words to hear.
class AramaicScreen extends StatelessWidget {
  const AramaicScreen({super.key, required this.repository});

  final BibleRepository repository;

  void _read(BuildContext context, String reference) {
    final passage = repository.reference(reference);
    if (passage != null) Navigator.of(context).pop(passage);
  }

  Future<void> _open(String url) =>
      launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 8),
      child: Text(text, style: theme.textTheme.titleLarge),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Aramaic')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          20,
          8,
          20,
          MediaQuery.paddingOf(context).bottom + 24,
        ),
        children: [
          Text(
            'Jesus most likely spoke Aramaic, in the Galilean way of speaking. '
            'He knew Hebrew from the Scriptures, and some Greek. Nothing was '
            'recorded of his voice, so no one can say exactly how he sounded. '
            'What is left is the handful of Aramaic words the New Testament '
            'keeps, the Aramaic parts of the Old Testament, and a relative of '
            'his language that is still spoken in a few villages of Syria.',
            style: theme.textTheme.bodyLarge?.copyWith(height: 1.5),
          ),
          heading('His words'),
          Text(
            'The Gospels wrote these in Greek letters, which is the nearest '
            'thing we have to hearing them. The sound guides are '
            "approximate. The speaker says each in your phone's Hebrew voice, "
            'which is close for many of them but not exact, and the other '
            'button says the sound guide in English.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 8),
          for (final word in jesusWords) _wordCard(context, word),
          heading('Aramaic in the Old Testament'),
          for (final each in aramaicPassages)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(each.reference),
              subtitle: Text(each.about),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _read(context, each.reference),
            ),
          Text(
            'In the player, "Read the Hebrew and Greek" reads these in your '
            "phone's Hebrew voice, which says Aramaic as it would Hebrew.",
            style: theme.textTheme.bodySmall,
          ),
          heading('The Syriac New Testament'),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Read the Peshitta'),
            subtitle: const Text(
              'The New Testament in the Aramaic of Syria, with James '
              "Murdock's English beside it",
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () async {
              final passage = await Navigator.of(context).push<Passage>(
                MaterialPageRoute(
                  builder: (_) => PeshittaScreen(repository: repository),
                ),
              );
              if (passage != null && context.mounted) {
                Navigator.of(context).pop(passage);
              }
            },
          ),
          heading('Hear and read more'),
          for (final link in _links)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(link.title),
              subtitle: Text(link.about),
              trailing: const Icon(Icons.open_in_new, size: 18),
              onTap: () => _open(link.url),
            ),
          const SizedBox(height: 16),
          Text(
            'Western Neo-Aramaic, spoken in Maaloula, is thought to be the '
            'closest living language to his, because it comes from the same '
            'western branch. The Aramaic of the early church in Syria, '
            'called Syriac, is of the eastern branch and sounded different. '
            'Scholars read the few words the Gospels keep as showing that '
            'Galilean speech rounded some vowels and softened some throat '
            'sounds.',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  Widget _wordCard(BuildContext context, AramaicWord word) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(top: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    word.aramaic,
                    textDirection: TextDirection.rtl,
                    style: const TextStyle(
                      fontFamily: 'NotoSerifHebrew',
                      fontSize: 26,
                      height: 1.5,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Hear the sound guide',
                  icon: const Icon(Icons.record_voice_over_outlined),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => wordVoice.sayGuide(word.guide),
                ),
                WordSpeaker(
                  text: word.aramaic,
                  language: OriginalLanguage.hebrew,
                  guide: word.guide,
                  tooltip: "Hear it in your phone's Hebrew voice",
                ),
              ],
            ),
            Text(word.guide, style: theme.textTheme.titleMedium),
            Text(word.meaning, style: theme.textTheme.bodyLarge),
            const SizedBox(height: 4),
            Text('In Greek: ${word.gospel}', style: theme.textTheme.bodySmall),
            if (word.note != null) ...[
              const SizedBox(height: 4),
              Text(word.note!, style: theme.textTheme.bodySmall),
            ],
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => _read(context, word.reference),
                child: Text('Read ${word.reference}'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
