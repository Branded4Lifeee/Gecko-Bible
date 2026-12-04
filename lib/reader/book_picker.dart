import 'package:flutter/material.dart';

import '../data/bible_repository.dart';
import '../data/sections.dart';

/// Which books the picker lists.
enum _Filter {
  all('All books'),
  jewish('Jewish', Canon.jewish),
  protestant('Protestant', Canon.protestant),
  catholic('Catholic', Canon.catholic),
  orthodox('Orthodox', Canon.orthodox),
  ethiopian('Ethiopian', Canon.ethiopian),
  outside('Outside these canons');

  const _Filter(this.title, [this.canon]);

  final String title;
  final Canon? canon;

  bool accepts(Book book) => switch (this) {
    all => true,
    outside => book.canons.isEmpty,
    _ => book.inCanon(canon!),
  };
}

/// Lists books by section; choosing a chapter returns it as a [Passage].
class BookPicker extends StatefulWidget {
  const BookPicker({super.key, required this.books});

  final List<Book> books;

  @override
  State<BookPicker> createState() => _BookPickerState();
}

class _BookPickerState extends State<BookPicker> {
  var filter = _Filter.all;

  @override
  Widget build(BuildContext context) {
    final books = widget.books.where(filter.accepts).toList();
    final sections = {for (final book in books) book.section};
    // A new key per filter resets the tabs to match its sections.
    return DefaultTabController(
      key: ValueKey(filter),
      length: sections.length,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Books'),
          actions: [
            PopupMenuButton<_Filter>(
              tooltip: 'Filter by tradition',
              icon: const Icon(Icons.filter_list),
              initialValue: filter,
              onSelected: (value) => setState(() => filter = value),
              itemBuilder: (_) => [
                for (final value in _Filter.values)
                  PopupMenuItem(value: value, child: Text(value.title)),
              ],
            ),
          ],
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
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                    child: Text(
                      sectionNotes[section] ?? '',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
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
      subtitle: Text(book.date, style: Theme.of(context).textTheme.bodySmall),
      childrenPadding: const EdgeInsets.all(8),
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (book.intro.isNotEmpty) Text(book.intro),
        const SizedBox(height: 4),
        Text(acceptance(book), style: Theme.of(context).textTheme.bodySmall),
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

/// Which of the five canons include a book, as a sentence.
String acceptance(Book book) {
  final included = Canon.values.where(book.inCanon);
  return included.isEmpty
      ? 'Not in the Jewish, Protestant, Catholic, Orthodox or Ethiopian canon.'
      : 'In the canon: ${included.map((canon) => canon.title).join(', ')}.';
}
