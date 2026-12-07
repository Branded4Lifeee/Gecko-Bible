/// Screens and pieces for the Tyndale Open Study Notes.
library;

import 'package:flutter/material.dart';

import '../data/bible_repository.dart';
import '../data/tyndale.dart';
import '../ui/gallery.dart';
import 'tyndale_text.dart';

/// The line that gives the notes' source, small, under whatever shows them.
class TyndaleCreditLine extends StatelessWidget {
  const TyndaleCreditLine({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Text(tyndaleCredit, style: Theme.of(context).textTheme.bodySmall),
  );
}

/// The Tyndale notes on a verse. A note on a wider passage that takes in the
/// verse is folded away until it is asked for, since it is long and speaks of
/// more than this verse.
class StudyNotes extends StatelessWidget {
  const StudyNotes({
    super.key,
    required this.repository,
    required this.passage,
    required this.onGo,
    this.notes,
  });

  final BibleRepository repository;
  final Passage passage;
  final ValueChanged<Passage> onGo;

  /// The notes, when the caller has them already.
  final List<StudyNote>? notes;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final found = notes ?? repository.tyndale.notesAt(passage);
    if (found.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Text('There is no study note on this verse.'),
      );
    }
    final bookName = repository.book(passage.book).name;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final note in found)
          if (!note.isRange)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: TyndaleText(body: note.body, onGo: onGo),
            )
          else
            ExpansionTile(
              key: ValueKey('${note.chapter}:${note.verse}-${note.endVerse}'),
              tilePadding: EdgeInsets.zero,
              childrenPadding: const EdgeInsets.only(bottom: 8),
              title: Text(
                'On $bookName ${note.label}',
                style: theme.textTheme.titleSmall?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
              children: [TyndaleText(body: note.body, onGo: onGo)],
            ),
        const TyndaleCreditLine(),
      ],
    );
  }
}

/// A book's introduction from Tyndale. Pops with a [Passage] when a reference in
/// it is tapped.
class TyndaleIntroScreen extends StatelessWidget {
  const TyndaleIntroScreen({
    super.key,
    required this.repository,
    required this.book,
  });

  final BibleRepository repository;
  final Book book;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final intro = repository.tyndale.intro(book.id);
    final bottom = MediaQuery.paddingOf(context).bottom + 32;
    return Scaffold(
      appBar: AppBar(title: Text('About ${book.name}')),
      body: intro == null
          ? const Center(child: Text('There is no introduction to this book.'))
          : ListView(
              padding: EdgeInsets.fromLTRB(20, 4, 20, bottom),
              children: [
                for (final (name, text) in intro.facts)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: theme.colorScheme.primary,
                          ),
                        ),
                        TyndaleText(
                          body: text,
                          size: 16,
                          onGo: (passage) => Navigator.of(context).pop(passage),
                        ),
                      ],
                    ),
                  ),
                const Divider(height: 28),
                TyndaleText(
                  body: intro.body,
                  onGo: (passage) => Navigator.of(context).pop(passage),
                ),
                const TyndaleCreditLine(),
              ],
            ),
    );
  }
}

/// Opens a book's introduction. Gives back the passage the reader chose, if one
/// was.
Future<Passage?> openIntro(
  BuildContext context,
  BibleRepository repository,
  Book book,
) => Navigator.of(context).push<Passage>(
  MaterialPageRoute(
    builder: (_) => TyndaleIntroScreen(repository: repository, book: book),
  ),
);

/// The articles on people and themes: search them or scroll. Pops with a
/// [Passage].
class ArticlesScreen extends StatefulWidget {
  const ArticlesScreen({super.key, required this.repository});

  final BibleRepository repository;

  @override
  State<ArticlesScreen> createState() => _ArticlesScreenState();
}

enum _Kind { all, people, themes }

class _ArticlesScreenState extends State<ArticlesScreen> {
  late final all = widget.repository.tyndale.articles();
  var kind = _Kind.all;
  var typed = '';

  List<Article> get shown {
    final words = typed
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty);
    return [
      for (final article in all)
        if ((kind == _Kind.all || (kind == _Kind.people) == article.isPerson) &&
            words.every(article.title.toLowerCase().contains))
          article,
    ];
  }

  Future<void> _open(Article article) async {
    final picked = await Navigator.of(context).push<Passage>(
      MaterialPageRoute(
        builder: (_) =>
            ArticleScreen(repository: widget.repository, article: article),
      ),
    );
    if (picked != null && mounted) Navigator.of(context).pop(picked);
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom + 24;
    final items = shown;
    return GalleryScaffold(
      title: 'Themes and people',
      art: heroArt(44),
      body: ListView.builder(
        padding: EdgeInsets.only(bottom: bottom),
        itemCount: items.length + 2,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search),
                      labelText: 'Search a theme or a person',
                    ),
                    onChanged: (text) => setState(() => typed = text),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final (each, name) in const [
                        (_Kind.all, 'All'),
                        (_Kind.people, 'People'),
                        (_Kind.themes, 'Themes'),
                      ])
                        ChoiceChip(
                          label: Text(name),
                          selected: kind == each,
                          onSelected: (_) => setState(() => kind = each),
                        ),
                    ],
                  ),
                ],
              ),
            );
          }
          if (index == 1) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
              child: Text(
                items.isEmpty
                    ? 'Nothing matches “${typed.trim()}”.'
                    : '${items.length} articles from the Tyndale Open Study '
                          'Notes, each with the passages to read for it.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            );
          }
          final article = items[index - 2];
          return ListTile(
            key: ValueKey(article.id),
            contentPadding: const EdgeInsets.symmetric(horizontal: 20),
            title: Text(article.title),
            subtitle: Text(article.isPerson ? 'Person' : 'Theme'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _open(article),
          );
        },
      ),
    );
  }
}

/// One article. Pops with a [Passage] when a reference in it is tapped.
class ArticleScreen extends StatelessWidget {
  const ArticleScreen({
    super.key,
    required this.repository,
    required this.article,
  });

  final BibleRepository repository;
  final Article article;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom + 32;
    return Scaffold(
      appBar: AppBar(title: Text(article.title)),
      body: ListView(
        padding: EdgeInsets.fromLTRB(20, 4, 20, bottom),
        children: [
          TyndaleText(
            body: repository.tyndale.body(article),
            onGo: (passage) => Navigator.of(context).pop(passage),
          ),
          const TyndaleCreditLine(),
        ],
      ),
    );
  }
}
