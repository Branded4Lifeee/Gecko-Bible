import 'package:flutter/material.dart';

import '../data/bible_repository.dart';
import '../data/flashcards.dart';
import '../data/study_repository.dart';
import '../data/vocab.dart';
import '../settings.dart';
import '../theme.dart';
import '../ui/gallery.dart';
import 'letter_course.dart';
import 'pronounce.dart';
import 'word_screen.dart';
import 'word_speaker.dart';

/// The face for a Hebrew word or letter.
TextStyle _original(bool hebrew, double size, {FontWeight? weight}) =>
    TextStyle(
      fontFamily: hebrew ? 'NotoSerifHebrew' : serif,
      fontSize: size,
      fontWeight: weight,
      height: 1.3,
    );

/// Opens a word's page; resolves to a passage if one was chosen to read.
Future<Passage?> _openWord(
  BuildContext context,
  BibleRepository repository, {
  required String strong,
  required String lemma,
  required String translit,
  required String gloss,
}) => Navigator.of(context).push<Passage>(
  MaterialPageRoute(
    builder: (_) => WordScreen(
      repository: repository,
      word: Word(
        text: lemma,
        translit: translit,
        gloss: gloss,
        strong: strong,
        morph: '',
      ),
    ),
  ),
);

/// Learn to read the letters of Greek and Hebrew, then practice the words
/// the Bible uses most. Pops with a [Passage] when a verse is chosen.
class LearnScreen extends StatefulWidget {
  const LearnScreen({
    super.key,
    required this.repository,
    required this.settings,
  });

  final BibleRepository repository;
  final Settings settings;

  @override
  State<LearnScreen> createState() => _LearnScreenState();
}

class _LearnScreenState extends State<LearnScreen> {
  late final Future<Vocab> loading = Vocab.load();

  Future<void> _open(Widget screen) async {
    final picked = await Navigator.of(
      context,
    ).push<Passage>(MaterialPageRoute(builder: (_) => screen));
    if (picked != null && mounted) Navigator.of(context).pop(picked);
  }

  Widget _heading(String title, String note) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 22, 20, 6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(title, style: galleryTitle(context, 24)),
        ),
        Text(
          note,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    ),
  );

  /// "5 to review · 12 of 120 learned", or an invitation to begin.
  String _progress(VocabLanguage language) {
    final cards = Flashcards.parse(widget.settings.vocabCards);
    final keys = [for (final word in language.words) word.strong];
    final today = Flashcards.dayOf(DateTime.now());
    final due = cards.due(keys, today).length;
    final learned = cards.learned(keys);
    if (cards.met(keys) == 0) {
      return 'Start with the ${language.words.length} words you will meet most';
    }
    return '${due == 0 ? 'Nothing to review today' : '$due to review'}'
        ' · $learned of ${language.words.length} learned';
  }

  @override
  Widget build(BuildContext context) {
    return GalleryScaffold(
      title: 'Learn Hebrew and Greek',
      art: heroArt(46),
      body: SingleChildScrollView(
        padding: EdgeInsets.only(
          bottom: MediaQuery.paddingOf(context).bottom + 24,
        ),
        child: FutureBuilder<Vocab>(
          future: loading,
          builder: (context, snapshot) {
            final vocab = snapshot.data;
            if (vocab == null) {
              return const Padding(
                padding: EdgeInsets.all(40),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            return ListenableBuilder(
              listenable: widget.settings,
              builder: (context, _) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Padding(
                    padding: EdgeInsets.fromLTRB(20, 0, 20, 4),
                    child: Text(
                      'Learn the letters first, then practice the words the '
                      'Bible uses most. Each word comes back after a longer '
                      'wait when you know it, and sooner when you miss it.',
                      style: TextStyle(
                        fontFamily: serif,
                        fontSize: 17,
                        height: 1.55,
                      ),
                    ),
                  ),
                  _heading('Greek', 'The language of the New Testament'),
                  GalleryRow(
                    title: 'Learn the Greek letters',
                    under:
                        'One at a time: hear it, trace it with your finger, '
                        'then name it',
                    onTap: () => _open(
                      LetterCourseScreen(
                        settings: widget.settings,
                        language: vocab.greek,
                        hebrew: false,
                      ),
                    ),
                  ),
                  GalleryRow(
                    title: 'The Greek alphabet',
                    under: '24 letters, each with a word to meet it in',
                    onTap: () => _open(
                      AlphabetScreen(
                        repository: widget.repository,
                        language: vocab.greek,
                        hebrew: false,
                      ),
                    ),
                  ),
                  GalleryRow(
                    line: true,
                    title: 'Greek words to practice',
                    under: _progress(vocab.greek),
                    onTap: () => _open(
                      PracticeScreen(
                        repository: widget.repository,
                        settings: widget.settings,
                        language: vocab.greek,
                        hebrew: false,
                      ),
                    ),
                  ),
                  _heading(
                    'Hebrew',
                    'The language of most of the Old Testament, read from '
                        'right to left',
                  ),
                  GalleryRow(
                    title: 'Learn the Hebrew letters',
                    under:
                        'One at a time: hear it, trace it with your finger, '
                        'then name it',
                    onTap: () => _open(
                      LetterCourseScreen(
                        settings: widget.settings,
                        language: vocab.hebrew,
                        hebrew: true,
                      ),
                    ),
                  ),
                  GalleryRow(
                    title: 'The Hebrew alphabet',
                    under: '22 letters, each with a word to meet it in',
                    onTap: () => _open(
                      AlphabetScreen(
                        repository: widget.repository,
                        language: vocab.hebrew,
                        hebrew: true,
                      ),
                    ),
                  ),
                  GalleryRow(
                    line: true,
                    title: 'Hebrew words to practice',
                    under: _progress(vocab.hebrew),
                    onTap: () => _open(
                      PracticeScreen(
                        repository: widget.repository,
                        settings: widget.settings,
                        language: vocab.hebrew,
                        hebrew: true,
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Every letter with its name, its sound and a word that begins with it.
class AlphabetScreen extends StatelessWidget {
  const AlphabetScreen({
    super.key,
    required this.repository,
    required this.language,
    required this.hebrew,
  });

  final BibleRepository repository;
  final VocabLanguage language;
  final bool hebrew;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GalleryScaffold(
      title: hebrew ? 'The Hebrew alphabet' : 'The Greek alphabet',
      body: SingleChildScrollView(
        padding: EdgeInsets.only(
          bottom: MediaQuery.paddingOf(context).bottom + 24,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                hebrew
                    ? 'Hebrew is read from right to left. The letters are '
                          'all consonants; the vowels are small marks under '
                          'and over them. Five letters have a different form '
                          'at the end of a word. The sounds here are a guide; '
                          'Hebrew has been said in different ways over time.'
                    : 'The sounds here are a guide. Greek was said '
                          'differently in different places and times, and '
                          'these are the ones most used for reading the New '
                          'Testament.',
                style: const TextStyle(
                  fontFamily: serif,
                  fontSize: 17,
                  height: 1.55,
                ),
              ),
            ),
            for (final (index, letter) in language.letters.indexed)
              _tile(context, theme, letter, index > 0),
          ],
        ),
      ),
    );
  }

  Widget _tile(
    BuildContext context,
    ThemeData theme,
    AlphabetLetter letter,
    bool line,
  ) {
    final guide = soundOf(
      hebrew: hebrew,
      text: letter.word,
      translit: letter.translit,
    );
    return Container(
      decoration: BoxDecoration(
        border: line
            ? Border(top: BorderSide(color: theme.colorScheme.outlineVariant))
            : null,
      ),
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 78,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  letter.mark,
                  style: _original(hebrew, 40, weight: FontWeight.w600),
                ),
                if (letter.alternate.isNotEmpty)
                  Text(
                    letter.alternate,
                    style: _original(
                      hebrew,
                      26,
                    ).copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
              ],
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  letter.name,
                  style: const TextStyle(
                    fontFamily: serif,
                    fontSize: 19,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(letter.sound, style: const TextStyle(height: 1.4)),
                if (hebrew && letter.alternate.isNotEmpty)
                  Text(
                    'The form ${letter.alternate} is used at the end of a word.',
                    style: TextStyle(
                      height: 1.4,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                const SizedBox(height: 6),
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () async {
                    final picked = await _openWord(
                      context,
                      repository,
                      strong: letter.strong,
                      lemma: letter.word,
                      translit: letter.translit,
                      gloss: letter.gloss,
                    );
                    if (picked != null && context.mounted) {
                      Navigator.of(context).pop(picked);
                    }
                  },
                  child: Row(
                    children: [
                      Text(
                        letter.word,
                        style: _original(
                          hebrew,
                          22,
                        ).copyWith(color: theme.colorScheme.primary),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '${letter.gloss}  ·  $guide',
                          style: TextStyle(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      WordSpeaker(
                        text: letter.word,
                        language: hebrew
                            ? OriginalLanguage.hebrew
                            : OriginalLanguage.greek,
                        guide: guide,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A round of flashcards: words due for review come first, then new ones.
/// Each answer is kept at once, so a round can be left at any point.
class PracticeScreen extends StatefulWidget {
  const PracticeScreen({
    super.key,
    required this.repository,
    required this.settings,
    required this.language,
    required this.hebrew,
    this.today,
  });

  final BibleRepository repository;
  final Settings settings;
  final VocabLanguage language;
  final bool hebrew;

  /// The day to count from; the real one unless a test sets it.
  final int? today;

  /// How many words one round holds, and how many of them can be new.
  static const roundSize = 12;
  static const newPerRound = 6;

  @override
  State<PracticeScreen> createState() => _PracticeScreenState();
}

class _PracticeScreenState extends State<PracticeScreen> {
  late Flashcards cards = Flashcards.parse(widget.settings.vocabCards);
  late final int today = widget.today ?? Flashcards.dayOf(DateTime.now());
  late List<VocabWord> queue = _round();
  final asked = <String>{};
  var position = 0;
  var shown = false;
  var knew = 0;
  var missed = 0;

  Map<String, VocabWord> get _byStrong => {
    for (final word in widget.language.words) word.strong: word,
  };

  List<VocabWord> _round() {
    final keys = [for (final word in widget.language.words) word.strong];
    final byStrong = _byStrong;
    final due = cards.due(keys, today).take(PracticeScreen.roundSize).toList();
    final room = PracticeScreen.roundSize - due.length;
    final fresh = cards.fresh(
      keys,
      room < PracticeScreen.newPerRound ? room : PracticeScreen.newPerRound,
    );
    return [
      for (final key in [...due, ...fresh]) byStrong[key]!,
    ];
  }

  void _answer(bool right) {
    final word = queue[position];
    cards.answer(word.strong, knew: right, today: today);
    widget.settings.vocabCards = cards.save();
    setState(() {
      if (right) {
        knew++;
      } else {
        missed++;
        // A missed word comes round once more in this round.
        if (asked.add(word.strong)) queue = [...queue, word];
      }
      position++;
      shown = false;
    });
  }

  void _again() => setState(() {
    cards = Flashcards.parse(widget.settings.vocabCards);
    queue = _round();
    asked.clear();
    position = 0;
    shown = false;
    knew = 0;
    missed = 0;
  });

  /// When the next word is due, in plain words.
  String _next() {
    final keys = [for (final word in widget.language.words) word.strong];
    final days = [
      for (final key in keys)
        if (cards.of(key) case final state?) state.due - today,
    ];
    if (days.isEmpty) return '';
    final soonest = days.reduce((a, b) => a < b ? a : b);
    if (soonest <= 0) return '';
    return soonest == 1
        ? 'The next words are due tomorrow.'
        : 'The next words are due in $soonest days.';
  }

  @override
  Widget build(BuildContext context) {
    final finished = position >= queue.length;
    return GalleryScaffold(
      title: widget.hebrew ? 'Hebrew words' : 'Greek words',
      body: SingleChildScrollView(
        padding: EdgeInsets.only(
          bottom: MediaQuery.paddingOf(context).bottom + 24,
        ),
        child: finished ? _summary(context) : _card(context, queue[position]),
      ),
    );
  }

  Widget _summary(BuildContext context) {
    final theme = Theme.of(context);
    final total = knew + missed;
    final more = _round().isNotEmpty;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 12),
          Text(
            total == 0 ? 'Nothing is due today' : 'Round finished',
            style: galleryTitle(context, 28),
          ),
          const SizedBox(height: 8),
          Text(
            total == 0
                ? 'Every word you have met is resting until its day comes. '
                      '${_next()}'
                : 'You knew $knew of $total answers'
                      '${missed == 0 ? '.' : ', and $missed will come back soon.'}'
                      ' ${_next()}',
            style: const TextStyle(
              fontFamily: serif,
              fontSize: 17,
              height: 1.55,
            ),
          ),
          const SizedBox(height: 18),
          if (more)
            FilledButton(
              onPressed: _again,
              child: Text(total == 0 ? 'Learn new words' : 'Practice more'),
            ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () => Navigator.of(context).maybePop(),
            child: const Text('Done'),
          ),
          const SizedBox(height: 12),
          Text(
            '${cards.learned([for (final w in widget.language.words) w.strong])} '
            'of ${widget.language.words.length} words learned',
            style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }

  Widget _card(BuildContext context, VocabWord word) {
    final theme = Theme.of(context);
    final guide = soundOf(
      hebrew: widget.hebrew,
      text: word.lemma,
      translit: word.translit,
    );
    final fresh = cards.isNew(word.strong);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                'Word ${position + 1} of ${queue.length}',
                style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
              ),
              const Spacer(),
              if (fresh)
                Chip(
                  label: const Text('New'),
                  visualDensity: VisualDensity.compact,
                  side: BorderSide(color: theme.colorScheme.primary),
                ),
            ],
          ),
          const SizedBox(height: 18),
          Center(
            child: Text(
              word.lemma,
              textAlign: TextAlign.center,
              textDirection: widget.hebrew ? TextDirection.rtl : null,
              style: _original(widget.hebrew, 56, weight: FontWeight.w600),
            ),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  guide,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 18,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              WordSpeaker(
                text: word.lemma,
                language: widget.hebrew
                    ? OriginalLanguage.hebrew
                    : OriginalLanguage.greek,
                guide: guide,
              ),
            ],
          ),
          const SizedBox(height: 24),
          if (!shown)
            FilledButton.tonal(
              onPressed: () => setState(() => shown = true),
              child: const Text('Show the meaning'),
            )
          else ...[
            Center(
              child: Text(
                word.gloss,
                textAlign: TextAlign.center,
                style: galleryTitle(context, 30),
              ),
            ),
            const SizedBox(height: 6),
            Center(
              child: Text(
                'Used ${word.uses} times in the Bible text',
                style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
              ),
            ),
            const SizedBox(height: 6),
            Center(
              child: TextButton(
                onPressed: () async {
                  final picked = await _openWord(
                    context,
                    widget.repository,
                    strong: word.strong,
                    lemma: word.lemma,
                    translit: word.translit,
                    gloss: word.gloss,
                  );
                  if (picked != null && context.mounted) {
                    Navigator.of(context).pop(picked);
                  }
                },
                child: const Text('See where it is used'),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _answer(false),
                    child: const Text('Missed it'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: () => _answer(true),
                    child: const Text('Knew it'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
