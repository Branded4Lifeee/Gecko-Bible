import '../together/together.dart';
import '../together/together_sheet.dart';
import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../art/art_block.dart';
import '../art/art_places.dart';
import '../compare/compare_screen.dart';
import '../data/bible_repository.dart';
import '../data/layout.dart';
import '../data/progress.dart';
import '../data/user_data.dart';
import '../lists/lists_screen.dart';
import '../marks_screen.dart';
import '../search_screen.dart';
import '../settings.dart';
import '../study/chapter_map.dart';
import '../study/living_panel.dart';
import '../study/name_screen.dart';
import '../tour/tour_target.dart';
import '../ui/gallery.dart';
import '../voice/player.dart';
import '../voice/voice_sheet.dart';
import 'book_picker.dart';
import 'display_sheet.dart';
import 'omitted_note.dart';
import 'verse_tile.dart';
import '../i18n/i18n.dart';

class ReaderScreen extends StatefulWidget {
  const ReaderScreen({
    super.key,
    required this.repository,
    required this.settings,
    required this.userData,
    required this.player,
    this.onRadio,
    required this.onListen,
    this.visible = true,
  });

  /// Whether the reader is the page being looked at.
  final bool visible;

  final BibleRepository repository;
  final Settings settings;
  final UserData userData;
  final ReadingPlayer player;

  /// Opens the radio; null where it can't be played.
  final VoidCallback? onRadio;

  /// Opens the listening screen, starting at the verse in that place of the
  /// chapter, or carrying on if null.
  final void Function(Passage passage, int? from) onListen;

  @override
  State<ReaderScreen> createState() => ReaderScreenState();
}

class ReaderScreenState extends State<ReaderScreen> {
  /// From this width the study of the tapped verse stays open beside the
  /// chapter, as on a tablet held wide. Narrower, it unfolds under the verse.
  static const twoPanes = 900.0;

  /// The widest the text is set, so that lines stay easy to follow.
  static const _widest = 720.0;

  /// The width the study panel takes beside the text.
  static const _sideWidth = 420.0;

  late Passage passage;
  late List<Verse> verses;

  /// How the verses are set: lines, gaps and footnotes.
  late ChapterSetting layout;

  /// Verses whose footnotes are unfolded, by `Verse.ord`.
  final notesOpen = <int>{};
  late List<GlobalKey> verseKeys;
  late List<ChapterPlace> places;
  final pageKey = GlobalKey();

  /// Numbers of the verses on screen, which the map lights up.
  final inView = ValueNotifier<Set<int>>(const {});

  /// Places to go back to after following links, newest last. The flag says
  /// whether its study panel was open.
  final _trail = <(Passage, bool)>[];

  /// Counts the time spent on a chapter.
  Timer? _dwell;

  /// Whether the chapter has been open long enough to have been read, and
  /// whether its end has come into view.
  var _lingered = false;
  var _atEnd = false;

  @override
  void dispose() {
    together.removeListener(_withFriends);
    _dwell?.cancel();
    inView.dispose();
    _rulerAt.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(ReaderScreen old) {
    super.didUpdateWidget(old);
    if (old.visible != widget.visible) _startDwell();
  }

  /// Whether the chapter can really be seen.
  bool get _watched {
    final state = WidgetsBinding.instance.lifecycleState;
    return mounted &&
        widget.visible &&
        (state == null || state == AppLifecycleState.resumed) &&
        (ModalRoute.of(context)?.isCurrent ?? true);
  }

  /// A few seconds on a chapter make it a place visited; about a quarter of
  /// the time it takes to read, with the end in view, makes it read.
  void _startDwell() {
    _dwell?.cancel();
    _lingered = false;
    if (!widget.visible) return;
    const glance = 5;
    final size = verses.fold(0, (sum, verse) => sum + verse.english.length);
    _dwell = Timer(const Duration(seconds: glance), () {
      if (!_watched) return;
      widget.settings.addRecent(Passage(passage.book, passage.chapter));
      _dwell = Timer(
        Duration(seconds: (size ~/ 60).clamp(glance + 1, 60) - glance),
        () {
          _lingered = true;
          _noteIfRead();
        },
      );
    });
  }

  void _noteIfRead() {
    if (!_lingered || !_atEnd || !widget.settings.autoRead || !_watched) {
      return;
    }
    if (!widget.userData.isRead(passage.book, passage.chapter)) _markRead();
    _lingered = false;
  }

  void _markRead() => markChapterRead(
    widget.repository,
    widget.settings,
    widget.userData,
    passage.book,
    passage.chapter,
  );

  bool _scrolled(ScrollMetrics metrics, int depth) {
    if (depth == 0 && metrics.axis == Axis.vertical) {
      _atEnd = metrics.extentAfter < 120;
      _noteIfRead();
    }
    return false;
  }

  /// The first verse with some of itself on screen.
  int? get _topVerse {
    final page = pageKey.currentContext?.findRenderObject() as RenderBox?;
    if (page == null || !page.attached) return null;
    final top = page.localToGlobal(Offset.zero).dy;
    for (var i = 0; i < verses.length; i++) {
      final box = verseKeys[i].currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.attached) continue;
      if (box.localToGlobal(Offset.zero).dy + box.size.height > top + 8) {
        return i == 0 ? null : verses[i].number;
      }
    }
    return null;
  }

  /// Goes where a link points, remembering the way back.
  void follow(Passage next) {
    _trail.add((
      Passage(passage.book, passage.chapter, unfolded ?? _topVerse),
      unfolded != null,
    ));
    if (_trail.length > 20) _trail.removeAt(0);
    open(next);
  }

  /// Returns to where the last link was followed from. False if there is
  /// nowhere to return to.
  bool back() {
    if (_trail.isEmpty) return false;
    final (place, studying) = _trail.removeLast();
    open(place);
    if (studying) setState(() => unfolded = place.verse);
    return true;
  }

  /// Shows a passage chosen afresh, so there is no way back from it.
  void jump(Passage next) {
    _trail.clear();
    open(next);
  }

  /// Works out which verses are on screen, or takes the unfolded one.
  void _look() {
    if (!mounted || !widget.settings.showMap || _focus) return;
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

  /// Whether only the words are shown; see [Settings.focusReading].
  bool get _focus => widget.settings.focusReading;

  void _showMap(bool show) => setState(() => widget.settings.showMap = show);

  Future<void> _openName(Name name) =>
      _openFrom(NameScreen(repository: widget.repository, name: name));

  /// Engravings of this chapter, each by the place in [verses] it goes above.
  Map<int, List<PlacedArt>> _art() {
    final found = <int, List<PlacedArt>>{};
    if (!widget.settings.showArt || _focus) return found;
    for (final each in artIn(
      widget.repository,
      passage.book,
      passage.chapter,
    )) {
      final at = verses.indexWhere((v) => v.number >= each.from);
      if (at >= 0) found.putIfAbsent(at, () => []).add(each);
    }
    return found;
  }

  /// Number of the verse whose study panel is unfolded.
  int? unfolded;

  /// The verses lit for the word chosen in the panel of [unfolded], with the
  /// chapter and verse they were found for.
  ((int, int, int?), Set<int>)? _lit;

  void _light(Set<int> verses) => setState(
    () => _lit = ((passage.book, passage.chapter, unfolded), verses),
  );

  /// Where the reading ruler is, from the top of the page; null until the
  /// page is touched.
  final _rulerAt = ValueNotifier<double?>(null);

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
    together.addListener(_withFriends);
  }

  /// The last chapter a friend turned to that this page followed.
  int _followed = 0;

  /// Friends came, went or highlighted: show it, and turn the page with them.
  void _withFriends() {
    if (!mounted) return;
    final m = together.moved;
    if (m != null && together.moves != _followed && together.follow) {
      _followed = together.moves;
      if (m.$1 != passage.book || m.$2 != passage.chapter) {
        open(Passage(m.$1, m.$2));
        return;
      }
    }
    setState(() {});
  }

  void _openTogether() => showTogether(
    context,
    repository: widget.repository,
    settings: widget.settings,
    at: passage,
    onGo: jump,
  );

  /// Who is reading along, above the chapter; tap for more.
  Widget _togetherBar(BuildContext context) {
    final theme = Theme.of(context);
    final friends = together.friends;
    final here = together.here(passage.book, passage.chapter);
    String name(Friend f) => f.name.trim().isEmpty
        ? fill(t('Friend {n}'), {'n': friends.indexOf(f) + 1})
        : f.name;
    final text = together.status != RoomStatus.on
        ? '${t('Reading together')} · ${t('Connecting…')}'
        : friends.isEmpty
        ? '${t('Reading together')} · ${t('Waiting for your friend')}'
        : here.isNotEmpty
        ? fill(t('Reading together with {names}'), {
            'names': here.map(name).join(', '),
          })
        : fill(t('{name} is reading {place}'), {
            'name': name(friends.first),
            'place':
                '${widget.repository.book(friends.first.presence.book).name} '
                '${friends.first.presence.chapter}',
          });
    return Material(
      color: theme.colorScheme.primaryContainer,
      child: InkWell(
        onTap: _openTogether,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              Icon(
                Icons.people_outline,
                size: 18,
                color: theme.colorScheme.onPrimaryContainer,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  text,
                  style: TextStyle(color: theme.colorScheme.onPrimaryContainer),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _load(Passage next) {
    passage = next;
    unfolded = null;
    verses = widget.repository.chapter(next);
    layout = widget.repository.setting(next);
    notesOpen.clear();
    verseKeys = [for (final _ in verses) GlobalKey()];
    places = widget.repository.placesIn(next);
    inView.value = const {};
    _atEnd = false;
    widget.settings.rememberPassage(next);
    _startDwell();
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
    await _openFrom(BookPicker(books: widget.repository.books), jump);
  }

  /// Shows a screen that may return a passage to read.
  Future<void> _openFrom(Widget screen, [ValueChanged<Passage>? go]) async {
    final picked = await Navigator.of(
      context,
    ).push<Passage>(MaterialPageRoute(builder: (_) => screen));
    if (picked != null && mounted) (go ?? follow)(picked);
  }

  @override
  Widget build(BuildContext context) {
    final settings = widget.settings;
    final title =
        '${widget.repository.book(passage.book).name} ${passage.chapter}';
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 8,
        title: TourTarget(
          id: 'book',
          child: TextButton(
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.onSurface,
            ),
            onPressed: _pickPassage,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    title,
                    overflow: TextOverflow.ellipsis,
                    style: galleryTitle(context, 20),
                  ),
                ),
                const Icon(Icons.arrow_drop_down),
              ],
            ),
          ),
        ),
        actions: [
          TourTarget(
            id: 'listen',
            child: IconButton(
              tooltip: t('Listen'),
              icon: const Icon(Icons.headphones_outlined),
              onPressed: _sounds,
            ),
          ),
          IconButton(
            tooltip: t('Search'),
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
              tooltip: t('Display settings'),
              icon: const Icon(Icons.text_fields),
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                showDragHandle: true,
                builder: (_) => DisplaySheet(
                  settings: settings,
                  translations: widget.repository.translations,
                ),
              ),
            ),
          ),
          TourTarget(id: 'more', child: _menu()),
        ],
      ),
      body: together.inRoom
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _togetherBar(context),
                Expanded(child: _arranged(context)),
              ],
            )
          : _arranged(context),
    );
  }

  /// The chapter, with the study of a verse beside it where there is room.
  Widget _arranged(BuildContext context) {
    final chapter = _chapter(context);
    if (MediaQuery.sizeOf(context).width < twoPanes) return chapter;
    final scheme = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: chapter),
        VerticalDivider(width: 1, color: scheme.outlineVariant),
        SizedBox(
          width: _sideWidth,
          child: ColoredBox(
            color: scheme.surfaceContainerLowest,
            child: _side(context),
          ),
        ),
      ],
    );
  }

  /// The study of the verse that was tapped, or a word on how to open it.
  Widget _side(BuildContext context) {
    final theme = Theme.of(context);
    final number = unfolded;
    if (number == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.touch_app_outlined,
                size: 40,
                color: theme.colorScheme.outline,
              ),
              const SizedBox(height: 12),
              Text(
                t('Tap a verse'),
                style: theme.textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                t(
                  'Its words, notes, links and commentary open here, beside the chapter.',
                ),
                textAlign: TextAlign.center,
                style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      );
    }
    final book = widget.repository.book(passage.book).name;
    return ListView(
      key: const ValueKey('study-pane'),
      padding: EdgeInsets.fromLTRB(
        12,
        12,
        12,
        MediaQuery.paddingOf(context).bottom + 16,
      ),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 4),
          child: Text(
            '$book ${passage.chapter}:$number',
            style: galleryTitle(context, 20),
          ),
        ),
        // The same panel as under a verse, kept as the reader moves between
        // verses so that the chosen layer stays.
        ListenableBuilder(
          listenable: widget.userData,
          builder: (context, _) => LivingPanel(
            repository: widget.repository,
            passage: Passage(passage.book, passage.chapter, number),
            userData: widget.userData,
            onGo: follow,
            onLight: _light,
          ),
        ),
      ],
    );
  }

  Widget _chapter(BuildContext context) {
    final settings = widget.settings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (settings.showMap && !_focus)
          ChapterMap(
            places: places,
            inView: inView,
            onOpen: _openName,
            onClose: () => _showMap(false),
          ),
        if (_trail.isNotEmpty) _wayBack(),
        Expanded(
          key: pageKey,
          child: TourTarget(
            id: 'page',
            // The first reports the size of a page, the second its scrolling.
            child: NotificationListener<ScrollMetricsNotification>(
              onNotification: (n) => _scrolled(n.metrics, n.depth),
              child: NotificationListener<ScrollNotification>(
                onNotification: (n) {
                  _look();
                  return _scrolled(n.metrics, n.depth);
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
        ),
      ],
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

  /// Everything to do with hearing: this chapter, who reads it and the radio.
  Future<void> _sounds() async {
    final radio = widget.onRadio;
    final chosen = await showModalBottomSheet<VoidCallback>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (sheet) {
        Widget row(
          IconData icon,
          String title,
          String under,
          VoidCallback go,
        ) => ListTile(
          leading: Icon(icon),
          title: Text(title),
          subtitle: Text(under),
          onTap: () => Navigator.of(sheet).pop(go),
        );
        return SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              row(
                Icons.play_arrow_rounded,
                t('Hear this chapter'),
                unfolded == null
                    ? t('Read aloud, lit up as it goes')
                    : fill(t('From verse {n}'), {'n': unfolded!}),
                () => _listen(here: unfolded != null),
              ),
              row(
                Icons.record_voice_over_outlined,
                t('Who reads'),
                t('Voices of people, computer voices or the phone'),
                () => showVoiceSheet(context, widget.player),
              ),
              if (radio != null)
                row(
                  Icons.radio,
                  t('Christian radio'),
                  t('Stations to have on while you read'),
                  radio,
                ),
            ],
          ),
        );
      },
    );
    if (mounted) chosen?.call();
  }

  Widget _page(BuildContext context) {
    final settings = widget.settings;
    final art = _art();
    final sideBySide = MediaQuery.sizeOf(context).width >= twoPanes;
    // After the text is laid out, see what is on screen.
    WidgetsBinding.instance.addPostFrameCallback((_) => _look());
    final marks = widget.userData.chapter(passage);
    // Reading with a friend: say where this page is and what is highlighted,
    // and show what friends on the same chapter highlighted.
    together.share(passage.book, passage.chapter, unfolded, {
      for (final e in marks.entries)
        if (e.value.highlight case final h? when h >= 0 && h <= 3) e.key: h,
    });
    final friendMarks = <int, List<(String, int)>>{};
    if (together.inRoom) {
      for (final f in together.here(passage.book, passage.chapter)) {
        for (final e in f.presence.marks.entries) {
          friendMarks.putIfAbsent(e.key, () => []).add((f.initial, e.value));
        }
      }
    }
    final numberChars = verses.fold(
      2,
      (most, verse) => verse.label.length > most ? verse.label.length : most,
    );
    final beside =
        !_focus && widget.repository.translations.contains(settings.beside)
        ? settings.beside
        : null;
    final other = beside == null
        ? const <int, String>{}
        : widget.repository.translated(beside, passage);
    // Where the main text skips a verse number, a note goes after the verse
    // before it.
    final skipped = <int, List<int>>{};
    for (final number in widget.repository.omittedIn(
      passage.book,
      passage.chapter,
    )) {
      final after = verses.lastIndexWhere((verse) => verse.number < number);
      if (after >= 0) skipped.putIfAbsent(after, () => []).add(number);
    }
    // The word chosen in the open panel, lit where else this chapter uses it.
    final lit =
        _lit != null && _lit!.$1 == (passage.book, passage.chapter, unfolded)
        ? _lit!.$2
        : const <int>{};
    final ruler = settings.readingRuler;
    // A new key per chapter starts each one at the top and fades it in.
    final page = TweenAnimationBuilder<double>(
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
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _widest),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _heading(context),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (index, verse) in verses.indexed) ...[
                        for (final placed in art[index] ?? const <PlacedArt>[])
                          ArtBlock(
                            repository: widget.repository,
                            art: placed.art,
                            onGo: follow,
                            // The map takes the room a large picture would.
                            compact: settings.showMap && !_focus,
                          ),
                        _marked(
                          index,
                          VerseTile(
                            key: verseKeys[index],
                            verse: verse,
                            textSize: settings.textSize,
                            lit: lit.contains(verse.number),
                            showOriginal: settings.showOriginal && !_focus,
                            highlighted: _reading
                                ? index == widget.player.current
                                : verse.number == passage.verse ||
                                      (sideBySide && verse.number == unfolded),
                            mark: marks[verse.number] ?? const Mark(),
                            friendMarks: friendMarks[verse.number] ?? const [],
                            beside: other[verse.number],
                            besideName: beside?.short ?? '',
                            setting: layout.of(verse.ord),
                            inLines: layout.inLines,
                            numberChars: numberChars,
                            showNotes: settings.showNotes && !_focus,
                            notesOpen: notesOpen.contains(verse.ord),
                            onNotes: () => setState(
                              () => notesOpen.contains(verse.ord)
                                  ? notesOpen.remove(verse.ord)
                                  : notesOpen.add(verse.ord),
                            ),
                            onTap: () {
                              HapticFeedback.selectionClick();
                              setState(
                                () => unfolded = unfolded == verse.number
                                    ? null
                                    : verse.number,
                              );
                            },
                            panel: unfolded == verse.number && !sideBySide
                                ? LivingPanel(
                                    repository: widget.repository,
                                    passage: Passage(
                                      passage.book,
                                      passage.chapter,
                                      verse.number,
                                    ),
                                    userData: widget.userData,
                                    onGo: follow,
                                    onLight: _light,
                                  )
                                : null,
                          ),
                        ),
                        for (final number
                            in _focus
                                ? const <int>[]
                                : skipped[index] ?? const <int>[])
                          OmittedNote(
                            key: ValueKey('skipped.$number'),
                            number: number,
                            found: widget.repository.omittedText(
                              Passage(passage.book, passage.chapter, number),
                            ),
                            textSize: settings.textSize,
                          ),
                      ],
                    ],
                  ),
                ),
                _chapterBar(),
              ],
            ),
          ),
        ),
      ),
    );
    if (!ruler) return page;
    final band = settings.textSize * 1.55 * settings.lineSpacing + 10;
    final shade = Theme.of(context).colorScheme.surface.withValues(alpha: 0.72);
    return Listener(
      onPointerDown: (event) => _rulerAt.value = event.localPosition.dy,
      onPointerMove: (event) => _rulerAt.value = event.localPosition.dy,
      child: Stack(
        children: [
          page,
          Positioned.fill(
            child: IgnorePointer(
              child: ValueListenableBuilder<double?>(
                valueListenable: _rulerAt,
                builder: (context, at, _) => at == null
                    ? const SizedBox.shrink()
                    : CustomPaint(
                        key: const ValueKey('reading-ruler'),
                        painter: _RulerPainter(at, band, shade),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _wayBack() {
    final (place, _) = _trail.last;
    final verse = place.verse == null ? '' : ':${place.verse}';
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
      child: Align(
        alignment: Alignment.centerLeft,
        child: InputChip(
          avatar: const Icon(Icons.arrow_back, size: 16),
          label: Text(
            fill(t('Back to {place}'), {
              'place':
                  '${widget.repository.book(place.book).name} '
                  '${place.chapter}$verse',
            }),
          ),
          onPressed: back,
          deleteButtonTooltipMessage: t('Stay here'),
          onDeleted: () => setState(_trail.clear),
        ),
      ),
    );
  }

  /// Names the example verse so that the tour can point at it.
  Widget _marked(int index, Widget tile) =>
      index == _example ? TourTarget(id: 'verse', child: tile) : tile;

  /// The head of a chapter: where it belongs, and its number set large.
  Widget _heading(BuildContext context) {
    final theme = Theme.of(context);
    final book = widget.repository.book(passage.book);
    final quiet = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(book.section, style: theme.textTheme.titleLarge),
                const SizedBox(height: 2),
                Text(book.date, style: quiet),
                if (places.isNotEmpty && !widget.settings.showMap && !_focus)
                  TextButton.icon(
                    style: TextButton.styleFrom(padding: EdgeInsets.zero),
                    icon: const Icon(Icons.map_outlined, size: 18),
                    label: Text(
                      places.length == 1
                          ? t('1 place on the map')
                          : fill(t('{n} places on the map'), {
                              'n': places.length,
                            }),
                    ),
                    onPressed: () => _showMap(true),
                  ),
                const SizedBox(height: 8),
              ],
            ),
          ),
          ExcludeSemantics(
            child: Text(
              '${passage.chapter}',
              style: TextStyle(
                fontFamily: 'Spectral',
                fontSize: 88,
                height: 1,
                color: theme.colorScheme.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _menu() {
    final screens = <String, VoidCallback>{
      t('With a friend'): _openTogether,
      t('Notes and highlights'): () => _openFrom(
        MarksScreen(
          repository: widget.repository,
          userData: widget.userData,
          settings: widget.settings,
        ),
      ),
      t('Compare'): () => _openFrom(
        CompareScreen(
          repository: widget.repository,
          first: focus,
          second: widget.repository.reference('1 Enoch 1')!,
        ),
      ),
      t('Add chapter to a list'): () => showAddToList(
        context,
        widget.userData,
        ListItem(passage.book, passage.chapter),
        '${widget.repository.book(passage.book).name} ${passage.chapter}',
      ),
    };
    return PopupMenuButton<String>(
      tooltip: t('More'),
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

    final read = widget.userData.isRead(passage.book, passage.chapter);
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          button(-1, Icons.arrow_back, t('Previous chapter')),
          Flexible(
            child: TextButton.icon(
              icon: Icon(read ? Icons.check_circle : Icons.circle_outlined),
              label: Text(
                read ? t('chapter|Read') : t('Mark as read'),
                overflow: TextOverflow.ellipsis,
              ),
              onPressed: () => read
                  ? widget.userData.markUnread(passage.book, passage.chapter)
                  : _markRead(),
            ),
          ),
          button(1, Icons.arrow_forward, t('Next chapter')),
        ],
      ),
    );
  }
}

/// Dims the page above and below a band [band] high centred on [at].
class _RulerPainter extends CustomPainter {
  const _RulerPainter(this.at, this.band, this.shade);

  final double at;
  final double band;
  final Color shade;

  @override
  void paint(Canvas canvas, Size size) {
    final top = (at - band / 2).clamp(0.0, size.height);
    final bottom = (at + band / 2).clamp(0.0, size.height);
    final paint = Paint()..color = shade;
    canvas.drawRect(Rect.fromLTRB(0, 0, size.width, top), paint);
    canvas.drawRect(Rect.fromLTRB(0, bottom, size.width, size.height), paint);
  }

  @override
  bool shouldRepaint(_RulerPainter old) =>
      old.at != at || old.band != band || old.shade != shade;
}
