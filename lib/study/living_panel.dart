import 'package:flutter/material.dart';

import '../art/art_block.dart';
import '../art/art_places.dart';
import '../data/bible_repository.dart';
import '../data/flashcards.dart';
import '../data/study_repository.dart';
import '../data/tyndale.dart';
import '../data/user_data.dart';
import '../settings_scope.dart';
import '../tour/tour_target.dart';
import 'commentary_view.dart';
import 'extras.dart';
import 'grammar.dart';
import 'mark_bar.dart';
import 'name_screen.dart';
import 'pronounce.dart';
import 'word_speaker.dart';
import 'study_screen.dart';
import 'topics_screen.dart';
import 'tyndale_views.dart';
import 'word_heat.dart';
import 'word_screen.dart';
import '../i18n/i18n.dart';

/// Study material that unfolds under a verse, without leaving the page.
class LivingPanel extends StatefulWidget {
  const LivingPanel({
    super.key,
    required this.repository,
    required this.passage,
    required this.userData,
    required this.onGo,
    this.onLight,
  });

  final BibleRepository repository;
  final Passage passage;
  final UserData userData;

  /// Called when the reader chooses another passage.
  final ValueChanged<Passage> onGo;

  /// Told the other verses of this chapter that use the chosen word, so the
  /// page behind can light them.
  final ValueChanged<Set<int>>? onLight;

  @override
  State<LivingPanel> createState() => _LivingPanelState();
}

enum _Layer {
  words('Words'),
  notes('Notes'),
  links('Links'),
  people('People'),
  commentary('Commentary'),
  topics('Topics'),
  art('Art');

  const _Layer(this.title);

  final String title;

  /// [title] in the language being shown.
  String get label => switch (this) {
    words => t('Words'),
    notes => t('Notes'),
    links => t('Links'),
    people => t('People'),
    commentary => t('Commentary'),
    topics => t('Topics'),
    art => t('Art'),
  };
}

class _LivingPanelState extends State<LivingPanel> {
  var layer = _Layer.words;
  Word? word;

  /// Where else the chosen word is used: the other verses of this chapter,
  /// and how many verses in all.
  ({List<int> here, int all})? uses;

  /// How many verses use the chosen word, by (book id, chapter).
  Map<(int, int), int> spread = const {};

  late final HeatLayout layout = HeatLayout([
    for (final book in repository.books)
      if (book.inCanon(Canon.protestant)) book,
  ]);

  void _choose(Word each) {
    final here = widget.passage;
    final found = each.strong.isEmpty
        ? const <Passage>[]
        : repository.study.occurrences(each.strong);
    final inChapter = [
      for (final use in found)
        if (use.book == here.book &&
            use.chapter == here.chapter &&
            use.verse != here.verse)
          use.verse!,
    ];
    final counts = <(int, int), int>{};
    for (final use in found) {
      counts[(use.book, use.chapter)] =
          (counts[(use.book, use.chapter)] ?? 0) + 1;
    }
    setState(() {
      word = each;
      uses = each.strong.isEmpty ? null : (here: inChapter, all: found.length);
      spread = counts;
    });
    widget.onLight?.call(inChapter.toSet());
  }

  /// The subjects that speak of this verse, found once for each verse.
  late var topics = repository.topics.about(widget.passage);

  /// Tyndale's notes on this verse, found once for each verse.
  late List<StudyNote> studyNotes = repository.tyndale.notesAt(widget.passage);

  String _usesLine(({List<int> here, int all}) found) {
    final count = found.all == 1
        ? t('Used in 1 verse')
        : fill(t('Used in {n} verses'), {'n': found.all});
    if (found.here.isEmpty) {
      return fill(t('{count}, none other in this chapter.'), {'count': count});
    }
    final verses = found.here.length == 1
        ? fill(t('verse {n}'), {'n': found.here.single})
        : fill(t('verses {list}'), {'list': found.here.join(', ')});
    return '$count. ${fill(t('Also in this chapter, lit in the text: {verses}.'), {'verses': verses})}';
  }

  @override
  void didUpdateWidget(LivingPanel old) {
    super.didUpdateWidget(old);
    final here = widget.passage;
    if (old.passage.book != here.book ||
        old.passage.chapter != here.chapter ||
        old.passage.verse != here.verse) {
      topics = repository.topics.about(here);
      studyNotes = repository.tyndale.notesAt(here);
      word = null;
      uses = null;
      spread = const {};
      if (layer == _Layer.topics && topics.isEmpty) layer = _Layer.words;
      if (layer == _Layer.notes && studyNotes.isEmpty) layer = _Layer.words;
    }
  }

  BibleRepository get repository => widget.repository;

  Future<void> _visit(Widget screen) async {
    final picked = await Navigator.of(
      context,
    ).push<Passage>(MaterialPageRoute(builder: (_) => screen));
    if (picked != null && mounted) widget.onGo(picked);
  }

  /// The verse as the database holds it, with its original where there is one.
  Verse? _verse() => repository
      .chapter(widget.passage)
      .where((verse) => verse.number == widget.passage.verse)
      .firstOrNull;

  String _quote() {
    final passage = widget.passage;
    return '${repository.verseText(passage)}\n— '
        '${repository.book(passage.book).name} '
        '${passage.chapter}:${passage.verse}';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Material rather than a decorated box, so tile ripples stay visible.
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(0, 6, 0, 14),
      child: Material(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: _contents(context),
        ),
      ),
    );
  }

  Widget _contents(BuildContext context) {
    // Art is offered only where there is some of this verse.
    final art = artAt(repository, widget.passage);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TourTarget(
          id: 'layers',
          child: Wrap(
            spacing: 6,
            children: [
              for (final each in _Layer.values)
                if ((each != _Layer.art || art.isNotEmpty) &&
                    (each != _Layer.topics || topics.isNotEmpty) &&
                    (each != _Layer.notes || studyNotes.isNotEmpty))
                  ChoiceChip(
                    label: Text(each.label),
                    showCheckmark: false,
                    visualDensity: VisualDensity.compact,
                    labelPadding: const EdgeInsets.symmetric(horizontal: 2),
                    selected: each == layer,
                    onSelected: (_) => setState(() => layer = each),
                  ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        ...switch (layer) {
          _Layer.words => _words(context),
          _Layer.notes => [
            StudyNotes(
              repository: repository,
              passage: widget.passage,
              notes: studyNotes,
              onGo: widget.onGo,
            ),
          ],
          _Layer.links => _links(),
          _Layer.people => _people(),
          _Layer.commentary => _commentary(),
          _Layer.topics => _topics(),
          _Layer.art => [
            for (final placed in art)
              ArtBlock(
                repository: repository,
                art: placed.art,
                onGo: widget.onGo,
              ),
          ],
        },
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            icon: const Icon(Icons.open_in_full, size: 18),
            label: Text(t('Study view')),
            onPressed: () => _visit(
              StudyScreen(
                repository: repository,
                passage: widget.passage,
                userData: widget.userData,
              ),
            ),
          ),
        ),
        const Divider(),
        TourTarget(
          id: 'marks',
          child: MarkBar(
            userData: widget.userData,
            passage: widget.passage,
            quote: _quote(),
            original: _verse()?.original,
            language: _verse()?.language,
          ),
        ),
      ],
    );
  }

  static List<Widget> get _none => [
    Padding(
      padding: const EdgeInsets.all(8),
      child: Text(t('None available for this verse.')),
    ),
  ];

  // The Old Testament and Apocrypha words are Hebrew or Aramaic.
  TextStyle get _originalStyle =>
      TextStyle(fontSize: 20, fontFamily: _hebrew ? 'NotoSerifHebrew' : null);

  /// Words of the Old Testament are Hebrew or Aramaic; those of the Apocrypha
  /// and the New Testament are Greek.
  bool get _hebrew => widget.passage.book < 40;

  List<Widget> _words(BuildContext context) {
    final words = repository.wordsAt(widget.passage);
    // Without tagged originals, offer the English words to the dictionaries.
    if (words.isEmpty) {
      return [
        Text(t('Look up a word')),
        const SizedBox(height: 6),
        LookUp(
          repository: repository,
          text: repository.verseText(widget.passage),
        ),
      ];
    }
    final chosen = word;
    // Words learned in Learn Hebrew and Greek are marked, and counted.
    final saved = SettingsScope.maybeOf(context)?.vocabCards ?? '';
    final deck = Flashcards.parse(saved);
    bool knows(Word each) =>
        each.strong.isNotEmpty &&
        (deck.of(each.strong)?.box ?? 0) >= Flashcards.learnedFrom;
    final tagged = {
      for (final each in words)
        if (each.strong.isNotEmpty) each.strong,
    };
    final known = deck.learned(tagged);
    return [
      if (known > 0)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            known == tagged.length
                ? t('You know every word here.')
                : fill(t('You know {n} of {all} words here.'), {
                    'n': known,
                    'all': tagged.length,
                  }),
            style: TextStyle(color: Theme.of(context).colorScheme.primary),
          ),
        ),
      if (chosen != null)
        ListTile(
          title: Text.rich(
            TextSpan(
              children: [
                TextSpan(text: chosen.text, style: _originalStyle),
                if (chosen.gloss.isNotEmpty)
                  TextSpan(text: '  ·  ${chosen.gloss}'),
              ],
            ),
          ),
          subtitle: Text(
            [
              soundOf(
                hebrew: _hebrew,
                text: chosen.text,
                translit: chosen.translit,
              ),
              describeGrammar(chosen.morph, greek: !_hebrew),
              if (uses case final found?) _usesLine(found),
            ].where((text) => text.isNotEmpty).join('\n'),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              WordSpeaker(
                text: chosen.text,
                language: _hebrew
                    ? OriginalLanguage.hebrew
                    : OriginalLanguage.greek,
                guide: soundOf(
                  hebrew: _hebrew,
                  text: chosen.text,
                  translit: chosen.translit,
                ),
              ),
              if (chosen.strong.isNotEmpty)
                TextButton(
                  onPressed: () =>
                      _visit(WordScreen(repository: repository, word: chosen)),
                  child: Text(t('Every use')),
                ),
            ],
          ),
        ),
      if (chosen != null && spread.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                t('Across the whole Bible, from Genesis to Revelation:'),
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 4),
              WordHeat(
                layout: layout,
                counts: spread,
                onChapter: (book, chapter) =>
                    widget.onGo(Passage(book.id, chapter)),
              ),
            ],
          ),
        ),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        // Keep the original reading order: right to left for Hebrew.
        textDirection: _hebrew ? TextDirection.rtl : TextDirection.ltr,
        children: [
          for (final each in words)
            Material(
              color: each == chosen
                  ? Theme.of(context).colorScheme.secondaryContainer
                  : Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => _choose(each),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(each.text, style: _originalStyle),
                      Text(
                        each.gloss,
                        textDirection: TextDirection.ltr,
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                      if (knows(each))
                        Icon(
                          Icons.check_circle,
                          size: 12,
                          semanticLabel: t('Known'),
                          color: Theme.of(context).colorScheme.primary,
                        ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
      if (widget.passage.book >= 40 && widget.passage.book <= 54)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Text(
            t(
              'Meanings are matched by spelling with words of the New Testament, so some may not fit here. A word not found there has none.',
            ),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
    ];
  }

  List<Widget> _links() {
    final links = repository.crossReferences(widget.passage, limit: 8);
    final citedBy = repository.citedBy(widget.passage);
    if (links.isEmpty && citedBy.isEmpty) return _none;
    Widget tile(String label, String text, Passage target) => ListTile(
      title: Text(label),
      subtitle: Text(text, maxLines: 2, overflow: TextOverflow.ellipsis),
      onTap: () => widget.onGo(target),
    );
    return [
      for (final link in links) tile(link.label, link.preview, link.target),
      if (citedBy.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Text(t('In other ancient writings')),
        ),
      for (final use in citedBy.take(5)) tile(use.label, use.text, use.target),
    ];
  }

  List<Widget> _people() {
    final names = repository.names(widget.passage);
    final matched = repository.matchedNames(widget.passage);
    if (names.isEmpty && matched.isEmpty) return _none;
    return [
      if (matched.isNotEmpty) const Text(matchedNote),
      for (final name in [...names, ...matched])
        ListTile(
          title: Text('${name.name}  ·  ${name.kind}'),
          subtitle: Text(name.summary),
          onTap: () => _visit(NameScreen(repository: repository, name: name)),
        ),
    ];
  }

  List<Widget> _topics() => [
    Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
      child: Text(t('Subjects that speak of this verse')),
    ),
    Wrap(
      spacing: 6,
      children: [
        for (final topic in topics.take(40))
          ActionChip(
            visualDensity: VisualDensity.compact,
            label: Text(topic.term),
            onPressed: () async {
              final picked = await openTopic(context, repository, topic);
              if (picked != null && mounted) widget.onGo(picked);
            },
          ),
      ],
    ),
    if (topics.length > 40)
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
        child: Text(
          fill(t('{n} more under Topics in Study.'), {'n': topics.length - 40}),
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ),
  ];

  List<Widget> _commentary() {
    final notes = repository.notes(widget.passage);
    final comment = repository.study.commentary(widget.passage);
    final fuller = repository.study.fuller(widget.passage);
    if (notes.isEmpty && comment == null && fuller == null) return _none;
    return [
      if (notes.isNotEmpty) FootNotes(notes: notes),
      if (comment != null)
        CommentaryView(
          repository: repository,
          body: comment,
          onGo: widget.onGo,
        ),
      if (fuller != null) FullerCommentary(body: fuller),
    ];
  }
}
