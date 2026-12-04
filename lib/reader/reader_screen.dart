import 'package:flutter/material.dart';

import '../about_screen.dart';
import '../data/bible_repository.dart';
import '../settings.dart';
import '../study/dictionary_screen.dart';
import '../study/verse_sheet.dart';
import 'book_picker.dart';
import 'display_sheet.dart';
import 'verse_tile.dart';

class ReaderScreen extends StatefulWidget {
  const ReaderScreen({
    super.key,
    required this.repository,
    required this.settings,
  });

  final BibleRepository repository;
  final Settings settings;

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> {
  late Passage passage;
  late List<Verse> verses;
  final targetKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _load(widget.settings.lastPassage);
  }

  void _load(Passage next) {
    passage = next;
    verses = widget.repository.chapter(next);
    widget.settings.rememberPassage(next);
  }

  void _open(Passage next) {
    setState(() => _load(next));
    if (next.verse == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = targetKey.currentContext;
      if (target != null) Scrollable.ensureVisible(target);
    });
  }

  Future<void> _pickPassage() async {
    final picked = await Navigator.of(context).push<Passage>(
      MaterialPageRoute(
        builder: (_) => BookPicker(books: widget.repository.books),
      ),
    );
    if (picked != null && mounted) _open(picked);
  }

  Future<void> _study(Verse verse) async {
    final picked = await showModalBottomSheet<Passage>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.7,
        child: VerseSheet(
          repository: widget.repository,
          passage: Passage(passage.book, passage.chapter, verse.number),
        ),
      ),
    );
    if (picked != null && mounted) _open(picked);
  }

  @override
  Widget build(BuildContext context) {
    final settings = widget.settings;
    final title =
        '${widget.repository.book(passage.book).name} ${passage.chapter}';
    return Scaffold(
      appBar: AppBar(
        title: TextButton(
          onPressed: _pickPassage,
          child: Text(title, overflow: TextOverflow.ellipsis),
        ),
        actions: [
          IconButton(
            tooltip: 'Bible dictionary',
            icon: const Icon(Icons.menu_book),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    DictionaryScreen(study: widget.repository.study),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Display settings',
            icon: const Icon(Icons.text_fields),
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              showDragHandle: true,
              builder: (_) => DisplaySheet(settings: settings),
            ),
          ),
          IconButton(
            tooltip: 'Sources and credits',
            icon: const Icon(Icons.info_outline),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const AboutScreen()),
            ),
          ),
        ],
      ),
      // A new key per chapter starts each one at the top.
      body: SingleChildScrollView(
        key: ValueKey('${passage.book}.${passage.chapter}'),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final verse in verses)
              VerseTile(
                key: verse.number == passage.verse ? targetKey : null,
                verse: verse,
                textSize: settings.textSize,
                showOriginal: settings.showOriginal,
                highlighted: verse.number == passage.verse,
                onTap: () => _study(verse),
              ),
          ],
        ),
      ),
      bottomNavigationBar: _chapterBar(),
    );
  }

  Widget _chapterBar() {
    Widget button(int step, IconData icon, String tooltip) {
      final next = widget.repository.adjacent(passage, step);
      return IconButton(
        tooltip: tooltip,
        icon: Icon(icon),
        onPressed: next == null ? null : () => _open(next),
      );
    }

    return BottomAppBar(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          button(-1, Icons.chevron_left, 'Previous chapter'),
          button(1, Icons.chevron_right, 'Next chapter'),
        ],
      ),
    );
  }
}
