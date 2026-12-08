import 'package:flutter/material.dart';

import '../data/bible_repository.dart';
import '../ui/gallery.dart';
import 'book_guide_screen.dart';

/// Every book with its guide: type to narrow the list, tap a book to read
/// about it. Pops with a [Passage] when one is chosen from a guide.
class BookGuidesScreen extends StatefulWidget {
  const BookGuidesScreen({super.key, required this.repository});

  final BibleRepository repository;

  @override
  State<BookGuidesScreen> createState() => _BookGuidesScreenState();
}

class _BookGuidesScreenState extends State<BookGuidesScreen> {
  String query = '';

  bool _matches(Book book) {
    final needle = query.trim().toLowerCase();
    if (needle.isEmpty) return true;
    return book.name.toLowerCase().contains(needle) ||
        book.section.toLowerCase().contains(needle) ||
        book.intro.toLowerCase().contains(needle);
  }

  Future<void> _open(Book book) async {
    final picked = await openGuide(context, widget.repository, book);
    if (picked != null && mounted) Navigator.of(context).pop(picked);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final shown = widget.repository.books.where(_matches).toList();
    final sections = <String>[];
    for (final book in shown) {
      if (!sections.contains(book.section)) sections.add(book.section);
    }
    return GalleryScaffold(
      title: 'Book guides',
      art: heroArt(31),
      body: SingleChildScrollView(
        padding: EdgeInsets.only(
          bottom: MediaQuery.paddingOf(context).bottom + 20,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: TextField(
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Search the books',
                ),
                onChanged: (value) => setState(() => query = value),
              ),
            ),
            if (shown.isEmpty)
              const Padding(
                padding: EdgeInsets.all(20),
                child: Text('No book matches that.'),
              ),
            for (final section in sections) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 6),
                child: Semantics(
                  header: true,
                  child: Text(
                    section,
                    style: TextStyle(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              for (final (index, book)
                  in shown.where((b) => b.section == section).indexed)
                GalleryRow(
                  title: book.name,
                  under: book.intro.isEmpty ? book.date : book.intro,
                  line: index > 0,
                  onTap: () => _open(book),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
