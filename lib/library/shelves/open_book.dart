/// A book opened to its first page, and the pages after it.
library;

import 'package:flutter/material.dart';

import '../../data/bible_repository.dart';
import 'page.dart';

/// The pages of one book, set out as they are asked for: a chapter at a time,
/// each as many pages as it takes.
class PageBook {
  PageBook(this.repository, this.book, {required this.height});

  final BibleRepository repository;
  final Book book;

  /// How tall a page is, in the units that [pageWidth] is wide.
  final double height;

  final List<BookPage> _pages = [];
  int _next = 1;

  /// Whether there is a page [index] pages in.
  bool has(int index) {
    _extend(index);
    return index < _pages.length;
  }

  BookPage operator [](int index) {
    _extend(index);
    return _pages[index];
  }

  /// Whether more pages follow the one at [index].
  bool last(int index) {
    _extend(index + 1);
    return index + 1 >= _pages.length;
  }

  void _extend(int index) {
    while (_pages.length <= index && _next <= book.chapters) {
      final verses = repository.chapter(Passage(book.id, _next));
      if (verses.isNotEmpty) {
        _pages.addAll(pagesOf(book, _next, verses, height: height));
      }
      _next++;
    }
  }
}

/// The pages, to swipe through. "Read from here" leads to the reader at the
/// page that is showing.
class OpenBook extends StatefulWidget {
  const OpenBook({
    super.key,
    required this.pages,
    required this.top,
    required this.bottom,
    required this.onClose,
    required this.onRead,
    this.still = false,
  });

  final PageBook pages;

  /// How much room to leave above and below the page, for the controls.
  final double top;
  final double bottom;
  final VoidCallback onClose;
  final ValueChanged<Passage> onRead;
  final bool still;

  @override
  State<OpenBook> createState() => _OpenBookState();
}

class _OpenBookState extends State<OpenBook> {
  final _controller = PageController();
  int _index = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pages = widget.pages;
    final safe = MediaQuery.paddingOf(context);
    return ColoredBox(
      color: const Color(0xff020309),
      child: Stack(
        fit: StackFit.expand,
        children: [
          PageView.builder(
            controller: _controller,
            onPageChanged: (i) => setState(() => _index = i),
            itemBuilder: (context, i) => pages.has(i)
                ? Padding(
                    padding: EdgeInsets.fromLTRB(
                      14,
                      widget.top,
                      14,
                      widget.bottom,
                    ),
                    child: LightPage(
                      key: ValueKey(i),
                      page: pages[i],
                      still: widget.still,
                      hintText: pages.last(i)
                          ? 'The end of ${pages.book.name}'
                          : 'Swipe to turn the page',
                    ),
                  )
                : null,
          ),
          Positioned(
            top: safe.top + 4,
            left: 4,
            child: IconButton(
              tooltip: 'Close the book',
              icon: const Icon(Icons.close),
              onPressed: widget.onClose,
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: safe.bottom + 14,
            child: Center(
              child: FilledButton.icon(
                icon: const Icon(Icons.menu_book),
                label: const Text('Read from here'),
                onPressed: () => widget.onRead(pages[_index].passage),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
