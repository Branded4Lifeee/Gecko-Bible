// Gustave Doré's engravings of the Bible, in the order of Project Gutenberg
// 8710 (The Doré Gallery of Bible Illustrations), each with the passage it
// pictures. The titles and references were set by hand for this app and match
// ENGRAVINGS in tool/build_pictures.py, which also makes assets/art/ from the
// plates themselves.

/// One engraving and where it belongs.
class Engraving {
  const Engraving(this.number, this.title, this.passage);

  /// The plate's number, 1 to 100.
  final int number;
  final String title;

  /// Such as "Genesis 6:9-22". Always within one chapter.
  final String passage;

  /// "001" to "100".
  String get key => '$number'.padLeft(3, '0');

  /// Small, and always in the app.
  String get thumbnail => 'assets/art/thumb/$key.webp';

  /// Large and in the app, for the engravings that head its pages; null for
  /// the rest, which come large with the art download.
  String? get hero =>
      heroNumbers.contains(number) ? 'assets/art/hero/$key.webp' : null;
}

/// Matches HEROES in tool/build_pictures.py.
const heroNumbers = {
  6, 15, 31, 36, 38, 44, 46, 52, 57, 58, 59, 61, //
  63, 64, 68, 69, 75, 78, 82, 84, 88, 91, 92, 93,
};

Engraving engraving(int number) => engravings[number - 1];

const engravings = [
  Engraving(1, 'The creation of Eve', 'Genesis 2:18-24'),
  Engraving(2, 'Sent out of the garden', 'Genesis 3:22-24'),
  Engraving(3, 'The murder of Abel', 'Genesis 4:1-16'),
  Engraving(4, 'The flood', 'Genesis 7:11-24'),
  Engraving(5, 'Noah’s curse', 'Genesis 9:18-27'),
  Engraving(6, 'The tower of Babel', 'Genesis 11:1-9'),
  Engraving(7, 'Abraham and the three visitors', 'Genesis 18:1-8'),
  Engraving(8, 'The destruction of Sodom', 'Genesis 19:15-28'),
  Engraving(9, 'Hagar sent away', 'Genesis 21:9-14'),
  Engraving(10, 'Hagar in the wilderness', 'Genesis 21:15-19'),
  Engraving(11, 'Abraham is tested', 'Genesis 22:1-14'),
  Engraving(12, 'The burial of Sarah', 'Genesis 23:1-20'),
  Engraving(13, 'Eliezer and Rebekah', 'Genesis 24:10-28'),
  Engraving(14, 'Isaac blesses Jacob', 'Genesis 27:18-29'),
  Engraving(15, 'Jacob keeps Laban’s flocks', 'Genesis 29:9-30'),
  Engraving(16, 'Joseph sold by his brothers', 'Genesis 37:23-28'),
  Engraving(17, 'Joseph explains Pharaoh’s dream', 'Genesis 41:14-36'),
  Engraving(18, 'Joseph makes himself known', 'Genesis 45:1-15'),
  Engraving(19, 'Moses in the reeds', 'Exodus 2:1-10'),
  Engraving(20, 'The battle for Gibeon', 'Joshua 10:5-14'),
  Engraving(21, 'Jael and Sisera', 'Judges 4:17-22'),
  Engraving(22, 'Deborah’s song', 'Judges 5:1-5'),
  Engraving(23, 'Jephthah met by his daughter', 'Judges 11:29-34'),
  Engraving(24, 'Jephthah’s daughter and her friends', 'Judges 11:35-40'),
  Engraving(25, 'Samson and the lion', 'Judges 14:5-6'),
  Engraving(26, 'Samson and Delilah', 'Judges 16:4-20'),
  Engraving(27, 'The death of Samson', 'Judges 16:23-31'),
  Engraving(28, 'Naomi and her daughters-in-law', 'Ruth 1:6-18'),
  Engraving(29, 'Ruth and Boaz', 'Ruth 2:1-13'),
  Engraving(30, 'The ark comes back', '1 Samuel 6:10-15'),
  Engraving(31, 'Saul and David', '1 Samuel 18:6-11'),
  Engraving(32, 'David spares Saul', '1 Samuel 24:1-12'),
  Engraving(33, 'The death of Saul', '1 Samuel 31:1-6'),
  Engraving(34, 'The death of Absalom', '2 Samuel 18:9-15'),
  Engraving(35, 'David mourns Absalom', '2 Samuel 18:31-33'),
  Engraving(36, 'Solomon', '1 Kings 4:29-34'),
  Engraving(37, 'Solomon’s judgment', '1 Kings 3:16-28'),
  Engraving(38, 'Cedars for the temple', '1 Kings 5:6-10'),
  Engraving(39, 'The prophet and the lion', '1 Kings 13:23-28'),
  Engraving(40, 'Fire on Ahaziah’s soldiers', '2 Kings 1:9-12'),
  Engraving(41, 'Elijah taken up', '2 Kings 2:9-12'),
  Engraving(42, 'The death of Jezebel', '2 Kings 9:30-37'),
  Engraving(43, 'Esther exposes Haman', 'Esther 7:1-7'),
  Engraving(44, 'Isaiah', 'Isaiah 6:1-8'),
  Engraving(45, 'Sennacherib’s army destroyed', '2 Kings 19:35-37'),
  Engraving(46, 'Baruch', 'Jeremiah 36:1-8'),
  Engraving(47, 'Ezekiel speaks', 'Ezekiel 2:1-7'),
  Engraving(48, 'The valley of dry bones', 'Ezekiel 37:1-14'),
  Engraving(49, 'Daniel', 'Daniel 6:1-4'),
  Engraving(50, 'The fiery furnace', 'Daniel 3:19-27'),
  Engraving(51, 'Belshazzar’s feast', 'Daniel 5:1-9'),
  Engraving(52, 'Daniel in the lions’ den', 'Daniel 6:16-23'),
  Engraving(53, 'Amos', 'Amos 1:1'),
  Engraving(54, 'Jonah preaches to Nineveh', 'Jonah 3:1-10'),
  Engraving(55, 'Daniel and the priests of Bel', 'Daniel (Greek) 14:1-22'),
  Engraving(56, 'Heliodorus driven from the temple', '2 Maccabees 3:23-29'),
  Engraving(57, 'The birth of Jesus', 'Luke 2:1-20'),
  Engraving(58, 'The star in the east', 'Matthew 2:1-11'),
  Engraving(59, 'The escape to Egypt', 'Matthew 2:13-15'),
  Engraving(60, 'The killing of the children', 'Matthew 2:16-18'),
  Engraving(61, 'Jesus among the teachers', 'Luke 2:41-52'),
  Engraving(62, 'Jesus heals the sick', 'Matthew 4:23-25'),
  Engraving(63, 'The Sermon on the Mount', 'Matthew 5:1-12'),
  Engraving(64, 'Jesus calms the storm', 'Matthew 8:23-27'),
  Engraving(65, 'The man who could not speak', 'Matthew 9:32-34'),
  Engraving(66, 'Jesus in the synagogue', 'Matthew 13:53-58'),
  Engraving(67, 'Picking grain on the Sabbath', 'Mark 2:23-28'),
  Engraving(68, 'Jesus walks on the water', 'Matthew 14:22-33'),
  Engraving(69, 'The entry into Jerusalem', 'Matthew 21:1-11'),
  Engraving(70, 'The coin for Caesar', 'Mark 12:13-17'),
  Engraving(71, 'The widow’s offering', 'Mark 12:41-44'),
  Engraving(72, 'Jairus’s daughter raised', 'Mark 5:35-43'),
  Engraving(73, 'The good Samaritan', 'Luke 10:30-35'),
  Engraving(74, 'The Samaritan at the inn', 'Luke 10:33-35'),
  Engraving(75, 'The son who came home', 'Luke 15:11-24'),
  Engraving(76, 'Lazarus and the rich man', 'Luke 16:19-31'),
  Engraving(77, 'The Pharisee and the tax collector', 'Luke 18:9-14'),
  Engraving(78, 'The woman at the well', 'John 4:5-26'),
  Engraving(79, 'The woman accused', 'John 8:3-11'),
  Engraving(80, 'Lazarus raised', 'John 11:38-44'),
  Engraving(81, 'Mary Magdalene', 'Luke 8:1-3'),
  Engraving(82, 'The last supper', 'Matthew 26:17-30'),
  Engraving(83, 'Anguish in the garden', 'Luke 22:39-46'),
  Engraving(84, 'Jesus prays in Gethsemane', 'Matthew 26:36-46'),
  Engraving(85, 'The betrayal', 'Mark 14:43-50'),
  Engraving(86, 'Jesus falls under the cross', 'John 19:16-18'),
  Engraving(87, 'The flogging', 'Matthew 27:26'),
  Engraving(88, 'The crucifixion', 'Luke 23:33-38'),
  Engraving(89, 'The death of Jesus', 'Matthew 27:45-56'),
  Engraving(90, 'The burial of Jesus', 'Matthew 27:57-61'),
  Engraving(91, 'The angel at the tomb', 'Matthew 28:1-8'),
  Engraving(92, 'The road to Emmaus', 'Luke 24:13-32'),
  Engraving(93, 'Jesus is taken up', 'Luke 24:50-53'),
  Engraving(94, 'The stoning of Stephen', 'Acts 7:54-60'),
  Engraving(95, 'Saul on the Damascus road', 'Acts 9:1-9'),
  Engraving(96, 'Peter freed from prison', 'Acts 12:5-11'),
  Engraving(97, 'Paul at Ephesus', 'Acts 19:17-20'),
  Engraving(98, 'Paul seized in Jerusalem', 'Acts 21:27-36'),
  Engraving(99, 'The shipwreck', 'Acts 27:39-44'),
  Engraving(100, 'Death on the pale horse', 'Revelation 6:7-8'),
];
