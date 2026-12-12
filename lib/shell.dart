import 'together/together.dart';
import 'share/share_links.dart';
import 'study/studies_screen.dart';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'data/bible_repository.dart';
import 'data/progress.dart';
import 'data/region.dart';
import 'app_info_screen.dart';
import 'data/user_data.dart';
import 'device/device.dart';
import 'device/note_lock.dart';
import 'home_widgets/home_widgets.dart';
import 'explore/explore_screen.dart';
import 'mine/mine_screen.dart';
import 'offline/downloads.dart';
import 'offline/offline_screen.dart';
import 'radio/directory.dart';
import 'radio/klove.dart';
import 'radio/radio_bar.dart';
import 'radio/radio_player.dart';
import 'radio/radio_screen.dart';
import 'reader/reader_screen.dart';
import 'search_screen.dart';
import 'settings.dart';
import 'stories/picture_store.dart';
import 'study/sermons_screen.dart' show findRefs;
import 'stories/stories_screen.dart';
import 'stories/story_data.dart';
import 'memory/memory_screen.dart';
import 'sync/sync_service.dart';
import 'today/today_screen.dart';
import 'tour/tour_overlay.dart';
import 'tour/tour_steps.dart';
import 'tour/tour_target.dart';
import 'ui/gallery_nav.dart';
import 'update/update_views.dart';
import 'update/updates.dart';
import 'voice/audio.dart';
import 'voice/car.dart';
import 'voice/listen_screen.dart';
import 'voice/mini_player.dart';
import 'voice/player.dart';
import 'voice/speech.dart';
import 'voice/voice_store.dart';

/// The places of the app, keeping the reader as it was left.
class Shell extends StatefulWidget {
  const Shell({
    super.key,
    required this.repository,
    required this.settings,
    required this.userData,
    this.updates,
    this.homeWidgets,
    this.speech,
    this.voiceStore,
    this.audio,
    this.pictureStore,
    this.radioDirectory,
    this.webPage,
    this.sync,
    this.showTour = false,
  });

  final BibleRepository repository;
  final Settings settings;
  final UserData userData;
  final Updates? updates;
  final HomeWidgets? homeWidgets;

  /// The phone's voice, unless a test stands in for it.
  final Speech? speech;

  /// Null where no voices can be downloaded and played.
  final VoiceStore? voiceStore;
  final AudioOut? audio;

  /// Null where no pictures can be downloaded.
  final PictureStore? pictureStore;

  /// Radio Browser, unless a test stands in for it.
  final RadioDirectory? radioDirectory;

  /// The phone's web view, unless a test stands in for it.
  final WebPage Function(Uri address)? webPage;

  /// Sync between devices, unless a test stands in for it.
  final Sync? sync;

  /// Whether to walk a newcomer through the app.
  final bool showTour;

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with WidgetsBindingObserver {
  static const _today = 0;
  static const _reader = 1;
  static const _explore = 2;
  static const _mine = 3;

  final reader = GlobalKey<ReaderScreenState>();
  var tab = _today;

  late final speech = widget.speech ?? PhoneSpeech();

  /// Sync between devices; it does nothing until it is turned on.
  late final sync =
      widget.sync ?? Sync(userData: widget.userData, settings: widget.settings);

  /// Reading aloud carries on wherever the reader goes in the app.
  late final player = ReadingPlayer(
    repository: widget.repository,
    settings: widget.settings,
    speech: speech,
    store: widget.voiceStore,
    audio: widget.audio,
  )..onFinished = _finished;

  /// Radio carries on like reading aloud does; null where nothing can play it.
  late final radio = switch (widget.audio) {
    final audio? => RadioPlayer(
      audio: audio,
      settings: widget.settings,
      directory:
          widget.radioDirectory ??
          RadioDirectory(agent: 'Branded4Life/$appVersion'),
      blocked: () => widget.repository.inUk,
      beforePlay: player.stop,
    ),
    null => null,
  };

  /// What is being downloaded, which carries on from page to page.
  late final downloads = Downloads(
    pictures: widget.pictureStore,
    voices: widget.voiceStore,
  );

  /// K-LOVE plays in its own page, which is kept while the app is used.
  late final klove = KLove(open: widget.webPage);

  /// Only one thing is heard at a time: reading aloud ends the others, and so
  /// does a station.
  void _readingChanged() {
    if (!player.active) return;
    radio?.yieldToReading();
    klove.close();
  }

  void _radioChanged() {
    if (radio?.playing ?? false) klove.close();
  }

  void _kloveChanged() => setState(() {});

  void _openKLove() {
    if (widget.repository.inUk) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
    player.stop();
    radio?.stop();
    klove.show();
  }

  Future<void> _openRadio() async {
    final radio = this.radio;
    if (radio == null) return;
    await Navigator.of(
      context,
    ).push<void>(MaterialPageRoute(builder: (_) => _radioScreen(radio)));
  }

  /// Ends whatever is playing, so that something else can be heard.
  void _quiet() {
    player.stop();
    radio?.stop();
    klove.close();
  }

  Widget _storyBook(StoryBook book, Stories stories) => StoryBookScreen(
    repository: widget.repository,
    book: book,
    stories: stories,
    store: widget.pictureStore,
    speech: speech,
    voice: player.phoneVoice,
    beforeSpeaking: _quiet,
  );

  Widget _radioScreen(RadioPlayer radio) => RadioScreen(
    radio: radio,
    settings: widget.settings,
    repository: widget.repository,
    onKLove: _openKLove,
  );

  /// A chapter heard to its end counts as read.
  void _finished(Passage passage) {
    if (!widget.settings.autoRead) return;
    markChapterRead(
      widget.repository,
      widget.settings,
      widget.userData,
      passage.book,
      passage.chapter,
    );
  }

  final _targets = TourRegistry();
  late final _steps = tourSteps(
    widgets: widget.homeWidgets != null,
    radio: radio != null && !widget.repository.inUk,
    downloads: widget.pictureStore != null || widget.voiceStore != null,
  );

  /// The step of the tour being shown; null when there is no tour.
  int? _tour;

  @override
  void initState() {
    super.initState();
    if (widget.showTour && !widget.settings.tourSeen) _tour = 0;
    WidgetsBinding.instance.addObserver(this);
    widget.settings.addListener(_syncWidgets);
    widget.userData.addListener(_syncWidgets);
    player.addListener(_readingChanged);
    radio?.addListener(_radioChanged);
    klove.addListener(_kloveChanged);
    widget.audio?.onCar = _fromCar;
    // After the first frame, so that opening the app never waits for these.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.homeWidgets?.listen(_openFromWidget);
      _takeFromWidgets();
      _keepReminder();
      _sendCar();
      _lookForUpdate();
      sync.start();
    });
  }

  /// Sets the saved reminder again, in case the phone has dropped it.
  Future<void> _keepReminder() async {
    if (!mounted) return;
    try {
      await DeviceScope.of(
        context,
      )?.setReminder(widget.settings.reminderMinutes);
    } catch (_) {
      // The app works without it.
    }
  }

  @override
  void dispose() {
    widget.settings.removeListener(_syncWidgets);
    widget.userData.removeListener(_syncWidgets);
    WidgetsBinding.instance.removeObserver(this);
    player.removeListener(_readingChanged);
    klove.removeListener(_kloveChanged);
    klove.close();
    klove.dispose();
    radio?.dispose();
    player.dispose();
    if (widget.sync == null) sync.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _lookAround();
      _lookForUpdate();
      _takeFromWidgets();
      sync.resumed();
    } else if (state != AppLifecycleState.detached) {
      // The place in the reader changes quietly, so hand it over on leaving.
      _syncWidgets();
      if (state == AppLifecycleState.paused ||
          state == AppLifecycleState.hidden) {
        NoteLock.close();
      }
    }
  }

  /// The phone may have crossed a border since the app was last in front.
  Future<void> _lookAround() async {
    final device = DeviceScope.of(context);
    if (device == null) return;
    final inUk = await phoneSeemsInUk(device);
    if (!mounted || inUk == widget.repository.inUk) return;
    setState(() => widget.repository.inUk = inUk);
    if (!inUk) return;
    await klove.close();
    await radio?.stop();
  }

  void _syncWidgets() {
    widget.homeWidgets?.sync();
    _sendCar();
  }

  /// Android Auto's list, sent only when it changes.
  late final _car = switch (widget.audio) {
    final audio? => CarMenu(audio),
    null => null,
  };

  void _sendCar() => _car?.send(
    carItems(
      widget.repository,
      widget.settings,
      radio: radio != null && !widget.repository.inUk,
    ),
  );

  /// Plays what was chosen in the car.
  void _fromCar(String id) => playFromCar(
    id,
    repository: widget.repository,
    settings: widget.settings,
    player: player,
    radio: widget.repository.inUk ? null : radio,
  );

  /// Records days ticked on a widget, then brings the widgets up to date.
  Future<void> _takeFromWidgets() async {
    await widget.homeWidgets?.collectTicks();
    _syncWidgets();
  }

  /// Brings the app to where a step of the tour happens.
  void _enterStep(int index) {
    final step = _steps[index];
    _quiet();
    if (step.tab != tab) _show(step.tab);
    if (step.verseOpen case final open?) reader.currentState!.showExample(open);
    setState(() => _tour = index);
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollTo(step.target));
  }

  /// Scrolls the part a step points at to where it can be seen, with room
  /// beside it for the words.
  void _scrollTo(String? id) {
    if (!mounted || id == null) return;
    final target = _targets[id];
    final box = target?.findRenderObject();
    if (target == null || box is! RenderBox || !box.hasSize) return;
    final top = box.localToGlobal(Offset.zero).dy;
    final end = top + box.size.height;
    final screen = MediaQuery.sizeOf(context).height;
    final seen = top >= 80 && end <= screen - 100;
    if (seen && max(top, screen - end) >= 340) return;
    Scrollable.ensureVisible(
      target,
      alignment: 0.12,
      duration: const Duration(milliseconds: 250),
    );
  }

  /// [seen] is false when something else took over, so it is offered again.
  void _endTour({bool seen = true}) {
    if (_tour == null) return;
    if (seen) widget.settings.tourSeen = true;
    setState(() => _tour = null);
  }

  void _back() {
    if (klove.shown) {
      klove.back();
      return;
    }
    if (_tour case final index?) {
      index == 0 ? _endTour() : _enterStep(index - 1);
      return;
    }
    if (tab == _reader && reader.currentState!.back()) return;
    final from = tab == _reader ? _cameFrom : null;
    _cameFrom = null;
    _show(from ?? _today);
  }

  void _openFromWidget(WidgetTarget target) {
    if (!mounted) return;
    _endTour(seen: false);
    klove.hide();
    Navigator.of(context).popUntil((route) => route.isFirst);
    switch (target.open) {
      case WidgetOpen.passage:
        _read(target.passage!);
      case WidgetOpen.resume:
        _show(_reader);
      case WidgetOpen.today:
        _show(_today);
      case WidgetOpen.memory:
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => MemoryScreen(
              repository: widget.repository,
              userData: widget.userData,
            ),
          ),
        );
      case WidgetOpen.search:
        _search();
      case WidgetOpen.shared:
        // A branded4life.net/s/ link: a study to follow, or a friend's chapter.
        if (shareIdFrom(target.text!) case final id?) {
          // A friend's link also carries the reading code after the #.
          if (roomCodeFrom(target.text!) case final code?) {
            together.name = widget.settings.togetherName;
            together.join(code).ignore();
          }
          _openShare(id);
          return;
        }
        // The first verse the words name, as in "see John 3:16"; otherwise
        // the words are searched for.
        final found = findRefs(widget.repository, target.text!);
        if (found.isNotEmpty) {
          _read(found.first.passage);
        } else {
          _search(target.text);
        }
    }
  }

  Future<void> _openShare(String id) async {
    final picked = await Navigator.of(context).push<Passage>(
      MaterialPageRoute(
        builder: (_) => SharedLinkScreen(
          repository: widget.repository,
          settings: widget.settings,
          id: id,
        ),
      ),
    );
    if (picked != null && mounted) _read(picked);
  }

  Future<void> _search([String? initial]) async {
    final picked = await Navigator.of(context).push<Passage>(
      MaterialPageRoute(
        builder: (_) => SearchScreen(
          repository: widget.repository,
          userData: widget.userData,
          initial: initial,
        ),
      ),
    );
    if (picked != null && mounted) _read(picked);
  }

  Future<void> _lookForUpdate() async {
    final updates = widget.updates;
    if (updates == null) return;
    await updates.checkQuietly();
    // The message opens only on Today, never over reading, the tour or another
    // page.
    if (!mounted || tab != _today || _tour != null || klove.shown) return;
    if (!ModalRoute.of(context)!.isCurrent) return;
    final update = updates.announce();
    if (update != null) await showUpdate(context, updates, update);
  }

  /// The tab a passage was opened from, which Back returns to.
  int? _cameFrom;

  void _read(Passage passage) {
    if (tab != _reader) _cameFrom = tab;
    setState(() => tab = _reader);
    reader.currentState?.jump(passage);
  }

  Future<void> _listen(Passage? passage, int? from) async {
    final stopped = await Navigator.of(context).push<Passage>(
      MaterialPageRoute(
        builder: (_) => ListenScreen(
          player: player,
          chooseVoice:
              widget.voiceStore != null && !widget.settings.voiceChosen,
          from: passage == null || from == null ? null : (passage, from),
        ),
      ),
    );
    // Turn the page to where the reading got to.
    if (stopped != null && mounted && tab == _reader) {
      reader.currentState?.open(stopped);
    }
  }

  /// Reads one of the reader's lists aloud, from its own page.
  Future<void> _listenList(List<Passage> entries) async {
    await Navigator.of(context).push<Passage>(
      MaterialPageRoute(
        builder: (_) => ListenScreen(
          player: player,
          chooseVoice:
              widget.voiceStore != null && !widget.settings.voiceChosen,
          list: entries,
        ),
      ),
    );
  }

  void _show(int next) => setState(() => tab = next);

  @override
  Widget build(BuildContext context) {
    // Tabs other than the reader are only built while shown.
    Widget when(int index, Widget Function() screen) =>
        tab == index ? screen() : const SizedBox.shrink();
    final scaffold = Scaffold(
      body: IndexedStack(
        index: tab,
        children: [
          when(
            _today,
            () => TodayScreen(
              repository: widget.repository,
              settings: widget.settings,
              userData: widget.userData,
              updates: widget.updates,
              pictureStore: widget.pictureStore,
              onGo: _read,
              onResume: () => _show(_reader),
              onHear: (passage) => _listen(passage, 0),
            ),
          ),
          ReaderScreen(
            key: reader,
            repository: widget.repository,
            settings: widget.settings,
            userData: widget.userData,
            player: player,
            onListen: _listen,
            onRadio: radio == null || widget.repository.inUk
                ? null
                : _openRadio,
            visible: tab == _reader,
          ),
          when(
            _explore,
            () => ExploreScreen(
              repository: widget.repository,
              settings: widget.settings,
              userData: widget.userData,
              onGo: _read,
              verse: () => reader.currentState!.focus,
              storyBook: _storyBook,
              onUrgent: _endTour,
            ),
          ),
          when(
            _mine,
            () => MineScreen(
              repository: widget.repository,
              settings: widget.settings,
              userData: widget.userData,
              onGo: _read,
              onListen: _listenList,
              downloads:
                  widget.pictureStore == null && widget.voiceStore == null
                  ? null
                  : (_) => OfflineScreen(
                      repository: widget.repository,
                      downloads: downloads,
                    ),
              homeWidgets: widget.homeWidgets,
              onTour: () => _enterStep(0),
              updates: widget.updates,
              sync: sync,
            ),
          ),
        ],
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          MiniPlayer(player: player, onOpen: () => _listen(null, null)),
          if (radio case final radio?)
            RadioBar(radio: radio, onOpen: _openRadio),
          KLoveBar(klove: klove),
          TourTarget(
            id: 'navbar',
            child: GalleryNav(
              index: tab,
              onChanged: (next) {
                // Choosing a tab starts afresh from there.
                _cameFrom = null;
                _show(next);
              },
            ),
          ),
        ],
      ),
    );
    // The tabs have no bar at the head, so say how the phone's own should be
    // drawn over them.
    final dark = Theme.of(context).brightness == Brightness.dark;
    return PopScope(
      canPop: !klove.shown && _tour == null && tab == _today,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: TourScope(
        registry: _targets,
        child: Stack(
          fit: StackFit.expand,
          children: [
            AnnotatedRegion<SystemUiOverlayStyle>(
              value: dark
                  ? SystemUiOverlayStyle.light
                  : SystemUiOverlayStyle.dark,
              child: scaffold,
            ),
            if (_tour case final index?)
              TourOverlay(
                steps: _steps,
                index: index,
                registry: _targets,
                onNext: () => index + 1 < _steps.length
                    ? _enterStep(index + 1)
                    : _endTour(),
                onBack: _back,
                onEnd: _endTour,
              ),
            KLoveWindow(klove: klove),
          ],
        ),
      ),
    );
  }
}
