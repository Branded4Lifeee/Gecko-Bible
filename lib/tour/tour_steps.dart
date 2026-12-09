/// What the reader does at a step of the tour.
enum TourAction {
  /// Only read; the app is not to be touched.
  look,

  /// The highlighted part works, and Next moves on.
  tryIt,

  /// Tapping the highlighted part moves on.
  tap,

  /// Swiping across the highlighted part moves on.
  swipe,
}

/// The places of the app, in the order of the bar at the foot.
class TourTab {
  static const today = 0;
  static const read = 1;
  static const study = 2;
  static const library = 3;
  static const mine = 4;
}

class TourStep {
  const TourStep(
    this.title,
    this.body, {
    required this.tab,
    this.target,
    this.action = TourAction.look,
    this.hint,
    this.verseOpen,
  });

  final String title;
  final String body;

  /// The tab this step is shown on.
  final int tab;

  /// The [TourTarget] to light up; none for a message in the middle.
  final String? target;

  final TourAction action;

  /// What to do now, set apart from [body].
  final String? hint;

  /// Whether the first verse's study material should be open.
  final bool? verseOpen;
}

/// A walk through everything the app does. [widgets] is false where there are
/// no home screen widgets to speak of, [radio] where there is no radio and
/// [downloads] where nothing can be downloaded.
List<TourStep> tourSteps({
  required bool widgets,
  bool radio = true,
  bool downloads = true,
}) => [
  const TourStep(
    'Welcome to Branded 4 Life',
    'A short tour shows you everything the app can do, using the app itself. '
        'It takes about two minutes, and you can leave it at any point.',
    tab: TourTab.today,
  ),
  const TourStep(
    'Search everything',
    'Type a verse like John 3:16, a name, a place, a word, or how you feel.',
    tab: TourTab.today,
    target: 'search',
  ),
  const TourStep(
    'Start reading',
    "Read opens today's reading, or where you left off. Listen plays it to "
        'you. Tap the picture to see it whole.',
    tab: TourTab.today,
    target: 'continue',
    action: TourAction.tap,
    hint: 'Tap Read.',
  ),
  const TourStep(
    'Go anywhere',
    'The book and chapter name at the top opens the list of every book. The '
        'magnifying glass searches.',
    tab: TourTab.read,
    target: 'book',
    action: TourAction.tryIt,
    hint: 'Try it, or press Next.',
  ),
  const TourStep(
    'Make it comfortable',
    'Show or hide the Hebrew, Aramaic and Greek under each verse and the art '
        'beside it, change the text size, and choose light, sepia or dark.',
    tab: TourTab.read,
    target: 'display',
    action: TourAction.tryIt,
    hint: 'Try it, then swipe the panel down.',
  ),
  TourStep(
    'Hear it',
    'The headphones read the chapter to you, lit up as it goes, and choose '
        'who reads.${radio ? ' Christian radio is here too.' : ''}',
    tab: TourTab.read,
    target: 'listen',
    action: TourAction.tryIt,
    hint: 'Try it, then swipe the panel down.',
  ),
  const TourStep(
    'More while you read',
    'Your notes and highlights, two texts side by side, and adding the '
        'chapter to a list.',
    tab: TourTab.read,
    target: 'more',
    action: TourAction.tryIt,
    hint: 'Have a look, or press Next.',
  ),
  const TourStep(
    'Turn the page',
    'Swipe sideways to change chapters. There are arrows at the end of each '
        'chapter too. Where places are named, you can open a map of them.',
    tab: TourTab.read,
    target: 'page',
    action: TourAction.swipe,
    hint: 'Swipe left now.',
    verseOpen: false,
  ),
  const TourStep(
    'Study any verse',
    'Every verse opens up where it is.',
    tab: TourTab.read,
    target: 'verse',
    action: TourAction.tap,
    hint: 'Tap this verse.',
    verseOpen: false,
  ),
  const TourStep(
    'What is behind the verse',
    'Words shows the original language word by word. Links shows related '
        'passages, People who and where is named, and Commentary explains. '
        'Where there is art of the verse, it is here too.',
    tab: TourTab.read,
    target: 'layers',
    action: TourAction.tap,
    hint: 'Tap Links.',
    verseOpen: true,
  ),
  const TourStep(
    'Keep it or send it',
    'Highlight in four colors, bookmark, write a note, add it to a list, copy '
        'it or share it.',
    tab: TourTab.read,
    target: 'marks',
    verseOpen: true,
  ),
  const TourStep(
    'Study',
    'The ways of going deeper are all in one place.',
    tab: TourTab.read,
    target: 'nav-study',
    action: TourAction.tap,
    hint: 'Tap Study.',
  ),
  const TourStep(
    'Behind each picture',
    'Accounts side by side, study paths, learning by heart, connections '
        'between verses, a dictionary, maps, a timeline, and verses for how '
        'you are feeling.',
    tab: TourTab.study,
    target: 'study-side',
  ),
  const TourStep(
    'The Library',
    'Every book, including the ones most Bibles leave out.',
    tab: TourTab.study,
    target: 'nav-library',
    action: TourAction.tap,
    hint: 'Tap Library.',
  ),
  const TourStep(
    'Story books',
    'Fifty stories told in pictures and simple words, which can be read to '
        'you.',
    tab: TourTab.library,
    target: 'story-books',
  ),
  const TourStep(
    'Who includes what',
    'Choose a tradition to see which books it includes. Tap a book to learn '
        'what it is and open a chapter.',
    tab: TourTab.library,
    target: 'canons',
    action: TourAction.tryIt,
    hint: 'Try a tradition, or press Next.',
  ),
  const TourStep(
    'Mine',
    'What you have made your own.',
    tab: TourTab.library,
    target: 'nav-mine',
    action: TourAction.tap,
    hint: 'Tap Mine.',
  ),
  const TourStep(
    'Notes, lists and plans',
    'Your highlights and notes, your own lists of verses, and reading plans '
        'with a daily reminder.',
    tab: TourTab.mine,
    target: 'mine',
  ),
  if (downloads)
    const TourStep(
      'Offline downloads',
      'Story book pictures, art for the scriptures and voices, to keep for '
          'when there is no connection. Everything else is in the app already.',
      tab: TourTab.mine,
      target: 'downloads',
    ),
  TourStep(
    widgets ? 'Widgets, backups and this tour' : 'Backups and this tour',
    '${widgets ? 'Put a daily verse, your place or your plan on your home '
              'screen. ' : ''}'
    'Back up your notes so they are never lost. You can replay this tour '
    'here at any time.',
    tab: TourTab.mine,
    target: 'extras',
  ),
  const TourStep(
    'Back to Today',
    'Today is where the app opens.',
    tab: TourTab.mine,
    target: 'nav-today',
    action: TourAction.tap,
    hint: 'Tap Today.',
  ),
  const TourStep(
    'Read a little each day',
    'Follow a plan and its reading heads this page each day. Finishing the '
        'chapters ticks the day off.',
    tab: TourTab.today,
    target: 'plan',
  ),
  const TourStep(
    "You're ready",
    'Reading and study work without a connection. Enjoy your reading.',
    tab: TourTab.today,
  ),
];
