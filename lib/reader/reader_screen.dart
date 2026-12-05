import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_info_screen.dart';
import '../compare/compare_screen.dart';
import '../compare/parallels_screen.dart';
import '../data/bible_repository.dart';
import '../data/user_data.dart';
import '../marks_screen.dart';
import '../plans_screen.dart';
import '../search_screen.dart';
import '../settings.dart';
import '../study/dictionary_screen.dart';
import '../study/living_panel.dart';
import '../ui/backdrop.dart';
import 'book_picker.dart';
import 'display_sheet.dart';
import 'read_aloud.dart';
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
  State<ReaderScreen> createState() => ReaderScreenState();
}

class ReaderScreenState extends State<ReaderScreen> {
  late Passage passage;
  late List<Verse> verses;
  final targetKey = GlobalKey();
  final voice = ReadAloud();

  @override
  void dispose() {
    voice.dispose();
    super.dispose();
  }

  /// Number of the verse whose study panel is unfolded.
  int? unfolded;

  /// The verse being looked at: the unfolded one, or else the first.
  Passage get focus => Passage(
    passage.book,
    passage.chapter,
    unfolded ?? passage.verse ?? verses.first.number.clamp(1, 999),
  );

  @override
  void initState() {
    super.initState();
    _load(widget.settings.lastPassage);
  }

  void _load(Passage next) {
    voice.stop();
    passage = next;
    unfolded = null;
    verses = widget.repository.chapter(next);
    widget.settings.rememberPassage(next);
  }

  /// Shows a passage chosen here or on another tab.
  void open(Passage next) {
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
    if (picked != null && mounted) open(picked);
  }

  @override
  Widget build(BuildContext context) {
    final settings = widget.settings;
    final title =
        '${widget.repository.book(passage.book).name} ${passage.chapter}';
    return Scaffold(
      floatingActionButtonLocation: FloatingActionButtonLocation.endTop,
      floatingActionButton: ListenableBuilder(
        listenable: voice,
        builder: (context, _) => voice.speaking
            ? FloatingActionButton.extended(
                onPressed: voice.stop,
                icon: const Icon(Icons.stop),
                label: const Text('Stop reading'),
              )
            : const SizedBox.shrink(),
      ),
      appBar: AppBar(
        title: TextButton(
          onPressed: _pickPassage,
          child: Text(title, overflow: TextOverflow.ellipsis),
        ),
        actions: [
          IconButton(
            tooltip: 'Search',
            icon: const Icon(Icons.search),
            onPressed: () => _openFrom(
              SearchScreen(
                repository: widget.repository,
                userData: widget.userData,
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
          _menu(),
        ],
      ),
      body: GestureDetector(
        onHorizontalDragEnd: (details) {
          final speed = details.primaryVelocity ?? 0;
          if (speed.abs() < 300) return;
          final next = widget.repository.adjacent(passage, speed < 0 ? 1 : -1);
          if (next != null) open(next);
        },
        child: ListenableBuilder(
          listenable: Listenable.merge([widget.userData, voice]),
          builder: (context, _) => _page(context),
        ),
      ),
    );
  }

  Widget _page(BuildContext context) {
    final settings = widget.settings;
    final marks = widget.userData.chapter(passage);
    // A new key per chapter starts each one at the top and fades it in.
    return TweenAnimationBuilder<double>(
      key: ValueKey('${passage.book}.${passage.chapter}'),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 18 * (1 - t)),
          child: child,
        ),
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.only(
          bottom: MediaQuery.paddingOf(context).bottom + 16,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _heading(context),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final verse in verses)
                    VerseTile(
                      key: verse.number == passage.verse ? targetKey : null,
                      verse: verse,
                      textSize: settings.textSize,
                      showOriginal: settings.showOriginal,
                      highlighted: voice.current == null
                          ? verse.number == passage.verse
                          : identical(verses[voice.current!], verse),
                      mark: marks[verse.number] ?? const Mark(),
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(
                          () => unfolded = unfolded == verse.number
                              ? null
                              : verse.number,
                        );
                      },
                      panel: unfolded == verse.number
                          ? LivingPanel(
                              repository: widget.repository,
                              passage: Passage(
                                passage.book,
                                passage.chapter,
                                verse.number,
                              ),
                              userData: widget.userData,
                              onGo: open,
                            )
                          : null,
                    ),
                ],
              ),
            ),
            _chapterBar(),
          ],
        ),
      ),
    );
  }

  /// The chapter number, set large over a field of moving light.
  Widget _heading(BuildContext context) {
    final theme = Theme.of(context);
    final book = widget.repository.book(passage.book);
    return Backdrop(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    book.section.toUpperCase(),
                    style: theme.textTheme.labelMedium?.copyWith(
                      letterSpacing: 2.4,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(book.date, style: theme.textTheme.bodySmall),
                  const SizedBox(height: 12),
                ],
              ),
            ),
            ExcludeSemantics(
              child: Text(
                '${passage.chapter}',
                style: TextStyle(
                  fontFamily: 'Spectral',
                  fontSize: 96,
                  height: 1,
                  color: theme.colorScheme.primary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _menu() {
    final screens = <String, VoidCallback>{
      'Bookmarks and notes': () => _openFrom(
        MarksScreen(repository: widget.repository, userData: widget.userData),
      ),
      'Compare': () => _openFrom(
        CompareScreen(
          repository: widget.repository,
          first: focus,
          second: widget.repository.reference('1 Enoch 1')!,
        ),
      ),
      'Read aloud': () => voice.start(
        [for (final verse in verses) verse.english],
        from: verses
            .indexWhere((v) => v.number == focus.verse)
            .clamp(0, verses.length - 1),
      ),
      'Same story side by side': () =>
          _openFrom(ParallelsScreen(repository: widget.repository)),
      'Reading plans': () => _openFrom(
        PlansScreen(repository: widget.repository, settings: widget.settings),
      ),
      'Bible dictionary': () =>
          _openFrom(DictionaryScreen(study: widget.repository.study)),
      'About Gecko Bible': () => _openFrom(const AppInfoScreen()),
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
      return IconButton.outlined(
        tooltip: tooltip,
        icon: Icon(icon),
        onPressed: next == null ? null : () => open(next),
      );
    }

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          button(-1, Icons.arrow_back, 'Previous chapter'),
          button(1, Icons.arrow_forward, 'Next chapter'),
        ],
      ),
    );
  }
}
