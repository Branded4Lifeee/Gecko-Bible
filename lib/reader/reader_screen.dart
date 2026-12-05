import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../compare/compare_screen.dart';
import '../data/bible_repository.dart';
import '../data/user_data.dart';
import '../marks_screen.dart';
import '../search_screen.dart';
import '../settings.dart';
import '../study/chapter_map.dart';
import '../study/living_panel.dart';
import '../study/name_screen.dart';
import '../tour/tour_target.dart';
import '../ui/backdrop.dart';
import '../voice/player.dart';
import 'book_picker.dart';
import 'display_sheet.dart';
import 'verse_tile.dart';

class ReaderScreen extends StatefulWidget {
  const ReaderScreen({
    super.key,
    required this.repository,
    required this.settings,
    required this.userData,
    required this.player,
    required this.onListen,
  });

  final BibleRepository repository;
  final Settings settings;
  final UserData userData;
  final ReadingPlayer player;

  /// Opens the listening screen, starting at the verse in that place of the
  /// chapter, or carrying on if null.
  final void Function(Passage passage, int? from) onListen;

  @override
  State<ReaderScreen> createState() => ReaderScreenState();
}

class ReaderScreenState extends State<ReaderScreen> {
  late Passage passage;
  late List<Verse> verses;
  late List<GlobalKey> verseKeys;
  late List<ChapterPlace> places;
  final pageKey = GlobalKey();

  /// Numbers of the verses on screen, which the map lights up.
  final inView = ValueNotifier<Set<int>>(const {});

  @override
  void dispose() {
    inView.dispose();
    super.dispose();
  }

  /// Works out which verses are on screen, or takes the unfolded one.
  void _look() {
    if (!mounted || !widget.settings.showMap) return;
    final seen = <int>{};
    final page = pageKey.currentContext?.findRenderObject() as RenderBox?;
    if (unfolded != null) {
      seen.add(unfolded!);
    } else if (page != null && page.attached) {
      final top = page.localToGlobal(Offset.zero).dy;
      // The navigation bar floats over the foot of the page.
      final bottom =
          top + page.size.height - MediaQuery.paddingOf(context).bottom;
      for (var i = 0; i < verses.length; i++) {
        final box =
            verseKeys[i].currentContext?.findRenderObject() as RenderBox?;
        if (box == null || !box.attached) continue;
        final y = box.localToGlobal(Offset.zero).dy;
        if (y < bottom && y + box.size.height > top) seen.add(verses[i].number);
      }
    }
    if (!setEquals(seen, inView.value)) inView.value = seen;
  }

  void _showMap(bool show) => setState(() => widget.settings.showMap = show);

  Future<void> _openName(Name name) =>
      _openFrom(NameScreen(repository: widget.repository, name: name));

  /// Number of the verse whose study panel is unfolded.
  int? unfolded;

  /// The verse being looked at: the unfolded one, or else the first.
  Passage get focus => Passage(
    passage.book,
    passage.chapter,
    unfolded ?? passage.verse ?? verses.first.number.clamp(1, 999),
  );

  /// The first numbered verse, which the tour uses as its example.
  int get _example => max(0, verses.indexWhere((v) => v.label != '0'));

  /// Opens or closes the study material of the example verse, for the tour.
  void showExample(bool open) =>
      setState(() => unfolded = open ? verses[_example].number : null);

  @override
  void initState() {
    super.initState();
    _load(widget.settings.lastPassage);
  }

  void _load(Passage next) {
    passage = next;
    unfolded = null;
    verses = widget.repository.chapter(next);
    verseKeys = [for (final _ in verses) GlobalKey()];
    places = widget.repository.placesIn(next);
    inView.value = const {};
    widget.settings.rememberPassage(next);
  }

  /// Shows a passage chosen here or on another tab.
  void open(Passage next) {
    setState(() => _load(next));
    if (next.verse == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final index = verses.indexWhere((v) => v.number == next.verse);
      final target = index < 0 ? null : verseKeys[index].currentContext;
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
      appBar: AppBar(
        title: TourTarget(
          id: 'book',
          child: TextButton(
            onPressed: _pickPassage,
            child: Text(title, overflow: TextOverflow.ellipsis),
          ),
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
          TourTarget(
            id: 'display',
            child: IconButton(
              tooltip: 'Display settings',
              icon: const Icon(Icons.text_fields),
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                showDragHandle: true,
                builder: (_) => DisplaySheet(settings: settings),
              ),
            ),
          ),
          TourTarget(id: 'more', child: _menu()),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (settings.showMap)
            ChapterMap(
              places: places,
              inView: inView,
              onOpen: _openName,
              onClose: () => _showMap(false),
            ),
          Expanded(
            key: pageKey,
            child: TourTarget(
              id: 'page',
              child: NotificationListener<ScrollNotification>(
                onNotification: (_) {
                  _look();
                  return false;
                },
                child: GestureDetector(
                  onHorizontalDragEnd: (details) {
                    final speed = details.primaryVelocity ?? 0;
                    if (speed.abs() < 300) return;
                    final next = widget.repository.adjacent(
                      passage,
                      speed < 0 ? 1 : -1,
                    );
                    if (next != null) open(next);
                  },
                  child: ListenableBuilder(
                    listenable: Listenable.merge([
                      widget.userData,
                      widget.player,
                    ]),
                    builder: (context, _) => _page(context),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Whether the chapter on screen is the one being read aloud.
  bool get _reading =>
      widget.player.passage?.book == passage.book &&
      widget.player.passage?.chapter == passage.chapter;

  /// Reads aloud from the verse being looked at, or opens what is already
  /// reading this chapter.
  void _listen({bool here = false}) {
    final from = verses
        .indexWhere((v) => v.number == focus.verse)
        .clamp(0, verses.length - 1);
    widget.onListen(passage, _reading && !here ? null : from);
  }

  Widget _page(BuildContext context) {
    final settings = widget.settings;
    // After the text is laid out, see what is on screen.
    WidgetsBinding.instance.addPostFrameCallback((_) => _look());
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
                  for (final (index, verse) in verses.indexed)
                    _marked(
                      index,
                      VerseTile(
                        key: verseKeys[index],
                        verse: verse,
                        textSize: settings.textSize,
                        showOriginal: settings.showOriginal,
                        highlighted: _reading
                            ? index == widget.player.current
                            : verse.number == passage.verse,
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

  /// Names the example verse so that the tour can point at it.
  Widget _marked(int index, Widget tile) =>
      index == _example ? TourTarget(id: 'verse', child: tile) : tile;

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
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 8,
                    children: [
                      ActionChip(
                        avatar: const Icon(Icons.headphones_outlined, size: 16),
                        label: const Text('Listen'),
                        onPressed: _listen,
                      ),
                      if (places.isNotEmpty && !widget.settings.showMap)
                        ActionChip(
                          avatar: const Icon(Icons.map_outlined, size: 16),
                          label: Text(
                            '${places.length} '
                            '${places.length == 1 ? 'place' : 'places'}  ·  map',
                          ),
                          onPressed: () => _showMap(true),
                        ),
                    ],
                  ),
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
        MarksScreen(
          repository: widget.repository,
          userData: widget.userData,
          settings: widget.settings,
        ),
      ),
      'Compare': () => _openFrom(
        CompareScreen(
          repository: widget.repository,
          first: focus,
          second: widget.repository.reference('1 Enoch 1')!,
        ),
      ),
      'Listen': () => _listen(here: unfolded != null),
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
