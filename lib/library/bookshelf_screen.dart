import 'package:flutter/material.dart';

import '../data/bible_repository.dart';
import '../data/progress.dart';
import '../data/user_data.dart';
import '../settings.dart';
import '../theme.dart';
import '../ui/panels.dart';
import '../ui/gallery.dart';

/// Every book as a spine on a shelf, filled as far as it has been read. Pops
/// with a [Passage] to read.
class BookshelfScreen extends StatelessWidget {
  const BookshelfScreen({
    super.key,
    required this.repository,
    required this.settings,
    required this.userData,
  });

  final BibleRepository repository;
  final Settings settings;
  final UserData userData;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return GalleryScaffold(
      title: 'Your bookshelf',
      body: ListenableBuilder(
        listenable: Listenable.merge([userData, settings]),
        builder: (context, _) {
          final seen = chaptersSeen(repository, settings, userData);
          final done = <int, int>{};
          for (final (book, _) in seen) {
            done[book] = (done[book] ?? 0) + 1;
          }
          final books = repository.books;
          int read(Book book) => (done[book.id] ?? 0).clamp(0, book.chapters);
          final chapters = books.fold(0, (sum, b) => sum + b.chapters);
          final readChapters = books.fold(0, (sum, b) => sum + read(b));
          final finished = books.where((b) => read(b) == b.chapters).length;
          return ListView(
            padding: EdgeInsets.fromLTRB(
              16,
              0,
              16,
              MediaQuery.paddingOf(context).bottom + 24,
            ),
            children: [
              Text(
                '$readChapters of $chapters chapters read',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontFamily: 'Spectral',
                ),
              ),
              const SizedBox(height: 4),
              Text(
                finished == 1
                    ? '1 book of ${books.length} finished'
                    : '$finished books of ${books.length} finished',
                style: TextStyle(color: scheme.primary),
              ),
              const SizedBox(height: 8),
              LinearProgressIndicator(
                value: readChapters / chapters,
                minHeight: 4,
                borderRadius: BorderRadius.circular(2),
              ),
              for (final section in {for (final b in books) b.section}) ...[
                SectionLabel(section),
                Wrap(
                  // Boards of neighbouring spines meet to make one shelf.
                  runSpacing: 14,
                  crossAxisAlignment: WrapCrossAlignment.end,
                  children: [
                    for (final book in books.where((b) => b.section == section))
                      _Spine(
                        book: book,
                        read: read(book),
                        onTap: () => _open(context, book),
                      ),
                  ],
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  Future<void> _open(BuildContext context, Book book) async {
    final picked = await showModalBottomSheet<Passage>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => ListenableBuilder(
        listenable: userData,
        builder: (context, _) {
          final seen = chaptersSeen(repository, settings, userData);
          final noted = userData.chaptersRead().keys;
          final all = [
            for (var c = 1; c <= book.chapters; c++)
              seen.contains((book.id, c)),
          ].every((read) => read);
          final any = noted.any((each) => each.$1 == book.id);
          final scheme = Theme.of(context).colorScheme;
          return SingleChildScrollView(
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
                const Text('Filled chapters are read. Tap one to open it.'),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (var c = 1; c <= book.chapters; c++)
                      Semantics(
                        button: true,
                        label:
                            'Chapter $c, '
                            '${seen.contains((book.id, c)) ? 'read' : 'not read'}',
                        excludeSemantics: true,
                        child: Material(
                          color: seen.contains((book.id, c))
                              ? scheme.primary
                              : scheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(10),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () =>
                                Navigator.of(context).pop(Passage(book.id, c)),
                            child: SizedBox.square(
                              dimension: 44,
                              child: Center(
                                child: Text(
                                  '$c',
                                  textScaler: TextScaler.noScaling,
                                  style: TextStyle(
                                    color: seen.contains((book.id, c))
                                        ? scheme.onPrimary
                                        : scheme.onSurface,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children: [
                    if (!all)
                      OutlinedButton(
                        onPressed: () {
                          for (var c = 1; c <= book.chapters; c++) {
                            if (!seen.contains((book.id, c))) {
                              userData.markRead(book.id, c);
                            }
                          }
                        },
                        child: const Text('I have read all of it'),
                      ),
                    if (any)
                      TextButton(
                        onPressed: () {
                          for (var c = 1; c <= book.chapters; c++) {
                            userData.markUnread(book.id, c);
                          }
                        },
                        child: const Text('Clear what is marked'),
                      ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
    if (picked != null && context.mounted) Navigator.of(context).pop(picked);
  }
}

/// One book on the shelf: taller for longer books, filled from the foot.
class _Spine extends StatelessWidget {
  const _Spine({required this.book, required this.read, required this.onTap});

  final Book book;
  final int read;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final height = 112.0 + book.chapters.clamp(0, 50) * 0.8;
    final fraction = read / book.chapters;
    final label = '${book.name}, $read of ${book.chapters} chapters read';
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Material(
              color: scheme.surfaceContainerHigh,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(6),
                ),
                side: BorderSide(
                  color: fraction == 1
                      ? Night.gold
                      : scheme.outlineVariant.withValues(alpha: 0.8),
                ),
              ),
              child: InkWell(
                onTap: onTap,
                child: SizedBox(
                  width: 28,
                  height: height,
                  child: Stack(
                    children: [
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        height: height * fraction,
                        child: ColoredBox(
                          color: scheme.primary.withValues(alpha: 0.45),
                        ),
                      ),
                      Positioned.fill(
                        child: RotatedBox(
                          quarterTurns: 3,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                book.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textScaler: TextScaler.noScaling,
                                style: TextStyle(
                                  fontFamily: 'Spectral',
                                  fontSize: 11,
                                  color: scheme.onSurface,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Container(
            width: 32,
            height: 5,
            color: scheme.primary.withValues(alpha: 0.55),
          ),
        ],
      ),
    );
  }
}
