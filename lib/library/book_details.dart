import 'package:flutter/material.dart';

import '../data/bible_repository.dart';
import '../data/user_data.dart';
import '../lists/lists_screen.dart';
import '../reader/book_picker.dart';

/// What to know about a book, and a way in: its name and date, the few lines
/// about it, which traditions hold it, and a button for each chapter.
class BookDetails extends StatelessWidget {
  const BookDetails({
    super.key,
    required this.book,
    required this.userData,
    required this.onChapter,
    this.padding = const EdgeInsets.fromLTRB(20, 0, 20, 24),
  });

  final Book book;
  final UserData userData;

  /// A chapter was chosen.
  final ValueChanged<int> onChapter;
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
