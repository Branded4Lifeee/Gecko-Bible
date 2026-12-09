import 'package:flutter/material.dart';

import '../art/art_block.dart';
import '../art/art_places.dart';
import '../data/bible_repository.dart';
import '../data/word_diff.dart';
import '../reading_font.dart';
import '../data/sections.dart';
import '../data/user_data.dart';
import '../reader/book_picker.dart';
import 'commentary_view.dart';
import 'extras.dart';
import 'grammar.dart';
import 'mark_bar.dart';
import 'name_screen.dart';
import 'pronounce.dart';
import 'word_speaker.dart';
import 'tyndale_views.dart';
import 'word_screen.dart';

/// Everything about one verse on a single page.
///
/// Pops with a [Passage] when the reader chooses to go somewhere else.
class StudyScreen extends StatefulWidget {
  const StudyScreen({
    super.key,
    required this.repository,
    required this.passage,
    required this.userData,
  });

  final BibleRepository repository;
  final Passage passage;
  final UserData userData;

  @override
  State<StudyScreen> createState() => _StudyScreenState();
}

class _StudyScreenState extends State<StudyScreen> {
  late var passage = widget.passage;

  /// Whether the words that differ from the main text are marked in the other
  /// translations.
  var marked = true;

  BibleRepository get repository => widget.repository;
  UserData get userData => widget.userData;

  Future<void> _visit(BuildContext context, Widget screen) async {
    final picked = await Navigator.of(
      context,
    ).push<Passage>(MaterialPageRoute(builder: (_) => screen));
    if (picked != null && context.mounted) Navigator.of(context).pop(picked);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final book = repository.book(passage.book);
    final verses = repository.chapter(passage);
    final at = verses.indexWhere((each) => each.number == passage.verse);
    final verse = verses[at];
    // Neighbouring verses in this chapter; psalm titles are skipped.
    Widget step(int by, IconData icon, String tooltip) {
      final next = at + by;
      final usable =
          next >= 0 && next < verses.length && verses[next].label != '0';
      return IconButton(
        tooltip: tooltip,
        icon: Icon(icon),
        onPressed: usable
            ? () => setState(
                () => passage = Passage(
                  passage.book,
                  passage.chapter,
                  verses[next].number,
                ),
              )
            : null,
      );
    }

    final reference = '${book.name} ${passage.chapter}:${verse.label}';
    final words = repository.wordsAt(passage);
    final links = repository.crossReferences(passage, limit: 12);
    final names = repository.names(passage);
    final citedBy = repository.citedBy(passage);
    final matched = repository.matchedNames(passage);
    final notes = repository.notes(passage);
    final fuller = repository.study.fuller(passage);
    final comment = repository.study.commentary(passage);
    final studyNotes = repository.tyndale.notesAt(passage);
    final original = verse.original;
    final translations = [
      for (final each in repository.translations)
        if (repository.translated(each, passage)[verse.number] case final text?)
          (each, text),
    ];
    // Words of the Old Testament are Hebrew or Aramaic; the Apocrypha's and the
    // New Testament's are Greek.
    final hebrew = passage.book < 40;

    // Sections are parted by a fine line, not boxed.
    Widget section(String title, List<Widget> children) => Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Divider(),
          const SizedBox(height: 14),
          Text(title, style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(reference),
        actions: [
          step(-1, Icons.chevron_left, 'Previous verse'),
          step(1, Icons.chevron_right, 'Next verse'),
        ],
      ),
      body: SingleChildScrollView(
        // Each verse starts at the top.
        key: ValueKey(passage.verse),
        padding: EdgeInsets.fromLTRB(
          20,
          8,
          20,
          MediaQuery.paddingOf(context).bottom + 24,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              verse.english,
              style: const TextStyle(
                fontFamily: 'Spectral',
                fontSize: 22,
                height: 1.55,
              ),
            ),
            if (original != null) ...[
              const SizedBox(height: 12),
              Text(
                original,
                textDirection: verse.language?.direction,
                style: TextStyle(
                  fontFamily: verse.language == OriginalLanguage.greek
                      ? null
                      : 'NotoSerifHebrew',
                  fontSize: 20,
                  height: 1.8,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            for (final placed in artAt(repository, passage))
              ArtBlock(
                repository: repository,
                art: placed.art,
                onGo: (next) => Navigator.of(context).pop(next),
              ),
            const SizedBox(height: 8),
            MarkBar(
              userData: userData,
              passage: passage,
              quote: '${verse.english}\n— $reference',
              original: verse.original,
              language: verse.language,
            ),
            ListenableBuilder(
              listenable: userData,
              builder: (context, _) {
                final note = userData.mark(passage).note;
                return note.isEmpty
                    ? const SizedBox.shrink()
                    : section('Your note', [Text(note)]);
              },
            ),
            if (translations.isNotEmpty)
              section('Other translations', [
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilterChip(
                    label: const Text('Mark where they differ'),
                    selected: marked,
                    onSelected: (value) => setState(() => marked = value),
                  ),
                ),
                const SizedBox(height: 8),
                for (final (translation, text) in translations)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: '${translation.title}\n',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: theme.colorScheme.primary,
                            ),
                          ),
                          if (marked)
                            for (final (word, differs) in differences(
                              verse.english,
                              text,
                            ))
                              TextSpan(
                                text: '$word ',
                                style: differs
                                    ? TextStyle(
                                        backgroundColor: theme
                                            .colorScheme
                                            .primary
                                            .withValues(alpha: 0.22),
                                      )
                                    : null,
                              )
                          else
                            TextSpan(text: text),
                        ],
                      ),
                      style: TextStyle(
                        fontFamily: readingFamily(context),
                        fontSize: 17,
                        height: 1.5 * readingSpacing(context),
                      ),
                    ),
                  ),
              ]),
            if (studyNotes.isNotEmpty)
              section('Study notes', [
                StudyNotes(
                  repository: repository,
                  passage: passage,
                  notes: studyNotes,
                  onGo: (target) => Navigator.of(context).pop(target),
                ),
              ]),
            section('About ${book.name}', [
              Text('Written: ${book.date}'),
              const SizedBox(height: 4),
              Text(dateNote, style: theme.textTheme.bodySmall),
              const SizedBox(height: 10),
              if (book.intro.isNotEmpty) Text(book.intro),
              const SizedBox(height: 10),
              Text('${book.section}. ${sectionNotes[book.section] ?? ''}'),
              const SizedBox(height: 10),
              Text(acceptance(book)),
              if (repository.tyndale.intro(book.id) != null)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    icon: const Icon(Icons.menu_book_outlined),
                    label: const Text('Read the full introduction'),
                    onPressed: () async {
                      final picked = await openIntro(context, repository, book);
                      if (picked != null && context.mounted) {
                        Navigator.of(context).pop(picked);
                      }
                    },
                  ),
                ),
            ]),
            if (words.isNotEmpty)
              section('Words', [
                for (final word in words)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: word.text,
                            style: TextStyle(
                              fontSize: 21,
                              fontFamily: hebrew ? 'NotoSerifHebrew' : null,
                            ),
                          ),
                          if (word.gloss.isNotEmpty)
                            TextSpan(text: '  ·  ${word.gloss}'),
                        ],
                      ),
                    ),
                    subtitle: Text(
                      [
                        soundOf(
                          hebrew: hebrew,
                          text: word.text,
                          translit: word.translit,
                        ),
                        describeGrammar(word.morph, greek: !hebrew),
                      ].where((text) => text.isNotEmpty).join('\n'),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        WordSpeaker(
                          text: word.text,
                          language: hebrew
                              ? OriginalLanguage.hebrew
                              : OriginalLanguage.greek,
                          guide: soundOf(
                            hebrew: hebrew,
                            text: word.text,
                            translit: word.translit,
                          ),
                        ),
                        if (word.strong.isNotEmpty)
                          const Icon(Icons.chevron_right),
                      ],
                    ),
                    onTap: word.strong.isEmpty
                        ? null
                        : () => _visit(
                            context,
                            WordScreen(repository: repository, word: word),
                          ),
                  ),
                if (passage.book >= 40 && passage.book <= 54)
                  Text(
                    'Meanings are matched by spelling with words of the New '
                    'Testament, so some may not fit here. A word not found '
                    'there has none.',
                    style: theme.textTheme.bodySmall,
                  ),
              ]),
            if (notes.isNotEmpty)
              section("Translators' notes", [FootNotes(notes: notes)]),
            section('Dictionary', [
              LookUp(repository: repository, text: verse.english),
            ]),
            if (links.isNotEmpty)
              section('Linked passages', [
                // The main collections use a general cross reference list.
                if (!const [
                  'Old Testament',
                  'New Testament',
                ].contains(book.section))
                  Text(editorLinkNote, style: theme.textTheme.bodySmall),
                for (final link in links)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      '${link.label}  ·  '
                      '${repository.book(link.target.book).date}',
                    ),
                    subtitle: Text(
                      link.preview,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onTap: () => Navigator.of(context).pop(link.target),
                  ),
              ]),
            if (citedBy.isNotEmpty)
              section('In other ancient writings', [
                Text(editorLinkNote, style: theme.textTheme.bodySmall),
                for (final use in citedBy)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      '${use.label}  ·  '
                      '${repository.book(use.target.book).date}',
                    ),
                    subtitle: Text(
                      use.text,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onTap: () => Navigator.of(context).pop(use.target),
                  ),
              ]),
            if (names.isNotEmpty)
              section('People and places', [
                for (final name in names)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('${name.name}  ·  ${name.kind}'),
                    subtitle: Text(name.summary),
                    onTap: () => _visit(
                      context,
                      NameScreen(repository: repository, name: name),
                    ),
                  ),
              ]),
            if (matched.isNotEmpty)
              section('Names in this verse', [
                Text(matchedNote, style: theme.textTheme.bodySmall),
                for (final name in matched)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('${name.name}  ·  ${name.kind}'),
                    subtitle: Text(name.summary),
                    onTap: () => _visit(
                      context,
                      NameScreen(repository: repository, name: name),
                    ),
                  ),
              ]),
            if (comment != null || fuller != null)
              section('Commentary', [
                if (comment != null)
                  CommentaryView(
                    repository: repository,
                    body: comment,
                    onGo: (target) => Navigator.of(context).pop(target),
                  ),
                if (fuller != null) FullerCommentary(body: fuller),
              ]),
            if (words.isEmpty &&
                links.isEmpty &&
                comment == null &&
                notes.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 16),
                child: Text(
                  'No original-language words, linked passages, notes or '
                  'commentary are available for this verse yet.',
                ),
              ),
          ],
        ),
      ),
    );
  }
}
