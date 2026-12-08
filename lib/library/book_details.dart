import 'package:flutter/material.dart';

import '../data/bible_repository.dart';
import '../data/user_data.dart';
import '../lists/lists_screen.dart';
import '../reader/book_picker.dart';
import '../study/book_guide_screen.dart';
import '../study/tyndale_text.dart';
import '../study/tyndale_views.dart';

/// What to know about a book, and a way in: its name and date, the few lines
/// about it, which traditions hold it, and a button for each chapter.
class BookDetails extends StatelessWidget {
  const BookDetails({
    super.key,
    required this.book,
    required this.repository,
    required this.userData,
    required this.onChapter,
    required this.onGo,
    this.padding = const EdgeInsets.fromLTRB(20, 0, 20, 24),
  });

  final Book book;
  final BibleRepository repository;
  final UserData userData;

  /// A chapter was chosen.
  final ValueChanged<int> onChapter;

  /// A passage was chosen, from the introduction.
  final ValueChanged<Passage> onGo;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(book.name, style: theme.textTheme.headlineSmall),
          const SizedBox(height: 4),
          Text(
            'Written: ${book.date}',
            style: TextStyle(color: theme.colorScheme.primary),
          ),
          const SizedBox(height: 8),
          if (book.intro.isNotEmpty) Text(book.intro),
          const SizedBox(height: 8),
          Text(acceptance(book), style: theme.textTheme.bodySmall),
          if (repository.tyndale.intro(book.id) case final intro?) ...[
            const SizedBox(height: 10),
            for (final (name, text) in intro.facts.take(2))
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '$name  ',
                        style: TextStyle(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      TextSpan(text: plainOf(text)),
                    ],
                  ),
                ),
              ),
            TextButton.icon(
              icon: const Icon(Icons.menu_book_outlined),
              label: const Text('Read the introduction'),
              onPressed: () async {
                final picked = await openIntro(context, repository, book);
                if (picked != null && context.mounted) onGo(picked);
              },
            ),
          ],
          TextButton.icon(
            icon: const Icon(Icons.travel_explore_outlined),
            label: const Text('Read the book guide'),
            onPressed: () async {
              final picked = await openGuide(context, repository, book);
              if (picked != null && context.mounted) onGo(picked);
            },
          ),
          TextButton.icon(
            icon: const Icon(Icons.playlist_add),
            label: const Text('Add book to a list'),
            onPressed: () =>
                showAddToList(context, userData, ListItem(book.id), book.name),
          ),
          Wrap(
            children: [
              for (var chapter = 1; chapter <= book.chapters; chapter++)
                TextButton(
                  onPressed: () => onChapter(chapter),
                  child: Text('$chapter'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
