/// The study paths: readings in order, each with a short note, a question and
/// things to look into. Notes keep to what the text and the sources say, and
/// don't take one church's side against another.
library;

import '../data/bible_repository.dart';

/// Something to look into beside a step.
sealed class Look {
  const Look();
}

/// A word in its first language, by its number in the lexicon.
class WordLook extends Look {
  const WordLook(this.label, this.strong);

  final String label;
  final String strong;
}

/// A place on the map.
class PlaceLook extends Look {
  const PlaceLook(this.name);

  final String name;
}

/// Two passages side by side.
class CompareLook extends Look {
  const CompareLook(this.label, this.first, this.second);

  final String label;
  final String first;
  final String second;
}

/// A related verse, opened in the reader.
class VerseLook extends Look {
  const VerseLook(this.reference);

  final String reference;
}

class PathStep {
  const PathStep(
    this.title, {
    this.read = const [],
    this.note = '',
    this.question = '',
    this.looks = const [],
  });

  final String title;

  /// Passages such as "John 1:1-18" or "Psalms 23".
  final List<String> read;
  final String note;
  final String question;
  final List<Look> looks;
}

class StudyPath {
  const StudyPath(this.id, this.group, this.title, this.opening, this.steps);

  /// Never changed once released: progress and answers are saved under it.
  final String id;
  final String group;
  final String title;
  final String opening;
  final List<PathStep> steps;
}

/// "John 1:1-18", "John 3:16" or "Psalms 23", taken apart. The book's name is
/// given in full.
({Passage passage, int from, int to})? readingRange(
  BibleRepository repository,
  String reading,
) {
  final match = RegExp(
    r'^(.+?) (\d+)(?::(\d+)(?:-(\d+))?)?$',
  ).firstMatch(reading);
  if (match == null) return null;
  final book = repository.books
      .where((book) => book.name == match[1])
      .firstOrNull;
  final chapter = int.parse(match[2]!);
  if (book == null || chapter < 1 || chapter > book.chapters) return null;
  final from = int.tryParse(match[3] ?? '');
  final to = int.tryParse(match[4] ?? '') ?? from;
  return (
    passage: Passage(book.id, chapter, from),
    from: from ?? 0,
    to: to ?? 1000,
  );
}

/// The verses of one reading; empty if there is no such passage. A reading
/// from the first verse takes a psalm's heading with it.
List<Verse> readingVerses(BibleRepository repository, String reading) {
  final range = readingRange(repository, reading);
  if (range == null) return const [];
  final from = range.from <= 1 ? 0 : range.from;
  return [
    for (final verse in repository.chapter(range.passage))
      if (verse.number >= from && verse.number <= range.to) verse,
  ];
}

const _bookPath = 'book.';

/// A path through one book, a chapter at a time.
StudyPath bookPath(Book book) => StudyPath(
  '$_bookPath${book.id}',
  'A book',
  '${book.name}, chapter by chapter',
  book.intro,
  [
    for (var chapter = 1; chapter <= book.chapters; chapter++)
      PathStep(
        book.chapters == 1 ? book.name : 'Chapter $chapter',
        read: ['${book.name} $chapter'],
        question: 'What stands out to you? Is there anything to look into?',
      ),
  ],
);

/// The path saved under [id], or null if there is none.
StudyPath? findPath(BibleRepository repository, String? id) {
  if (id == null) return null;
  if (id.startsWith(_bookPath)) {
    final number = int.tryParse(id.substring(_bookPath.length));
    final book = repository.books
        .where((book) => book.id == number)
        .firstOrNull;
    return book == null ? null : bookPath(book);
  }
  return studyPaths.where((path) => path.id == id).firstOrNull;
}

const studyPaths = [
  StudyPath(
    'new',
    'Start here',
    'New to the Bible',
    'Seven short readings that show what is in it. No background needed.',
    [
      PathStep(
        'Who the story is about',
        read: ['John 1:1-18'],
        note:
            'John begins his account of Jesus before the world was made. He '
            'calls him the Word, who became flesh and lived among people.',
        question: 'What words does John use for him? Which catches your eye?',
        looks: [VerseLook('Genesis 1:1')],
      ),
      PathStep(
        'In the beginning',
        read: ['Genesis 1:1-5', 'Genesis 1:26-31'],
        note:
            'The first page: God makes the world, and makes people in his own '
            'image.',
        question: 'What does God call good? What are people given to do?',
      ),
      PathStep(
        'A song of trust',
        read: ['Psalms 23'],
        note:
            'The Psalms are songs and prayers. This one pictures God as a '
            'shepherd.',
        question: 'Which line would you most like to be true for you today?',
      ),
      PathStep(
        'What Jesus taught',
        read: ['Matthew 5:1-16'],
        note: 'The opening of what is known as the Sermon on the Mount.',
        question: 'Who does Jesus call blessed? Does any of it surprise you?',
      ),
      PathStep(
        'A story Jesus told',
        read: ['Luke 15:11-32'],
        note:
            'Jesus told this when he was criticized for eating with people '
            'others avoided (Luke 15:1-2).',
        question: 'Which of the two sons do you understand better, and why?',
        looks: [VerseLook('Luke 15:1-2')],
      ),
      PathStep(
        'The cross and the empty tomb',
        read: ['Luke 23:32-47', 'Luke 24:1-12'],
        note:
            'All four Gospels tell of the death of Jesus and report that he '
            'was raised. This is how Luke tells it.',
        question: 'How do the different people respond?',
      ),
      PathStep(
        'What love looks like',
        read: ['1 Corinthians 13'],
        note:
            'From a letter Paul wrote to a church that was quarreling. The '
            'Greek word for love here is agapē.',
        question: 'Pick one line. What would doing it look like this week?',
        looks: [WordLook('The word agapē', 'G0026')],
      ),
    ],
  ),
  StudyPath(
    'left-out',
    'Start here',
    'The books left out',
    'Writings that many Bibles do not include. Some churches read some of them '
        'as Scripture; others stand outside the main church canons. Read them '
        'and weigh them for yourself.',
    [
      PathStep(
        'Enoch, quoted in the New Testament',
        read: ['Jude 1:14-15', '1 Enoch 1:9'],
        note:
            'Jude quotes a prophecy of Enoch in words close to 1 Enoch 1:9. '
            'The Ethiopian church counts 1 Enoch as Scripture; most churches '
            'do not.',
        question: 'What is the same in the two, and what differs?',
        looks: [
          CompareLook('Compare them side by side', 'Jude 1:14', '1 Enoch 1:9'),
        ],
      ),
      PathStep(
        'Creation told again',
        read: ['Jubilees 2:1-3'],
        note:
            'Jubilees retells Genesis and Exodus as told to Moses by an angel, '
            'counting time in periods of 49 years. Pieces of it in Hebrew were '
            'found among the Dead Sea Scrolls.',
        question: 'What does it say here that Genesis does not?',
        looks: [
          CompareLook('Compare with Genesis', 'Genesis 2:1', 'Jubilees 2:1'),
        ],
      ),
      PathStep(
        'Advice from a father',
        read: ['Tobit 4:7-11', 'Tobit 4:14-15'],
        note:
            'Tobit is a family story set among Israelites in exile. Here a '
            'father tells his son how to live. Catholic and Orthodox Bibles '
            'include it.',
        question: 'How is verse 15 like Matthew 7:12, and how is it unlike it?',
        looks: [VerseLook('Matthew 7:12')],
      ),
      PathStep(
        'Wisdom about friends',
        read: ['Sirach 6:5-17'],
        note:
            'Sirach, also called Ecclesiasticus, collects the teaching of a '
            'man named Ben Sira.',
        question: 'How does he say you can tell a true friend?',
      ),
      PathStep(
        'The Feast of Dedication',
        read: ['1 Maccabees 4:52-59', 'John 10:22-23'],
        note:
            '1 Maccabees tells how the temple was cleansed and a yearly '
            'eight-day feast set up, known as Hanukkah. John has Jesus in the '
            'temple at the Feast of Dedication.',
        question: 'Why would a people want to remember this every year?',
      ),
      PathStep(
        'An early handbook',
        read: ['Didache 1:1-5'],
        note:
            'The Didache, or Teaching of the Twelve Apostles, is a short guide '
            'to living and worship, often dated to the late first century. A '
            'full copy was first published in 1883.',
        question: 'Which sayings here are also in the Sermon on the Mount?',
        looks: [VerseLook('Matthew 5:39')],
      ),
      PathStep(
        'A letter from Rome',
        read: ['1 Clement 49:1-6'],
        note:
            'A letter from the church in Rome to the church in Corinth, '
            'usually dated about AD 96. Some early churches read it aloud in '
            'worship.',
        question: 'Compare this with 1 Corinthians 13. What does each stress?',
        looks: [VerseLook('1 Corinthians 13:4')],
      ),
      PathStep(
        'A collection of sayings',
        read: ['Gospel of Thomas 1:1-5'],
        note:
            'A collection of sayings given as the words of Jesus, preserved '
            'complete in Coptic and found at Nag Hammadi in Egypt in 1945. It '
            'is in no church canon, and its date is strongly debated.',
        question: 'Which sound like sayings in the New Testament? Which not?',
      ),
    ],
  ),
  StudyPath(
    'enoch',
    'Questions',
    "Why isn't Enoch in most Bibles?",
    'No single recorded decision settles it. Follow the evidence.',
    [
      PathStep(
        'It was read and quoted',
        read: ['Jude 1:14', '1 Enoch 1:9'],
        note: 'Jude quotes words found in 1 Enoch.',
        looks: [
          CompareLook('Compare Jude and 1 Enoch', 'Jude 1:14', '1 Enoch 1:9'),
        ],
      ),
      PathStep(
        'Christians disagreed',
        note:
            'Tertullian defended it (On the Apparel of Women 1.3). Augustine '
            'did not accept it as canonical (City of God 15.23).',
        question: 'What reasons would each side have had?',
      ),
      PathStep(
        'The Jewish canon does not include it',
        note: 'It is not part of the Hebrew Bible.',
      ),
      PathStep(
        'One tradition kept it',
        read: ['1 Enoch 1:1'],
        note:
            'The Ethiopian Orthodox canon includes it, and the complete text '
            "survives in Ge'ez.",
        question: 'Having read the evidence, how would you answer?',
      ),
    ],
  ),
  StudyPath(
    'more-books',
    'Questions',
    'Why do some Bibles have more Old Testament books?',
    'The difference goes back to which Jewish writings Christians received.',
    [
      PathStep(
        'The Greek collection was wider',
        read: ['Tobit 1:1', 'Sirach 1:1'],
        note:
            'Copies of the Greek Old Testament include books that are not in '
            'the Hebrew Bible, such as Tobit and Sirach.',
      ),
      PathStep(
        'Jerome marked the difference',
        note:
            'Translating into Latin around AD 400, Jerome distinguished the '
            'books found in Hebrew from the others.',
      ),
      PathStep(
        'The Reformation set them apart',
        note:
            "Luther's 1534 Bible placed them in a separate section called "
            'Apocrypha. Many later Protestant Bibles leave them out.',
      ),
      PathStep(
        'Trent affirmed them',
        read: ['1 Maccabees 1:1'],
        note:
            'In 1546 the Catholic Council of Trent listed them as Scripture. '
            'Orthodox churches also receive them, with some further books.',
        question: 'What difference does it make to you which are included?',
      ),
    ],
  ),
  StudyPath(
    'abraham',
    'People',
    'Abraham',
    'The man Genesis calls the father of many nations.',
    [
      PathStep(
        'The call',
        read: ['Genesis 12:1-9'],
        note:
            'God tells Abram to leave his country, and makes promises of land, '
            'family and blessing.',
        question: 'What is he asked to leave, and what is he promised?',
        looks: [PlaceLook('Haran'), PlaceLook('Shechem')],
      ),
      PathStep(
        'Counting stars',
        read: ['Genesis 15:1-6'],
        note:
            'Abram has no child. Verse 6 is quoted several times in the New '
            'Testament.',
        question: 'What is Abram worried about, and what changes?',
        looks: [VerseLook('Romans 4:3'), VerseLook('James 2:23')],
      ),
      PathStep(
        'A new name',
        read: ['Genesis 17:1-8'],
        note: 'Abram becomes Abraham, and the name is explained in verse 5.',
        question: 'Why might a new name matter?',
      ),
      PathStep(
        'Three visitors',
        read: ['Genesis 18:1-15'],
        note: 'Sarah is told that she will have a son in her old age.',
        question: 'Why does Sarah laugh? What is the answer to her laughing?',
      ),
      PathStep(
        'The hardest test',
        read: ['Genesis 22:1-18'],
        note:
            'God asks for Isaac, then stops Abraham and provides a ram. '
            'Readers have wrestled with this chapter for centuries.',
        question: 'What troubles you here, and what do you notice?',
      ),
      PathStep(
        'Looking back',
        read: ['Hebrews 11:8-12', 'Hebrews 11:17-19'],
        note: 'A New Testament writer reads the life of Abraham as faith.',
        question: 'Which moments does the writer choose?',
      ),
    ],
  ),
  StudyPath(
    'david',
    'People',
    'David',
    'Shepherd, king and poet, with a life told honestly.',
    [
      PathStep(
        'Chosen from the sheep',
        read: ['1 Samuel 16:1-13'],
        note: 'Samuel goes looking for a king among the sons of Jesse.',
        question: 'What does verse 7 say about how people are judged?',
        looks: [PlaceLook('Bethlehem')],
      ),
      PathStep(
        'Facing Goliath',
        read: ['1 Samuel 17:32-50'],
        note: 'David goes out without armor to meet a champion in it.',
        question: 'What does David say he is relying on?',
      ),
      PathStep(
        'A promise',
        read: ['2 Samuel 7:8-16'],
        note: 'God promises David a house: a line of kings after him.',
        question: 'What is promised, and for how long?',
      ),
      PathStep(
        'A great wrong',
        read: ['2 Samuel 11:1-5', '2 Samuel 11:14-17'],
        note:
            "David takes another man's wife and then arranges the man's death. "
            'The account does not hide it.',
        question: 'Where could David have stopped?',
      ),
      PathStep(
        'Confronted',
        read: ['2 Samuel 12:1-13'],
        note: 'The prophet Nathan tells the king a story.',
        question: 'Why does a story work where an accusation might not?',
      ),
      PathStep(
        'A prayer for a clean heart',
        read: ['Psalms 51:1-12'],
        note: 'The heading of this psalm connects it with Nathan’s visit.',
        question: 'What does the writer ask for?',
        looks: [PlaceLook('Jerusalem')],
      ),
    ],
  ),
  StudyPath(
    'paul',
    'People',
    'Paul',
    'From hunting the followers of Jesus to spreading their message.',
    [
      PathStep(
        'The persecutor',
        read: ['Acts 7:57-60', 'Acts 8:1-3'],
        note:
            'Paul first appears under the name Saul, while Stephen is being '
            'stoned.',
        question: 'What is Saul doing in these verses?',
      ),
      PathStep(
        'The road to Damascus',
        read: ['Acts 9:1-19'],
        note: 'The turning point of his life, told three times in Acts.',
        question: 'What part does Ananias play?',
        looks: [PlaceLook('Damascus'), PlaceLook('Tarsus')],
      ),
      PathStep(
        'Speaking in Athens',
        read: ['Acts 17:22-34'],
        note: 'Paul begins with an altar he saw and with poets they knew.',
        question: 'How does he meet his listeners where they are?',
        looks: [PlaceLook('Athens')],
      ),
      PathStep(
        'Joy from prison',
        read: ['Philippians 1:12-14', 'Philippians 4:4-13'],
        note: 'He writes to friends in Philippi while in chains.',
        question: 'What has he learned, according to verses 11 to 13?',
        looks: [PlaceLook('Philippi')],
      ),
      PathStep(
        'A thorn that stayed',
        read: ['2 Corinthians 12:7-10'],
        note: 'Paul asks for something to be taken away, and it is not.',
        question: 'What answer does he receive?',
      ),
      PathStep(
        'Near the end',
        read: ['2 Timothy 4:6-8', '2 Timothy 4:16-18'],
        note: 'The letter looks back on a life that is nearly over.',
        question: 'What does the writer say he has done?',
      ),
    ],
  ),
  StudyPath(
    'prayer',
    'Themes',
    'Prayer',
    'How people in the Bible prayed, and what they were told about it.',
    [
      PathStep(
        'How Jesus taught it',
        read: ['Matthew 6:5-15'],
        note: 'The prayer often called the Lord’s Prayer is in verses 9 to 13.',
        question: 'Which request in it do you most often leave out?',
      ),
      PathStep(
        'Keep asking',
        read: ['Luke 11:5-13'],
        note: 'A friend at midnight, then fathers and children.',
        question: 'What picture of God do these give?',
      ),
      PathStep(
        'A daily habit',
        read: ['Daniel 6:6-10'],
        note: 'Daniel prays as before, after prayer has been forbidden.',
        question: 'What does he keep doing, and how often?',
      ),
      PathStep(
        'Pouring out your heart',
        read: ['Psalms 62:5-8'],
        note: 'The psalms speak to God about fear and anger as well as thanks.',
        question: 'What would you pour out?',
      ),
      PathStep(
        'Instead of worry',
        read: ['Philippians 4:6-7'],
        question: 'What is promised here, and what is not?',
      ),
      PathStep(
        'On every kind of day',
        read: ['James 5:13-16'],
        question: 'Which of these days is yours?',
      ),
    ],
  ),
  StudyPath(
    'forgiveness',
    'Themes',
    'Forgiveness',
    'Being forgiven and forgiving. If someone is hurting you, getting safe '
        'comes first.',
    [
      PathStep(
        'Joseph and his brothers',
        read: ['Genesis 50:15-21'],
        note: 'Years after they sold him, the brothers are still afraid.',
        question: 'What does Joseph say, and what does he leave to God?',
      ),
      PathStep(
        'As far as east from west',
        read: ['Psalms 103:8-14'],
        question: 'Which comparison stays with you?',
      ),
      PathStep(
        'How many times?',
        read: ['Matthew 18:21-35'],
        note: 'Peter asks for a number. Jesus answers with a story.',
        question: 'What is the point of the size of the two debts?',
      ),
      PathStep(
        'From the cross',
        read: ['Luke 23:32-34'],
        note:
            'Some early manuscripts do not have the first sentence of verse '
            '34.',
        question: 'Who might these words take in?',
      ),
      PathStep(
        'Kind to one another',
        read: ['Ephesians 4:31-32'],
        question: 'What is to be put away, and what put in its place?',
      ),
      PathStep(
        'If we confess',
        read: ['1 John 1:8-9'],
        question: 'What two mistakes can a person make about their own faults?',
      ),
    ],
  ),
  StudyPath(
    'worry',
    'Themes',
    'Worry',
    'Readings for an anxious mind. If worry is making daily life hard, talk to '
        'someone you trust or a doctor too.',
    [
      PathStep(
        'Birds and flowers',
        read: ['Matthew 6:25-34'],
        question: 'What does Jesus ask his listeners to look at?',
      ),
      PathStep(
        'A refuge',
        read: ['Psalms 46'],
        question: 'What is shaking in this psalm, and what holds?',
      ),
      PathStep(
        'Do not fear',
        read: ['Isaiah 41:8-10'],
        note: 'Spoken first to Israel.',
        question: 'What reasons are given not to fear?',
      ),
      PathStep(
        'What to think about',
        read: ['Philippians 4:6-9'],
        question: 'Name one thing from verse 8 that is true for you today.',
      ),
      PathStep(
        'Cast your cares',
        read: ['1 Peter 5:6-7'],
        question: 'What would you hand over?',
      ),
      PathStep(
        'Peace left with them',
        read: ['John 14:27'],
        note: 'Jesus says this on the night before his death.',
        question: 'How is this peace said to differ?',
        looks: [WordLook('The word eirēnē', 'G1515')],
      ),
    ],
  ),
  StudyPath(
    'words',
    'Original words',
    'Love and peace',
    'One English word can stand for more than one idea. Tap a word to see '
        'where else it is used.',
    [
      PathStep(
        'agapē: love',
        read: ['1 Corinthians 13:4-8'],
        note:
            'A Greek noun for love. The related verb is the one used for "so '
            'loved" in John 3:16.',
        question: 'Is love here mostly a feeling, or something done?',
        looks: [WordLook('The word agapē', 'G0026'), VerseLook('John 3:16')],
      ),
      PathStep(
        'hesed: love that keeps faith',
        read: ['Psalms 136:1-9'],
        note:
            'The Hebrew hesed is translated here as "loving devotion", and '
            'elsewhere as mercy, kindness or steadfast love. It returns in '
            'every verse.',
        question: 'What does the psalm give as proof of it?',
        looks: [WordLook('The word hesed', 'H2617A')],
      ),
      PathStep(
        'hesed in a family',
        read: ['Ruth 1:8-18'],
        note: 'Naomi uses the same word of what Ruth and Orpah have shown.',
        question: 'Where do you see it in what Ruth does?',
        looks: [WordLook('The word hesed', 'H2617A'), PlaceLook('Moab')],
      ),
      PathStep(
        'shalom: peace',
        read: ['Numbers 6:22-27'],
        note:
            'The Hebrew shalom covers more than quiet: it can mean being '
            'whole and well.',
        question: 'What comes before peace in this blessing?',
        looks: [WordLook('The word shalom', 'H7965G')],
      ),
      PathStep(
        'eirēnē: peace',
        read: ['John 14:25-27'],
        note:
            'The Greek eirēnē. The Greek Old Testament often uses it where '
            'the Hebrew has shalom.',
        question: 'What would this word have meant to people who knew shalom?',
        looks: [WordLook('The word eirēnē', 'G1515')],
      ),
    ],
  ),
];
