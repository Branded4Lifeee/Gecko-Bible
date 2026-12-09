/// Stories and passages that are told more than once: inside the Bible, in
/// books left out of it, and by Josephus, who wrote the history of the same
/// years. Each one opens in the compare screen with the other tellings a tap
/// away.
library;

class Retold {
  const Retold(this.group, this.title, this.under, this.first, this.others);

  /// The heading it is listed under.
  final String group;
  final String title;
  final String under;

  /// A reference, as `resolveRef` reads it, to the account in the Bible.
  final String first;

  /// The other accounts as (label, reference); the first fills the second pane.
  final List<(String, String)> others;
}

const retoldGroups = [
  'Told twice in the Bible',
  'Told again in other writings',
  'Josephus and the New Testament',
];

const retold = [
  Retold(
    'Told twice in the Bible',
    'David counts the people',
    'Samuel blames the Lord’s anger; Chronicles names an adversary.',
    '2 Samuel 24',
    [('1 Chronicles 21', '1 Chronicles 21'), ('Josephus', 'AJ07 13')],
  ),
  Retold(
    'Told twice in the Bible',
    'Bringing the ark to Jerusalem',
    'The same procession, with more about the Levites in Chronicles.',
    '2 Samuel 6',
    [
      ('1 Chronicles 13', '1 Chronicles 13'),
      ('1 Chronicles 15', '1 Chronicles 15'),
    ],
  ),
  Retold(
    'Told twice in the Bible',
    'Solomon builds the temple',
    'Kings and Chronicles, with Josephus as a third telling.',
    '1 Kings 6',
    [('2 Chronicles 3', '2 Chronicles 3'), ('Josephus', 'AJ08 3')],
  ),
  Retold(
    'Told twice in the Bible',
    'Hezekiah and the Assyrians',
    'Three tellings of the siege of Jerusalem, and Josephus.',
    '2 Kings 18',
    [
      ('Isaiah 36', 'Isaiah 36'),
      ('2 Chronicles 32', '2 Chronicles 32'),
      ('Josephus', 'AJ10 1'),
    ],
  ),
  Retold(
    'Told twice in the Bible',
    'Manasseh',
    'Chronicles tells of his prayer; Kings does not.',
    '2 Kings 21',
    [
      ('2 Chronicles 33', '2 Chronicles 33'),
      ('Prayer of Manasses', 'Prayer of Manasses 1'),
    ],
  ),
  Retold(
    'Told twice in the Bible',
    'Josiah finds the book of the law',
    'The reform, in Kings and in Chronicles.',
    '2 Kings 22',
    [('2 Chronicles 34', '2 Chronicles 34'), ('Josephus', 'AJ10 4')],
  ),
  Retold(
    'Told twice in the Bible',
    'Jerusalem falls to Babylon',
    'Jeremiah closes with the same chapter that ends Kings.',
    '2 Kings 25',
    [('Jeremiah 52', 'Jeremiah 52'), ('Josephus', 'AJ10 9')],
  ),
  Retold(
    'Told twice in the Bible',
    'A psalm in two places',
    'David’s song of thanks, in Samuel and in the Psalms.',
    'Psalms 18',
    [('2 Samuel 22', '2 Samuel 22')],
  ),
  Retold(
    'Told twice in the Bible',
    'The same psalm twice',
    'Psalm 14 appears again as Psalm 53, with small changes.',
    'Psalms 14',
    [('Psalms 53', 'Psalms 53')],
  ),
  Retold(
    'Told twice in the Bible',
    'The Ten Commandments twice',
    'Given at Sinai, and spoken again before Israel entered the land.',
    'Exodus 20',
    [('Deuteronomy 5', 'Deuteronomy 5'), ('Josephus', 'AJ03 5')],
  ),
  Retold(
    'Told twice in the Bible',
    'Who came back from exile',
    'The same list of families, in Ezra and in Nehemiah.',
    'Ezra 2',
    [('Nehemiah 7', 'Nehemiah 7')],
  ),
  Retold(
    'Told twice in the Bible',
    'Jude and 2 Peter',
    'Two short letters warning about false teachers in almost the same words.',
    '2 Peter 2',
    [('Jude 1', 'Jude 1')],
  ),
  Retold(
    'Told again in other writings',
    'Creation',
    'Genesis 1 beside Jubilees and Josephus.',
    'Genesis 1',
    [('Jubilees 2', 'JUB 2'), ('Josephus', 'AJ01 1')],
  ),
  Retold(
    'Told again in other writings',
    'The Flood',
    'Jubilees and 1 Enoch tell what led up to it.',
    'Genesis 6',
    [('Jubilees 5', 'JUB 5'), ('1 Enoch 6', '1EN 6'), ('Josephus', 'AJ01 3')],
  ),
  Retold(
    'Told again in other writings',
    'Abraham and Isaac on the mountain',
    'Jubilees adds who stood watching.',
    'Genesis 22',
    [('Jubilees 18', 'JUB 18'), ('Josephus', 'AJ01 13')],
  ),
  Retold(
    'Told again in other writings',
    'Joseph sold by his brothers',
    'Josephus fills in the road to Dothan.',
    'Genesis 37',
    [('Josephus', 'AJ02 3'), ('Jubilees 34', 'JUB 34')],
  ),
  Retold(
    'Told again in other writings',
    'Crossing the sea',
    'The Exodus as Josephus and Jubilees tell it.',
    'Exodus 14',
    [('Josephus', 'AJ02 16'), ('Jubilees 48', 'JUB 48')],
  ),
  Retold(
    'Told again in other writings',
    'The watchers',
    'The quotation in Jude, beside the book it comes from.',
    'Jude 1:14',
    [('1 Enoch 1', '1EN 1:9')],
  ),
  Retold(
    'Told again in other writings',
    'Daniel and the writing on the wall',
    'Belshazzar’s feast, in Josephus.',
    'Daniel 5',
    [('Josephus', 'AJ10 11')],
  ),
  Retold(
    'Told again in other writings',
    'Cyrus lets the people go home',
    'The decree that ends the exile.',
    'Ezra 1',
    [('Josephus', 'AJ11 1')],
  ),
  Retold(
    'Told again in other writings',
    'Esther',
    'Josephus retells the story, with the king named Artaxerxes.',
    'Esther 3',
    [('Josephus', 'AJ11 6')],
  ),
  Retold(
    'Told again in other writings',
    'The temple cleansed (Hanukkah)',
    'Two books of Maccabees and Josephus.',
    '1 Maccabees 4',
    [('2 Maccabees 10', '2 Maccabees 10'), ('Josephus', 'AJ12 7')],
  ),
  Retold(
    'Josephus and the New Testament',
    'The census under Quirinius',
    'Luke names the governor; Josephus tells of the census.',
    'Luke 2',
    [('Josephus', 'AJ18 1')],
  ),
  Retold(
    'Josephus and the New Testament',
    'John the Baptist',
    'Mark tells of his death at Herod’s court; Josephus gives another view.',
    'Mark 6',
    [('Josephus', 'AJ18 5')],
  ),
  Retold(
    'Josephus and the New Testament',
    'What Josephus wrote about Jesus',
    'A short passage that scholars still discuss; parts may have been '
        'added later.',
    'Luke 23',
    [('Josephus', 'AJ18 3')],
  ),
  Retold(
    'Josephus and the New Testament',
    'Theudas',
    'Gamaliel mentions him in Acts; Josephus tells what became of him.',
    'Acts 5',
    [('Josephus', 'AJ20 5')],
  ),
  Retold(
    'Josephus and the New Testament',
    'The famine in Judea',
    'Agabus foretells it in Acts; Josephus tells of the relief sent.',
    'Acts 11',
    [('Josephus', 'AJ20 2')],
  ),
  Retold(
    'Josephus and the New Testament',
    'The death of Herod Agrippa',
    'Acts and Josephus both tell of the king who died at Caesarea.',
    'Acts 12',
    [('Josephus', 'AJ19 8')],
  ),
  Retold(
    'Josephus and the New Testament',
    'James, the brother of Jesus',
    'Josephus tells how James was put to death.',
    'Acts 15',
    [('Josephus', 'AJ20 9')],
  ),
  Retold(
    'Josephus and the New Testament',
    'The temple burns',
    'What Jesus said would happen, and Josephus, who watched it.',
    'Matthew 24',
    [('Josephus', 'BJ06 4'), ('Luke 21', 'Luke 21')],
  ),
];
