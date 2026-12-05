import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/bible_repository.dart';
import '../data/sections.dart';
import '../reader/book_picker.dart';
import '../tour/tour_target.dart';
import '../ui/backdrop.dart';
import 'timeline_screen.dart';

/// Every book on one shelf. Choosing a tradition lights the books it includes.
class LibraryScreen extends StatefulWidget {
  const LibraryScreen({
    super.key,
    required this.repository,
    required this.onGo,
  });

  final BibleRepository repository;
  final ValueChanged<Passage> onGo;

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  Canon? canon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final books = widget.repository.books;
    final lit = canon == null
        ? books.length
        : books.where((book) => book.inCanon(canon!)).length;
    final sections = {for (final book in books) book.section};
    return Backdrop(
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            MediaQuery.paddingOf(context).bottom + 20,
          ),
          children: [
            Text(
              'Library',
              style: theme.textTheme.headlineMedium?.copyWith(
                fontFamily: 'Spectral',
              ),
            ),
            TweenAnimationBuilder<int>(
              tween: IntTween(end: lit),
              duration: const Duration(milliseconds: 500),
              builder: (context, count, _) => Text(
                canon == null
                    ? '$count books'
                    : '$count of ${books.length} in the ${canon!.title} canon',
                style: TextStyle(color: theme.colorScheme.primary),
              ),
            ),
            const SizedBox(height: 8),
            Text(dateNote, style: theme.textTheme.bodySmall),
            const SizedBox(height: 8),
            FilledButton.tonalIcon(
              icon: const Icon(Icons.timeline),
              label: const Text('See them on a timeline'),
              onPressed: () async {
                final picked = await Navigator.of(context).push<Passage>(
                  MaterialPageRoute(
                    builder: (_) =>
                        TimelineScreen(repository: widget.repository),
                  ),
                );
                if (picked != null && mounted) widget.onGo(picked);
              },
            ),
            const SizedBox(height: 12),
            TourTarget(
              id: 'canons',
              child: Wrap(
                spacing: 8,
                children: [
                  for (final each in <Canon?>[null, ...Canon.values])
                    ChoiceChip(
                      label: Text(each?.title ?? 'All'),
                      selected: each == canon,
                      showCheckmark: false,
                      onSelected: (_) {
                        HapticFeedback.selectionClick();
                        setState(() => canon = each);
                      },
                    ),
                ],
              ),
            ),
            for (final section in sections) ...[
              Padding(
                padding: const EdgeInsets.only(top: 24, bottom: 6),
                child: Text(section, style: theme.textTheme.titleMedium),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  sectionNotes[section] ?? '',
                  style: theme.textTheme.bodySmall,
                ),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final book in books.where((b) => b.section == section))
                    _tile(book),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _tile(Book book) {
    final scheme = Theme.of(context).colorScheme;
    final included = canon == null || book.inCanon(canon!);
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 350),
      opacity: included ? 1 : 0.35,
      child: Material(
        color: scheme.surfaceContainer.withValues(alpha: 0.85),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(
            color: canon != null && included
                ? scheme.primary
                : scheme.outlineVariant,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _details(book),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            child: Text(
              book.name,
              style: const TextStyle(fontFamily: 'Spectral', fontSize: 15),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _details(Book book) async {
    final chapter = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              book.name,
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontFamily: 'Spectral'),
            ),
            const SizedBox(height: 4),
            Text(
              'Written: ${book.date}',
              style: TextStyle(color: Theme.of(context).colorScheme.primary),
            ),
            const SizedBox(height: 8),
            if (book.intro.isNotEmpty) Text(book.intro),
            const SizedBox(height: 8),
            Text(
              acceptance(book),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            Wrap(
              children: [
                for (var chapter = 1; chapter <= book.chapters; chapter++)
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(chapter),
                    child: Text('$chapter'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
    if (chapter != null && mounted) widget.onGo(Passage(book.id, chapter));
  }
}
