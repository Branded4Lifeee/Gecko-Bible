import 'package:flutter/material.dart';

import '../data/bible_repository.dart';

/// Lists books by section; choosing a chapter returns it as a [Passage].
class BookPicker extends StatelessWidget {
  const BookPicker({super.key, required this.books});

  final List<Book> books;

  @override
  Widget build(BuildContext context) {
    final sections = {for (final book in books) book.section};
    return DefaultTabController(
      length: sections.length,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Books'),
          bottom: TabBar(
            isScrollable: true,
            tabs: [for (final section in sections) Tab(text: section)],
          ),
        ),
        body: TabBarView(
          children: [
            for (final section in sections)
              ListView(
                children: [
                  for (final book in books.where((b) => b.section == section))
                    _bookTile(context, book),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _bookTile(BuildContext context, Book book) {
    return ExpansionTile(
      title: Text(book.name),
      childrenPadding: const EdgeInsets.all(8),
      children: [
        Wrap(
          children: [
            for (var chapter = 1; chapter <= book.chapters; chapter++)
              TextButton(
                onPressed: () =>
                    Navigator.of(context).pop(Passage(book.id, chapter)),
                child: Text('$chapter'),
              ),
          ],
        ),
      ],
    );
  }
}
