import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/bible_repository.dart';
import '../data/sections.dart';
import '../data/user_data.dart';
import '../reader/book_picker.dart';
import 'mark_bar.dart';
import 'name_screen.dart';
import 'word_screen.dart';

/// Everything about one verse on a single page.
///
/// Pops with a [Passage] when the reader chooses to go somewhere else.
class StudyScreen extends StatelessWidget {
  const StudyScreen({
    super.key,
    required this.repository,
    required this.passage,
    required this.userData,
  });

  final BibleRepository repository;
  final Passage passage;
  final UserData userData;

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
    final verse = repository
        .chapter(passage)
        .firstWhere((each) => each.number == passage.verse);
    final reference = '${book.name} ${passage.chapter}:${verse.label}';
    final words = repository.study.words(passage);
    final links = repository.crossReferences(passage, limit: 12);
    final names = repository.names(passage);
    final comment = repository.study.commentary(passage);
    final original = verse.original;
    // The Old Testament and Apocrypha words are Hebrew or Aramaic.
    final hebrew = passage.book < 55;

    Widget section(String title, List<Widget> children) => Card(
      margin: const EdgeInsets.only(top: 14),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              style: theme.textTheme.titleMedium?.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(height: 8),
            ...children,
          ],
        ),
      ),
    );

    return Scaffold(
      appBar: AppBar(title: Text(reference)),
      body: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          16,
          8,
          16,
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
            const SizedBox(height: 8),
            MarkBar(
              userData: userData,
              passage: passage,
              onCopy: () => Clipboard.setData(
                ClipboardData(text: '${verse.english}\n— $reference'),
              ),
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
            ]),
            if (words.isNotEmpty)
              section('Words', [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  textDirection: hebrew ? TextDirection.rtl : TextDirection.ltr,
                  children: [
                    for (final word in words)
                      ActionChip(
                        label: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              word.text,
                              style: TextStyle(
                                fontSize: 19,
                                fontFamily: hebrew ? 'NotoSerifHebrew' : null,
                              ),
                            ),
                            Text(
                              word.gloss,
                              textDirection: TextDirection.ltr,
                              style: theme.textTheme.labelSmall,
                            ),
                          ],
                        ),
                        onPressed: () => _visit(
                          context,
                          WordScreen(repository: repository, word: word),
                        ),
                      ),
                  ],
                ),
              ]),
            if (links.isNotEmpty)
              section('Linked passages', [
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
            if (comment != null)
              section('Commentary', [
                const Text("Matthew Henry's Concise Commentary"),
                const SizedBox(height: 8),
                Text(comment),
              ]),
            if (words.isEmpty && links.isEmpty && comment == null)
              const Padding(
                padding: EdgeInsets.only(top: 16),
                child: Text(
                  'No original-language words, linked passages or commentary '
                  'are available for this verse yet.',
                ),
              ),
          ],
        ),
      ),
    );
  }
}
