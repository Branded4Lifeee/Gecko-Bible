import 'package:flutter/material.dart';

import '../data/bible_repository.dart';
import '../reader/book_picker.dart';
import '../ui/gallery.dart';

/// Pairs of passages worth reading together.
const comparisons = [
  ('Jude and 1 Enoch', 'Jude 1:14', '1 Enoch 1:9'),
  ('Creation and Jubilees', 'Genesis 1:1', 'Jubilees 2:1'),
];

/// Two passages at once: stacked on a phone, side by side when wide.
class CompareScreen extends StatefulWidget {
  const CompareScreen({
    super.key,
    required this.repository,
    required this.first,
    required this.second,
    this.versions = const [],
    this.alternates = const [],
  });

  final BibleRepository repository;
  final Passage first;
  final Passage second;

  /// Other accounts of one story; each can fill the lower pane.
  final List<String> versions;

  /// Other accounts as (label, passage), where a book's name is too long to
  /// show or is not a plain reference.
  final List<(String, Passage)> alternates;

  @override
  State<CompareScreen> createState() => _CompareScreenState();
}

class _CompareScreenState extends State<CompareScreen> {
  late var first = widget.first;
  late var second = widget.second;

  @override
  Widget build(BuildContext context) {
    final repository = widget.repository;
    return GalleryScaffold(
      plain: true,
      title: 'Compare',
      body: SafeArea(
        child: Column(
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  for (final version in widget.versions.skip(1))
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(version),
                        selected:
                            repository.reference(version)!.book == second.book,
                        showCheckmark: false,
                        onSelected: (_) => setState(
                          () => second = repository.reference(version)!,
                        ),
                      ),
                    ),
                  for (final (label, passage) in widget.alternates)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(label),
                        selected:
                            second.book == passage.book &&
                            second.chapter == passage.chapter,
                        showCheckmark: false,
                        onSelected: (_) => setState(() => second = passage),
                      ),
                    ),
                  for (final (title, left, right)
                      in widget.versions.isEmpty && widget.alternates.isEmpty
                          ? comparisons
                          : <(String, String, String)>[])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ActionChip(
                        label: Text(title),
                        onPressed: () => setState(() {
                          first = repository.reference(left)!;
                          second = repository.reference(right)!;
                        }),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) => Flex(
                  direction: box.maxWidth > 600
                      ? Axis.horizontal
                      : Axis.vertical,
                  children: [
                    Expanded(
                      child: _Pane(
                        key: ValueKey(('first', first)),
                        repository: repository,
                        passage: first,
                        onPick: (p) => setState(() => first = p),
                      ),
                    ),
                    // A gold hairline between the two.
                    SizedBox(
                      width: box.maxWidth > 600 ? 1 : double.infinity,
                      height: box.maxWidth > 600 ? double.infinity : 1,
                      child: ColoredBox(
                        color: Theme.of(
                          context,
                        ).colorScheme.primary.withValues(alpha: 0.5),
                      ),
                    ),
                    Expanded(
                      child: _Pane(
                        key: ValueKey(('second', second)),
                        repository: repository,
                        passage: second,
                        onPick: (p) => setState(() => second = p),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Pane extends StatefulWidget {
  const _Pane({
    super.key,
    required this.repository,
    required this.passage,
    required this.onPick,
  });

  final BibleRepository repository;
  final Passage passage;
  final ValueChanged<Passage> onPick;

  @override
  State<_Pane> createState() => _PaneState();
}

class _PaneState extends State<_Pane> {
  final target = GlobalKey();
  late final verses = widget.repository.chapter(widget.passage);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final found = target.currentContext;
      // Only this pane scrolls, not the whole screen.
      if (found != null) {
        Scrollable.of(
          found,
        ).position.ensureVisible(found.findRenderObject()!, alignment: 0.1);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final passage = widget.passage;
    final book = widget.repository.book(passage.book);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextButton.icon(
          icon: const Icon(Icons.unfold_more),
          label: Text('${book.name} ${passage.chapter}'),
          onPressed: () async {
            final picked = await Navigator.of(context).push<Passage>(
              MaterialPageRoute(
                builder: (_) => BookPicker(books: widget.repository.books),
              ),
            );
            if (picked != null && mounted) widget.onPick(picked);
          },
        ),
        Text(
          book.date,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall,
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final verse in verses)
                  Container(
                    key: verse.number == passage.verse ? target : null,
                    padding: const EdgeInsets.all(6),
                    color: verse.number == passage.verse
                        ? theme.colorScheme.secondaryContainer
                        : null,
                    child: Text(
                      '${verse.label}  ${verse.english}',
                      style: const TextStyle(
                        fontFamily: 'Spectral',
                        fontSize: 17,
                        height: 1.5,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
