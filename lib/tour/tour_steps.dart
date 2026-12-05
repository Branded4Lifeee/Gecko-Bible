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
  static const library = 2;
  static const connect = 3;
  static const guide = 4;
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
/// no home screen widgets to speak of, and [radio] where there is no radio.
List<TourStep> tourSteps({required bool widgets, bool radio = true}) => [
  const TourStep(
    'Welcome to Gecko Bible',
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
    'Pick up where you left off',
    'This card opens your Bible at the last chapter you read.',
    tab: TourTab.today,
    target: 'continue',
    action: TourAction.tap,
    hint: 'Tap the card.',
  ),
  const TourStep(
    'Go anywhere',
    'The book and chapter name at the top opens the list of every book. The '
        'magnifying glass beside it searches.',
    tab: TourTab.read,
    target: 'book',
    action: TourAction.tryIt,
    hint: 'Try it, or press Next.',
  ),
  const TourStep(
    'Make it comfortable',
    'Show or hide the Hebrew, Aramaic and Greek under each verse, change the '
        'text size, and choose light, sepia or dark.',
    tab: TourTab.read,
    target: 'display',
    action: TourAction.tryIt,
    hint: 'Try it, then swipe the panel down.',
  ),
  const TourStep(
    'More while you read',
    'Your bookmarks and notes, two texts side by side, and Listen: a '
        'chapter read to you in the voice you choose, lit up letter by letter.',
    tab: TourTab.read,
    target: 'more',
    action: TourAction.tryIt,
    hint: 'Have a look, or press Next.',
  ),
  const TourStep(
    'Turn the page',
    'Swipe sideways to change chapters. There are arrows at the end of each '
        'chapter too. Where places are named, a map button appears at the top.',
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
        'Study view puts it all on one page.',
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
    'The Library',
    'Every book, including the ones most Bibles leave out.',
    tab: TourTab.read,
    target: 'nav-library',
    action: TourAction.tap,
    hint: 'Tap Library.',
  ),
  const TourStep(
    'Who includes what',
    'Choose a tradition to see which books it includes. Tap a book to learn '
        'what it is and open a chapter. The timeline shows when each was '
        'written.',
    tab: TourTab.library,
    target: 'canons',
    action: TourAction.tryIt,
    hint: 'Try a tradition, or press Next.',
  ),
  const TourStep(
    'Connect',
    'Follow how one verse leads to another.',
    tab: TourTab.library,
    target: 'nav-connect',
    action: TourAction.tap,
    hint: 'Tap Connect.',
  ),
  const TourStep(
    'Follow the threads',
    'The verse you were on sits in the middle, with linked passages around '
        'it. Tap one to travel there. Read in context opens it.',
    tab: TourTab.connect,
    target: 'web',
    action: TourAction.tryIt,
    hint: 'Tap a circle, or press Next.',
  ),
  const TourStep(
    'Guide',
    'Help finding the right words.',
    tab: TourTab.connect,
    target: 'nav-guide',
    action: TourAction.tap,
    hint: 'Tap Guide.',
  ),
  const TourStep(
    'Verses for how you feel',
    'Write it in your own words or tap a feeling. What you write stays on your '
        'phone and is not saved. Study paths are further down.',
    tab: TourTab.guide,
    target: 'feelings',
    action: TourAction.tryIt,
    hint: 'Tap a feeling, or press Next.',
  ),
  const TourStep(
    'Back to Today',
    'Today is where the app opens.',
    tab: TourTab.guide,
    target: 'nav-today',
    action: TourAction.tap,
    hint: 'Tap Today.',
  ),
  const TourStep(
    'Reading plans',
    'Read a little each day. Finishing the chapters ticks the day off. All '
        'plans has more, lets you make your own, and has a daily reminder.',
    tab: TourTab.today,
    target: 'plan',
  ),
  TourStep(
    'Tools',
    'Paths takes you through a subject step by step, and Learn helps you know '
        'verses by heart. Lists keeps your own verses and books, '
        '${radio ? 'Radio plays Christian stations while you read, ' : ''}'
        'and Notes holds your highlights and can back them up. There is also a '
        'side by side view, a dictionary and a timeline.',
    tab: TourTab.today,
    target: 'tools',
  ),
  TourStep(
    widgets ? 'Widgets and this tour' : 'This tour',
    widgets
        ? 'Put a daily verse, your place or your plan on your home screen, in '
              'the look you like. You can replay this tour here at any time.'
        : 'You can replay this tour here at any time.',
    tab: TourTab.today,
    target: 'extras',
  ),
  const TourStep(
    "You're ready",
    'Reading and study work without a connection. Enjoy your reading.',
    tab: TourTab.today,
  ),
];
