import 'dart:io';

import 'package:flutter/material.dart';

import '../data/bible_repository.dart';
import '../ui/gallery.dart';
import '../voice/speech.dart';
import 'picture_store.dart';
import 'story_data.dart';

/// One story book: its stories in order. Pops with a [Passage] to open in the
/// reader.
class StoryBookScreen extends StatelessWidget {
  const StoryBookScreen({
    super.key,
    required this.repository,
    required this.book,
    required this.stories,
    this.store,
    this.speech,
    this.voice,
    this.beforeSpeaking,
  });

  final BibleRepository repository;
  final StoryBook book;
  final Stories stories;

  /// Null where nothing can be downloaded.
  final PictureStore? store;

  /// Null where nothing can be read aloud.
  final Speech? speech;

  /// The phone voice that was chosen, if one was.
  final PhoneVoice? voice;

  /// Quiets whatever else is playing.
  final VoidCallback? beforeSpeaking;

  Future<void> _open(BuildContext context, int index) async {
    final navigator = Navigator.of(context);
    final picked = await navigator.push<Passage>(
      MaterialPageRoute(
        builder: (_) => StoryScreen(
          repository: repository,
          stories: stories.all,
          index: index,
          store: store,
          speech: speech,
          voice: voice,
          beforeSpeaking: beforeSpeaking,
        ),
      ),
    );
    if (picked != null && context.mounted) navigator.pop(picked);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final told = book.of(stories.all);
    return GalleryScaffold(
      title: book.title,
      art: AssetImage(book.cover),
      body: ListView(
        padding: EdgeInsets.only(
          bottom: MediaQuery.paddingOf(context).bottom + 24,
        ),
        children: [
          for (final (i, story) in told.indexed)
            GalleryRow(
              leading: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: Image.asset(
                  story.thumbnail,
                  width: 96,
                  height: 62,
                  fit: BoxFit.cover,
                  excludeFromSemantics: true,
                ),
              ),
              title: story.title,
              under: '${story.frames.length} pages',
              onTap: () => _open(context, book.first - 1 + i),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
            child: Text(
              'unfoldingWord® Open Bible Stories, from openbiblestories.org, '
              'CC BY-SA 4.0. Pictures © Sweet Publishing (sweetpublishing.com), '
              'CC BY-SA 3.0, made smaller for phones.',
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12.5),
            ),
          ),
        ],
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
      final files = await store.item(PictureSet.stories, _story.id);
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
    return GalleryScaffold(
      plain: true,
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
      borderRadius: BorderRadius.circular(6),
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
