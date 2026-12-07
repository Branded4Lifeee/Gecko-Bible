import 'package:flutter/material.dart';

import '../data/bible_repository.dart';
import '../data/peshitta.dart';

/// The Syriac New Testament, book by book.
class PeshittaScreen extends StatelessWidget {
  const PeshittaScreen({super.key, required this.repository});

  final BibleRepository repository;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final have = repository.peshitta.books;
    final books = [
      for (final book in repository.books)
        if (book.section == 'New Testament' && have.contains(book.id)) book,
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Syriac New Testament')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          20,
          8,
          20,
          MediaQuery.paddingOf(context).bottom + 24,
        ),
        children: [
          Text(
            'The Peshitta is the Bible of the Syriac churches, in the Aramaic '
            'of Syria. It was made from the Greek, probably in the early '
            'fifth century, and the Syriac churches still read it. This is '
            'the New Testament as it was printed in 1905, with James '
            "Murdock's English of the Syriac beside it, so where it differs "
            'from the Greek-based Bibles, the English follows the Syriac.',
            style: theme.textTheme.bodyLarge?.copyWith(height: 1.5),
          ),
          const SizedBox(height: 8),
          Text(
            'Syriac is written from right to left, and this text has no '
            'vowel marks. The oldest Peshitta did not have 2 Peter, 2 and 3 '
            'John, Jude or Revelation; printed editions add them from later '
            'Syriac versions.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 8),
          for (final book in books)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(book.name),
              subtitle: Text(
                '${repository.peshitta.chapters(book.id)} chapters',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () async {
                final passage = await Navigator.of(context).push<Passage>(
                  MaterialPageRoute(
                    builder: (_) => SyriacChapterScreen(
                      repository: repository,
                      book: book,
                      chapter: 1,
                    ),
                  ),
                );
                if (passage != null && context.mounted) {
                  Navigator.of(context).pop(passage);
                }
              },
            ),
          const SizedBox(height: 16),
          Text(peshittaCredit, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

/// One chapter in Syriac, each verse with Murdock's English under it.
class SyriacChapterScreen extends StatefulWidget {
  const SyriacChapterScreen({
    super.key,
    required this.repository,
    required this.book,
    required this.chapter,
  });

  final BibleRepository repository;
  final Book book;
  final int chapter;

  @override
  State<SyriacChapterScreen> createState() => _SyriacChapterScreenState();
}

class _SyriacChapterScreenState extends State<SyriacChapterScreen> {
  late int _chapter = widget.chapter;
  final _scroll = ScrollController();

  int get _last => widget.repository.peshitta.chapters(widget.book.id);

  void _go(int chapter) {
    setState(() => _chapter = chapter);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Future<void> _pick() async {
    final chosen = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var number = 1; number <= _last; number++)
                ChoiceChip(
                  label: Text('$number'),
                  selected: number == _chapter,
                  onSelected: (_) => Navigator.of(context).pop(number),
                ),
            ],
          ),
        ),
      ),
    );
    if (chosen != null) _go(chosen);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final verses = widget.repository.peshitta.chapter(widget.book.id, _chapter);
    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.book.name} $_chapter'),
        actions: [
          IconButton(
            tooltip: 'Choose a chapter',
            icon: const Icon(Icons.format_list_numbered),
            onPressed: _pick,
          ),
        ],
      ),
      body: ListView(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        children: [
          for (final verse in verses) _verse(theme, verse),
          const SizedBox(height: 8),
          Text(peshittaCredit, style: theme.textTheme.bodySmall),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            children: [
              TextButton.icon(
                onPressed: _chapter > 1 ? () => _go(_chapter - 1) : null,
                icon: const Icon(Icons.chevron_left),
                label: const Text('Previous'),
              ),
              Expanded(
                child: TextButton(
                  onPressed: () => Navigator.of(
                    context,
                  ).pop(Passage(widget.book.id, _chapter)),
                  child: const Text(
                    'Read this chapter',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: _chapter < _last ? () => _go(_chapter + 1) : null,
                icon: const Icon(Icons.chevron_right),
                iconAlignment: IconAlignment.end,
                label: const Text('Next'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _verse(ThemeData theme, SyriacVerse verse) {
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            textDirection: TextDirection.rtl,
            children: [
              SizedBox(
                width: 28,
                child: Text(
                  '${verse.number}',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  verse.syriac,
                  textDirection: TextDirection.rtl,
                  style: const TextStyle(
                    fontFamily: 'NotoSansSyriac',
                    fontSize: 24,
                    height: 1.7,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            verse.english ??
                'Murdock reads this verse together with the one before it.',
            style: verse.english == null
                ? theme.textTheme.bodySmall?.copyWith(
                    fontStyle: FontStyle.italic,
                  )
                : theme.textTheme.bodyMedium?.copyWith(height: 1.4),
          ),
        ],
      ),
    );
  }
}
