import 'package:flutter/material.dart';

import '../about_screen.dart';
import '../data/bible_repository.dart';
import '../data/user_data.dart';
import '../guide/guide_screen.dart';
import '../marks_screen.dart';
import '../plans_screen.dart';
import '../search_screen.dart';
import '../settings.dart';
import '../study/dictionary_screen.dart';
import '../study/living_panel.dart';
import 'book_picker.dart';
import 'display_sheet.dart';
import 'verse_tile.dart';

class ReaderScreen extends StatefulWidget {
  const ReaderScreen({
    super.key,
    required this.repository,
    required this.settings,
    required this.userData,
  });

  final BibleRepository repository;
  final Settings settings;
  final UserData userData;

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> {
  late Passage passage;
  late List<Verse> verses;
  final targetKey = GlobalKey();

  /// Number of the verse whose study panel is unfolded.
  int? open;

  @override
  void initState() {
    super.initState();
    _load(widget.settings.lastPassage);
  }

  void _load(Passage next) {
    passage = next;
    open = null;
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
    await _openFrom(BookPicker(books: widget.repository.books));
  }

  /// Shows a screen that may return a passage to read.
  Future<void> _openFrom(Widget screen) async {
    final picked = await Navigator.of(
      context,
    ).push<Passage>(MaterialPageRoute(builder: (_) => screen));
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
            tooltip: 'Search',
            icon: const Icon(Icons.search),
            onPressed: () =>
                _openFrom(SearchScreen(repository: widget.repository)),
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
          _menu(),
        ],
      ),
      // A new key per chapter starts each one at the top.
      body: ListenableBuilder(
        listenable: widget.userData,
        builder: (context, _) {
          final marks = widget.userData.chapter(passage);
          return SingleChildScrollView(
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
                    mark: marks[verse.number] ?? const Mark(),
                    onTap: () => setState(
                      () => open = open == verse.number ? null : verse.number,
                    ),
                    panel: open == verse.number
                        ? LivingPanel(
                            repository: widget.repository,
                            passage: Passage(
                              passage.book,
                              passage.chapter,
                              verse.number,
                            ),
                            userData: widget.userData,
                            onGo: _open,
                          )
                        : null,
                  ),
              ],
            ),
          );
        },
      ),
      bottomNavigationBar: _chapterBar(),
    );
  }

  Widget _menu() {
    final screens = <String, VoidCallback>{
      'Bookmarks and notes': () => _openFrom(
        MarksScreen(repository: widget.repository, userData: widget.userData),
      ),
      'Reading plans': () => _openFrom(
        PlansScreen(repository: widget.repository, settings: widget.settings),
      ),
      'Bible dictionary': () =>
          _openFrom(DictionaryScreen(study: widget.repository.study)),
      'Sources and credits': () => _openFrom(const AboutScreen()),
    };
    return PopupMenuButton<String>(
      tooltip: 'More',
      onSelected: (title) => screens[title]!(),
      itemBuilder: (_) => [
        for (final title in screens.keys)
          PopupMenuItem(value: title, child: Text(title)),
      ],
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
      color: Theme.of(context).colorScheme.surface,
      child: Row(
        children: [
          button(-1, Icons.chevron_left, 'Previous chapter'),
          Expanded(
            child: FilledButton.tonalIcon(
              icon: const Icon(Icons.auto_awesome),
              label: const Text('Guide'),
              onPressed: () =>
                  _openFrom(GuideScreen(repository: widget.repository)),
            ),
          ),
          button(1, Icons.chevron_right, 'Next chapter'),
        ],
      ),
    );
  }
}
