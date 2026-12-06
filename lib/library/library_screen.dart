import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/bible_repository.dart';
import '../data/sections.dart';
import '../data/user_data.dart';
import '../lists/lists_screen.dart';
import '../search_screen.dart';
import '../settings.dart';
import '../reader/book_picker.dart';
import '../stories/story_data.dart';
import '../tour/tour_target.dart';
import '../ui/gallery.dart';
import 'bookshelf_screen.dart';
import 'timeline_screen.dart';

/// The story books, then every book as an index. Choosing a tradition lights
/// the books it includes.
class LibraryScreen extends StatefulWidget {
  const LibraryScreen({
    super.key,
    required this.repository,
    required this.settings,
    required this.userData,
    required this.onGo,
    this.storyBook,
  });

  final BibleRepository repository;
  final Settings settings;
  final UserData userData;
  final ValueChanged<Passage> onGo;

  /// The page of one story book.
  final Widget Function(StoryBook book, Stories stories)? storyBook;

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
    const side = EdgeInsets.symmetric(horizontal: 20);
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TabHeader(
            title: 'Library',
            art: heroArt(36),
            trailing: IconButton(
              tooltip: 'Search',
              iconSize: 28,
              icon: const Icon(Icons.search),
              onPressed: () => _open(
                SearchScreen(
                  repository: widget.repository,
                  userData: widget.userData,
                ),
              ),
            ),
          ),
          if (widget.storyBook != null) _storyBooks(),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
            child: Text('Every book', style: theme.textTheme.headlineSmall),
          ),
          Padding(
            padding: side,
            child: TweenAnimationBuilder<int>(
              tween: IntTween(end: lit),
              duration: const Duration(milliseconds: 500),
              builder: (context, count, _) => Text(
                canon == null
                    ? '$count books'
                    : '$count of ${books.length} in the ${canon!.title} canon',
                style: TextStyle(color: theme.colorScheme.primary),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Padding(
            padding: side,
            child: TourTarget(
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
          ),
          for (final section in sections) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(
                      color: theme.colorScheme.outlineVariant,
                      width: 0.8,
                    ),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 14),
                    Text(section, style: theme.textTheme.titleLarge),
                    Text(
                      sectionNotes[section] ?? '',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 22,
                      children: [
                        for (final book in books.where(
                          (b) => b.section == section,
                        ))
                          _name(book),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 18),
          Padding(
            padding: side,
            child: Text(dateNote, style: theme.textTheme.bodySmall),
          ),
          const SizedBox(height: 10),
          GalleryRow(
            leading: const Icon(Icons.timeline),
            title: 'See them on a timeline',
            onTap: () => _open(TimelineScreen(repository: widget.repository)),
          ),
          GalleryRow(
            leading: const Icon(Icons.shelves),
            title: 'Your bookshelf',
            under: 'How far you have read in each book',
            onTap: () => _open(
              BookshelfScreen(
                repository: widget.repository,
                settings: widget.settings,
                userData: widget.userData,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// The covers of the story books, side by side.
  Widget _storyBooks() {
    final scheme = Theme.of(context).colorScheme;
    return TourTarget(
      id: 'story-books',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
            child: Text(
              'Story books',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 14,
              children: [
                for (final book in storyBooks)
                  SizedBox(
                    width: 200,
                    child: InkWell(
                      onTap: () => _openStoryBook(book),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: Image.asset(
                              book.cover,
                              width: 200,
                              height: 132,
                              fit: BoxFit.cover,
                              excludeFromSemantics: true,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            book.title,
                            style: const TextStyle(
                              fontFamily: 'Spectral',
                              fontSize: 17,
                              height: 1.25,
                            ),
                          ),
                          Text(
                            '${book.length} stories',
                            style: TextStyle(
                              fontSize: 13,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openStoryBook(StoryBook book) async {
    final stories = await Stories.load();
    if (mounted) await _open(widget.storyBook!(book, stories));
  }

  /// Shows a page that may return a passage to read.
  Future<void> _open(Widget screen) async {
    final picked = await Navigator.of(
      context,
    ).push<Passage>(MaterialPageRoute(builder: (_) => screen));
    if (picked != null && mounted) widget.onGo(picked);
  }

  /// One book in the index.
  Widget _name(Book book) {
    final scheme = Theme.of(context).colorScheme;
    final included = canon == null || book.inCanon(canon!);
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 350),
      opacity: included ? 1 : 0.28,
      child: InkWell(
        onTap: () => _details(book),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 11),
          child: Text(
            // A book's name stays on one line.
            book.name.replaceAll(' ', '\u00a0'),
            style: TextStyle(
              fontFamily: 'Spectral',
              fontSize: 17,
              color: canon != null && included
                  ? scheme.primary
                  : scheme.onSurface,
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
            Text(book.name, style: Theme.of(context).textTheme.headlineSmall),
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
            TextButton.icon(
              icon: const Icon(Icons.playlist_add),
              label: const Text('Add book to a list'),
              onPressed: () => showAddToList(
                context,
                widget.userData,
                ListItem(book.id),
                book.name,
              ),
            ),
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
