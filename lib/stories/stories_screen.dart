import 'dart:io';

import 'package:flutter/material.dart';

import '../data/bible_repository.dart';
import '../study/paths_content.dart';
import '../ui/panels.dart';
import '../voice/speech.dart';
import 'picture_store.dart';
import 'story_data.dart';

/// Picture stories for children and Doré's engravings for older readers.
/// Pops with a [Passage] to open in the reader.
class StoriesScreen extends StatefulWidget {
  const StoriesScreen({
    super.key,
    required this.repository,
    this.store,
    this.speech,
    this.voice,
    this.beforeSpeaking,
    this.stories,
  });

  final BibleRepository repository;

  /// Null where nothing can be downloaded.
  final PictureStore? store;

  /// Null where nothing can be read aloud.
  final Speech? speech;

  /// The phone voice that was chosen, if one was.
  final PhoneVoice? voice;

  /// Quiets whatever else is playing.
  final VoidCallback? beforeSpeaking;

  /// Tests can give the stories directly.
  final Stories? stories;

  @override
  State<StoriesScreen> createState() => _StoriesScreenState();
}

class _StoriesScreenState extends State<StoriesScreen> {
  late final Future<Stories> _stories = widget.stories == null
      ? Stories.load()
      : Future.value(widget.stories);
  var _set = PictureSet.kids;

  /// The set being downloaded whole, and how far along it is.
  PictureSet? _fetching;
  var _done = 0;
  var _total = 0;
  var _stop = false;
  String? _problem;

  Future<void> _open(Widget screen) async {
    final navigator = Navigator.of(context);
    final picked = await navigator.push<Passage>(
      MaterialPageRoute(builder: (_) => screen),
    );
    if (picked != null && mounted) {
      navigator.pop(picked);
    } else if (mounted) {
      setState(() {});
    }
  }

  Future<void> _downloadAll(PictureSet set) async {
    setState(() {
      _fetching = set;
      _done = 0;
      _total = 0;
      _stop = false;
      _problem = null;
    });
    try {
      await widget.store!.all(
        set,
        stop: () => _stop || !mounted,
        onProgress: (done, total) {
          if (!mounted) return;
          setState(() {
            _done = done;
            _total = total;
          });
        },
      );
    } on PictureProblem catch (problem) {
      if (mounted) setState(() => _problem = problem.message);
    }
    if (mounted) setState(() => _fetching = null);
  }

  Widget _downloads(PictureSet set) {
    final store = widget.store;
    if (store == null) return const SizedBox.shrink();
    final size = set == PictureSet.kids ? 'about 52 MB' : 'about 22 MB';
    final all = set == PictureSet.kids ? 50 : 100;
    return FutureBuilder(
      key: ValueKey((set, _fetching, _done)),
      future: store.onPhone(set),
      builder: (context, snapshot) {
        final here = snapshot.data;
        if (_fetching == set) {
          return Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _total == 0
                          ? 'Starting the download'
                          : '$_done of $_total downloaded',
                    ),
                    const SizedBox(height: 6),
                    LinearProgressIndicator(
                      value: _total == 0 ? null : _done / _total,
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: () => _stop = true,
                child: const Text('Stop'),
              ),
            ],
          );
        }
        final complete = (here?.items ?? 0) >= all;
        return Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (!complete)
              OutlinedButton.icon(
                onPressed: _fetching == null ? () => _downloadAll(set) : null,
                icon: const Icon(Icons.download_outlined),
                label: Text('Download all, $size'),
              )
            else
              const Text('All pictures are on your phone.'),
            if ((here?.bytes ?? 0) > 0)
              TextButton(
                onPressed: () async {
                  await store.remove(set);
                  if (mounted) setState(() {});
                },
                child: const Text('Remove pictures'),
              ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) => BackdropScaffold(
    title: 'Picture stories',
    body: FutureBuilder<Stories>(
      future: _stories,
      builder: (context, snapshot) {
        final stories = snapshot.data;
        if (stories == null) {
          return const Center(child: CircularProgressIndicator());
        }
        final kids = _set == PictureSet.kids;
        final scheme = Theme.of(context).colorScheme;
        final words = MediaQuery.textScalerOf(context).scale(1);
        return CustomScrollView(
          key: ValueKey(_set),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              sliver: SliverList.list(
                children: [
                  SegmentedButton<PictureSet>(
                    segments: const [
                      ButtonSegment(
                        value: PictureSet.kids,
                        label: Text('For children'),
                      ),
                      ButtonSegment(
                        value: PictureSet.engravings,
                        label: Text('Engravings'),
                      ),
                    ],
                    selected: {_set},
                    onSelectionChanged: (chosen) => setState(() {
                      _set = chosen.single;
                      _problem = null;
                    }),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    kids
                        ? 'Fifty stories in pictures and simple words, from '
                              'the creation to the end.'
                        : 'A hundred engravings by Gustave Doré, each beside '
                              'the passage it pictures. Some scenes show '
                              'violence or nudity.',
                  ),
                  const SizedBox(height: 10),
                  _downloads(_set),
                  if (_problem case final problem?) ...[
                    const SizedBox(height: 6),
                    Text(problem, style: TextStyle(color: scheme.error)),
                  ],
                ],
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverLayoutBuilder(
                builder: (context, constraints) {
                  final columns = (constraints.crossAxisExtent / 220)
                      .ceil()
                      .clamp(2, 6);
                  final width =
                      (constraints.crossAxisExtent - 12 * (columns - 1)) /
                      columns;
                  final picture = width * (kids ? 9 / 16 : 5 / 4);
                  return SliverGrid.builder(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      mainAxisExtent: picture + 20 + 40 * words,
                    ),
                    itemCount: kids
                        ? stories.children.length
                        : stories.engravings.length,
                    itemBuilder: (context, i) => kids
                        ? _card(
                            stories.children[i].thumbnail,
                            '${i + 1}. ${stories.children[i].title}',
                            picture,
                            () => _open(
                              StoryScreen(
                                repository: widget.repository,
                                stories: stories.children,
                                index: i,
                                store: widget.store,
                                speech: widget.speech,
                                voice: widget.voice,
                                beforeSpeaking: widget.beforeSpeaking,
                              ),
                            ),
                          )
                        : _card(
                            stories.engravings[i].thumbnail,
                            stories.engravings[i].title,
                            picture,
                            () => _open(
                              EngravingScreen(
                                repository: widget.repository,
                                engravings: stories.engravings,
                                index: i,
                                store: widget.store,
                              ),
                            ),
                          ),
                  );
                },
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  20,
                  20,
                  MediaQuery.paddingOf(context).bottom + 24,
                ),
                child: Text(
                  kids
                      ? 'unfoldingWord® Open Bible Stories, from '
                            'openbiblestories.org, CC BY-SA 4.0. Pictures © '
                            'Sweet Publishing (sweetpublishing.com), CC BY-SA '
                            '3.0, made smaller for phones.'
                      : 'Engravings by Gustave Doré (1832–1883), public '
                            'domain, from Project Gutenberg.',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 12.5,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    ),
  );

  Widget _card(
    String thumbnail,
    String title,
    double picture,
    VoidCallback onTap,
  ) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainerLow,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.6)),
      ),
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Image.asset(
              thumbnail,
              height: picture,
              fit: BoxFit.cover,
              alignment: Alignment.topCenter,
              excludeFromSemantics: true,
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                child: Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontFamily: 'Spectral', height: 1.25),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One story, a picture and its words at a time. Pops with a [Passage] to open
/// in the reader.
class StoryScreen extends StatefulWidget {
  const StoryScreen({
    super.key,
    required this.repository,
    required this.stories,
    required this.index,
    this.store,
    this.speech,
    this.voice,
    this.beforeSpeaking,
  });

  final BibleRepository repository;
  final List<Story> stories;
  final int index;
  final PictureStore? store;
  final Speech? speech;
  final PhoneVoice? voice;
  final VoidCallback? beforeSpeaking;

  @override
  State<StoryScreen> createState() => _StoryScreenState();
}

class _StoryScreenState extends State<StoryScreen> {
  late var _index = widget.index;
  var _pages = PageController();
  var _page = 0;
  List<File>? _pictures;
  String? _problem;

  var _reading = false;

  /// Changes whenever reading aloud starts or stops, so that an earlier
  /// reading knows to give up.
  var _turn = 0;

  /// The characters being said, where the phone knows.
  (int, int)? _word;

  Story get _story => widget.stories[_index];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    if (_reading) widget.speech?.stop();
    _turn++;
    _pages.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final store = widget.store;
    if (store == null) return;
    final index = _index;
    setState(() => _problem = null);
    try {
      final files = await store.item(PictureSet.kids, _story.id);
      if (mounted && index == _index) setState(() => _pictures = files);
    } on PictureProblem catch (problem) {
      if (mounted && index == _index) {
        setState(() => _problem = problem.message);
      }
    }
  }

  void _next() {
    _stopReading();
    final old = _pages;
    setState(() {
      _index++;
      _page = 0;
      _pictures = null;
      _pages = PageController();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
    _load();
  }

  Future<void> _turnTo(int page) => _pages.animateToPage(
    page,
    duration: const Duration(milliseconds: 350),
    curve: Curves.easeInOut,
  );

  Future<void> _read() async {
    final speech = widget.speech!;
    widget.beforeSpeaking?.call();
    if (_page >= _story.frames.length) await _turnTo(0);
    final turn = ++_turn;
    setState(() => _reading = true);
    try {
      while (mounted && turn == _turn && _page < _story.frames.length) {
        final page = _page;
        await speech.speak(
          _story.frames[page],
          speed: 0.9,
          voice: widget.voice,
          onWord: (start, end) {
            if (mounted && turn == _turn && page == _page) {
              setState(() => _word = (start, end));
            }
          },
        );
        if (!mounted || turn != _turn) return;
        // Turned by hand while it spoke: read the new page.
        if (_page != page) continue;
        setState(() => _word = null);
        await _turnTo(page + 1);
        if (!mounted || turn != _turn) return;
      }
    } catch (error) {
      debugPrint('Could not read aloud: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("This phone couldn't read it aloud.")),
        );
      }
    }
    if (mounted && turn == _turn) {
      setState(() {
        _reading = false;
        _word = null;
      });
    }
  }

  void _stopReading() {
    if (!_reading) return;
    _turn++;
    widget.speech?.stop();
    setState(() {
      _reading = false;
      _word = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final story = _story;
    final frames = story.frames.length;
    return BackdropScaffold(
      title: story.title,
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: PageView.builder(
                key: ValueKey(_index),
                controller: _pages,
                itemCount: frames + 1,
                onPageChanged: (page) {
                  setState(() {
                    _page = page;
                    _word = null;
                  });
                  if (_reading) widget.speech?.stop();
                },
                itemBuilder: (context, page) =>
                    page == frames ? _end() : _frame(page),
              ),
            ),
            _controls(frames),
          ],
        ),
      ),
    );
  }

  Widget _controls(int frames) {
    final last = _page >= frames;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Page back',
            iconSize: 32,
            onPressed: _page == 0 ? null : () => _turnTo(_page - 1),
            icon: const Icon(Icons.chevron_left),
          ),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.speech != null)
                  FilledButton.tonalIcon(
                    onPressed: _reading ? _stopReading : _read,
                    icon: Icon(
                      _reading ? Icons.stop_rounded : Icons.volume_up_outlined,
                    ),
                    label: Text(_reading ? 'Stop' : 'Read to me'),
                  ),
                const SizedBox(height: 4),
                Text(
                  last ? 'The end' : 'Page ${_page + 1} of $frames',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Next page',
            iconSize: 32,
            onPressed: last ? null : () => _turnTo(_page + 1),
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      ),
    );
  }

  Widget _picture(int page) {
    final scheme = Theme.of(context).colorScheme;
    final files = _pictures;
    final Widget image;
    if (files != null && page < files.length) {
      image = Image.file(
        files[page],
        fit: BoxFit.cover,
        excludeFromSemantics: true,
      );
    } else {
      image = ColoredBox(
        color: scheme.surfaceContainerLow,
        child: Center(
          child: widget.store != null && _problem == null
              ? const CircularProgressIndicator()
              : Icon(Icons.image_outlined, color: scheme.outline, size: 48),
        ),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: AspectRatio(aspectRatio: 16 / 9, child: image),
    );
  }

  Widget _words(int page) {
    final text = _story.frames[page];
    final word = _word;
    final highlight = page == _page && word != null && word.$2 <= text.length;
    final scheme = Theme.of(context).colorScheme;
    return Text.rich(
      TextSpan(
        children: highlight
            ? [
                TextSpan(text: text.substring(0, word.$1)),
                TextSpan(
                  text: text.substring(word.$1, word.$2),
                  style: TextStyle(
                    color: scheme.onPrimary,
                    backgroundColor: scheme.primary,
                  ),
                ),
                TextSpan(text: text.substring(word.$2)),
              ]
            : [TextSpan(text: text)],
      ),
      style: const TextStyle(
        fontFamily: 'Spectral',
        fontSize: 22,
        height: 1.55,
      ),
    );
  }

  Widget _frame(int page) {
    final problem = _problem == null
        ? null
        : Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              children: [
                Expanded(child: Text(_problem!)),
                TextButton(onPressed: _load, child: const Text('Try again')),
              ],
            ),
          );
    return LayoutBuilder(
      builder: (context, constraints) {
        // Side by side when the phone is on its side.
        if (constraints.maxWidth > constraints.maxHeight) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(flex: 3, child: Center(child: _picture(page))),
                const SizedBox(width: 16),
                Expanded(
                  flex: 2,
                  child: Center(
                    child: SingleChildScrollView(
                      child: Column(children: [_words(page), ?problem]),
                    ),
                  ),
                ),
              ],
            ),
          );
        }
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _picture(page),
              ?problem,
              const SizedBox(height: 16),
              _words(page),
            ],
          ),
        );
      },
    );
  }

  Widget _end() {
    final passage = firstPassage(widget.repository, _story.from);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const Text(
              'The end',
              style: TextStyle(fontFamily: 'Spectral', fontSize: 32),
            ),
            const SizedBox(height: 12),
            Text(_story.from, textAlign: TextAlign.center),
            const SizedBox(height: 24),
            if (passage != null)
              FilledButton.icon(
                onPressed: () {
                  _stopReading();
                  Navigator.of(context).pop(passage);
                },
                icon: const Icon(Icons.menu_book_outlined),
                label: const Text('Read it in the Bible'),
              ),
            if (_index + 1 < widget.stories.length) ...[
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: _next,
                child: Text('Next: ${widget.stories[_index + 1].title}'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The engravings, large, with the words each one pictures. Pops with a
/// [Passage] to open in the reader.
class EngravingScreen extends StatefulWidget {
  const EngravingScreen({
    super.key,
    required this.repository,
    required this.engravings,
    required this.index,
    this.store,
  });

  final BibleRepository repository;
  final List<Engraving> engravings;
  final int index;
  final PictureStore? store;

  @override
  State<EngravingScreen> createState() => _EngravingScreenState();
}

class _EngravingScreenState extends State<EngravingScreen> {
  late final _pages = PageController(initialPage: widget.index);
  final _pictures = <int, Future<List<File>>>{};

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Widget _picture(int i) {
    final engraving = widget.engravings[i];
    // The small picture stands in until the full one arrives.
    final small = Image.asset(
      engraving.thumbnail,
      fit: BoxFit.contain,
      semanticLabel: 'Engraving: ${engraving.title}',
    );
    final store = widget.store;
    if (store == null) return small;
    return FutureBuilder(
      future: _pictures[i] ??= store.item(PictureSet.engravings, engraving.id),
      builder: (context, snapshot) {
        if (snapshot.data case final files?) {
          return InteractiveViewer(
            maxScale: 4,
            child: Image.file(
              files.first,
              fit: BoxFit.contain,
              semanticLabel: 'Engraving: ${engraving.title}',
            ),
          );
        }
        return Column(
          children: [
            Expanded(child: small),
            if (snapshot.error case final error?)
              TextButton.icon(
                onPressed: () => setState(() => _pictures.remove(i)),
                icon: const Icon(Icons.refresh),
                label: Text('$error', textAlign: TextAlign.center),
              )
            else
              const LinearProgressIndicator(),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) => BackdropScaffold(
    title: 'Engravings',
    body: SafeArea(
      top: false,
      child: PageView.builder(
        controller: _pages,
        itemCount: widget.engravings.length,
        itemBuilder: (context, i) => LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth > constraints.maxHeight;
            final picture = Expanded(
              flex: wide ? 1 : 5,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Center(child: _picture(i)),
              ),
            );
            final words = Expanded(flex: wide ? 1 : 4, child: _words(i));
            return wide
                ? Row(children: [picture, words])
                : Column(children: [picture, words]);
          },
        ),
      ),
    ),
  );

  Widget _words(int i) {
    final engraving = widget.engravings[i];
    final scheme = Theme.of(context).colorScheme;
    final verses = readingVerses(widget.repository, engraving.passage);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      children: [
        Text(
          engraving.title,
          style: const TextStyle(
            fontFamily: 'Spectral',
            fontSize: 24,
            fontWeight: FontWeight.w600,
          ),
        ),
        Text(engraving.passage, style: TextStyle(color: scheme.primary)),
        const SizedBox(height: 10),
        Text.rich(
          TextSpan(
            children: [
              for (final verse in verses) ...[
                TextSpan(
                  text: '${verse.label} ',
                  style: TextStyle(color: scheme.primary, fontSize: 12),
                ),
                TextSpan(text: '${verse.english} '),
              ],
            ],
          ),
          style: const TextStyle(
            fontFamily: 'Spectral',
            fontSize: 17,
            height: 1.55,
          ),
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton(
            onPressed: () {
              final range = readingRange(widget.repository, engraving.passage);
              if (range != null) Navigator.of(context).pop(range.passage);
            },
            child: const Text('Open in the reader'),
          ),
        ),
      ],
    );
  }
}
