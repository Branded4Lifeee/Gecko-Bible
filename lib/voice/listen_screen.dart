import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../data/bible_repository.dart';
import '../settings.dart';
import '../theme.dart';
import '../ui/backdrop.dart';
import 'lyric_text.dart';
import 'player.dart';
import 'voice_sheet.dart';
import 'voices.dart';

/// The chapter being read, followed like the words of a song: the verse being
/// said stays in view and fills letter by letter. Returns where the reading
/// had got to.
class ListenScreen extends StatefulWidget {
  const ListenScreen({
    super.key,
    required this.player,
    this.chooseVoice = false,
    this.from,
    this.list,
  });

  final ReadingPlayer player;

  /// Whether to ask who should read before starting.
  final bool chooseVoice;

  /// Where to start reading once open; null to leave the player as it is.
  final (Passage, int)? from;

  /// A reading list to read through once open.
  final List<Passage>? list;

  @override
  State<ListenScreen> createState() => _ListenScreenState();
}

class _ListenScreenState extends State<ListenScreen>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(
    (_) => _filled.value = player.filled(),
  );
  final _filled = ValueNotifier<double>(0);
  final _scroll = ScrollController();
  var _keys = <GlobalKey>[];

  /// What was last scrolled to: a chapter and a verse in it.
  (int, int, int)? _shown;
  Timer? _hands;

  ReadingPlayer get player => widget.player;

  @override
  void initState() {
    super.initState();
    player.addListener(_changed);
    WidgetsBinding.instance.addPostFrameCallback((_) => _open());
  }

  Future<void> _open() async {
    if (!mounted) return;
    if (widget.chooseVoice) {
      await showVoiceSheet(context, player);
      if (!mounted) return;
      // Dismissing the choice keeps the voice as it was.
      player.settings.voice = player.settings.voice;
    }
    if (widget.from case (final passage, final verse)) {
      await player.start(passage, from: verse);
    }
    if (widget.list case final list?) await player.playAll(list);
    if (mounted) _changed();
  }

  @override
  void dispose() {
    player.removeListener(_changed);
    _hands?.cancel();
    _ticker.dispose();
    _filled.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _changed() {
    if (!mounted) return;
    // The letters only move while something is being said.
    if (player.playing && !_ticker.isActive) {
      _ticker.start();
    } else if (!player.playing && _ticker.isActive) {
      _ticker.stop();
    }
    _filled.value = player.filled();
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) => _follow());
  }

  /// Brings the verse being read into view, unless the reader is looking
  /// around.
  void _follow() {
    final passage = player.passage;
    if (!mounted || passage == null || _hands != null) return;
    final now = (passage.book, passage.chapter, player.current);
    if (now == _shown || player.current >= _keys.length) return;
    final target = _keys[player.current].currentContext;
    if (target == null) return;
    final sameChapter = _shown?.$1 == now.$1 && _shown?.$2 == now.$2;
    _shown = now;
    Scrollable.ensureVisible(
      target,
      alignment: 0.28,
      duration: sameChapter && !MediaQuery.disableAnimationsOf(context)
          ? const Duration(milliseconds: 620)
          : Duration.zero,
      curve: Curves.easeOutCubic,
    );
  }

  bool _scrolled(UserScrollNotification note) {
    if (note.direction != ScrollDirection.idle) {
      _hands?.cancel();
      _hands = Timer(const Duration(seconds: 5), () {
        _hands = null;
        _shown = null;
        _follow();
      });
    }
    return false;
  }

  void _close() {
    final passage = player.passage;
    Navigator.pop(
      context,
      passage == null
          ? null
          : Passage(
              passage.book,
              passage.chapter,
              player.verses[player.current].number,
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: appTheme(Brightness.dark),
      child: PopScope<Passage>(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _close();
        },
        child: Builder(
          builder: (context) => Scaffold(
            body: Backdrop(
              child: SafeArea(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _header(context),
                    Expanded(child: _verses(context)),
                    _note(context),
                    _controls(context),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    final theme = Theme.of(context);
    final active = player.passage != null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Close',
            icon: const Icon(Icons.keyboard_arrow_down),
            onPressed: _close,
          ),
          IconButton(
            tooltip: player.queue == null ? 'Previous chapter' : 'Previous',
            icon: const Icon(Icons.chevron_left),
            onPressed: active ? () => player.skipChapter(-1) : null,
          ),
          Expanded(
            child: Column(
              children: [
                Text(
                  !active
                      ? 'Listen'
                      : player.queue == null
                      ? player.title
                      : '${player.title}  ·  ${player.queueAt + 1} of '
                            '${player.queue!.length}',
                  style: theme.textTheme.titleMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                TextButton.icon(
                  icon: const Icon(Icons.record_voice_over, size: 16),
                  label: Text(
                    active ? player.reader.name : 'Choose a voice',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onPressed: () => showVoiceSheet(context, player),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: player.queue == null ? 'Next chapter' : 'Next',
            icon: const Icon(Icons.chevron_right),
            onPressed: active ? () => player.skipChapter(1) : null,
          ),
          const SizedBox(width: 48),
        ],
      ),
    );
  }

  Widget _verses(BuildContext context) {
    final verses = player.verses;
    if (player.passage == null) {
      return Center(
        child: Text(
          'Nothing is being read.',
          style: Theme.of(context).textTheme.bodyLarge,
        ),
      );
    }
    if (_keys.length != verses.length) {
      _keys = [for (final _ in verses) GlobalKey()];
    }
    final passage = player.passage!;
    return NotificationListener<UserScrollNotification>(
      onNotification: _scrolled,
      child: LayoutBuilder(
        builder: (context, limits) => SingleChildScrollView(
          key: ValueKey('${passage.book}.${passage.chapter}'),
          controller: _scroll,
          padding: EdgeInsets.fromLTRB(
            24,
            24,
            24,
            // So that the last verse can still rise to where the others are.
            limits.maxHeight * 0.55,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (index, verse) in verses.indexed)
                KeyedSubtree(
                  key: _keys[index],
                  child: _verse(context, index, verse),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _verse(BuildContext context, int index, Verse verse) {
    final scheme = Theme.of(context).colorScheme;
    final still = MediaQuery.disableAnimationsOf(context);
    final follow = player.followsLetters;
    final distance = (index - player.current).abs();
    final here = distance == 0;
    final size = (player.settings.textSize * 1.3).clamp(
      22.0,
      Settings.maxTextSize + 6,
    );
    final style = TextStyle(
      fontFamily: 'Spectral',
      fontFamilyFallback: const ['GeckoMarks'],
      fontSize: size,
      fontWeight: FontWeight.w600,
      height: 1.35,
    );
    const unsaid = Color(0x66F4F0E4);

    Widget text = here && follow
        ? LyricVerse(
            text: verse.english,
            style: style,
            colors: const LyricColors(
              said: Lapis.ivory,
              unsaid: unsaid,
              glow: Lapis.gold,
            ),
            filled: _filled,
            motion: !still,
          )
        : Text(
            verse.english,
            style: style.copyWith(
              // Without timings, nothing is dimmed as though it were known; in
              // the original, the verse being read stands out.
              color: player.readingOriginal
                  ? (here ? Lapis.ivory : unsaid)
                  : !follow || index < player.current
                  ? Lapis.ivory
                  : unsaid,
            ),
          );
    // Verses fade and soften the further they are from the one being read.
    if (follow && !here) {
      text = Opacity(
        opacity: (0.62 - 0.08 * distance).clamp(0.24, 0.62),
        child: distance < 2 || still
            ? text
            : ImageFiltered(
                imageFilter: ImageFilter.blur(
                  sigmaX: (distance - 1).clamp(0, 3) * 0.6,
                  sigmaY: (distance - 1).clamp(0, 3) * 0.6,
                ),
                child: text,
              ),
      );
    }
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () {
        HapticFeedback.selectionClick();
        _hands?.cancel();
        _hands = null;
        player.seekVerse(index);
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (verse.label != '0')
              Text(
                verse.label,
                style: TextStyle(
                  fontSize: 12,
                  color: here ? scheme.primary : scheme.onSurfaceVariant,
                ),
              ),
            AnimatedScale(
              scale: here || still ? 1 : 0.96,
              alignment: Alignment.centerLeft,
              duration: const Duration(milliseconds: 420),
              curve: Curves.easeOutCubic,
              child: text,
            ),
            if (player.readingOriginal && here && verse.original != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  verse.original!,
                  textDirection: verse.language?.direction,
                  style: TextStyle(
                    fontFamily: verse.language == OriginalLanguage.greek
                        ? null
                        : 'NotoSerifHebrew',
                    fontSize: size * 0.9,
                    height: 1.7,
                    color: Lapis.gold,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _note(BuildContext context) {
    final theme = Theme.of(context);
    final chosen = Voice.byId(player.settings.voice);
    final words =
        player.problem ??
        (player.downloading != null
            ? 'Getting ${player.title}…'
            : player.passage == null || player.state == PlayState.preparing
            ? null
            : player.readingOriginal
            ? "Your phone's ${player.originalName} voice is reading, as "
                  'the phone says it today. The English is for following along.'
            : !player.followsLetters
            ? "Following letter by letter isn't ready for this voice yet."
            : chosen.kind == VoiceKind.person && player.reader == Voice.michael
            ? "${chosen.name} didn't record this book, so Michael, a computer "
                  'voice, reads it.'
            : null);
    if (words == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 4, 24, 4),
      child: Text(
        words,
        textAlign: TextAlign.center,
        style: theme.textTheme.bodySmall,
      ),
    );
  }

  String get _timerLabel {
    if (player.stopAtEnd) return 'End of chapter';
    final at = player.sleepAt;
    if (at == null) return 'Sleep timer';
    final left = at.difference(DateTime.now()).inSeconds;
    return '${(left / 60).ceil()} min';
  }

  Widget _controls(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final active = player.passage != null;
    final preparing = player.state == PlayState.preparing;
    final timing = player.stopAtEnd || player.sleepAt != null;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 12),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(32),
        border: Border.all(color: scheme.primary.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          PopupMenuButton<double>(
            tooltip: 'Speed',
            onSelected: player.setSpeed,
            itemBuilder: (_) => [
              for (final speed in Settings.speeds)
                CheckedPopupMenuItem(
                  value: speed,
                  checked: speed == player.speed,
                  child: Text('${_number(speed)}×'),
                ),
            ],
            child: SizedBox(
              width: 48,
              height: 48,
              child: Center(
                child: Text(
                  '${_number(player.speed)}×',
                  style: TextStyle(color: scheme.primary),
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Previous verse',
            iconSize: 32,
            icon: const Icon(Icons.skip_previous),
            onPressed: active ? () => player.step(-1) : null,
          ),
          IconButton.filled(
            tooltip: player.playing ? 'Pause' : 'Play',
            iconSize: 40,
            padding: const EdgeInsets.all(14),
            icon: preparing
                ? SizedBox(
                    width: 40,
                    height: 40,
                    child: CircularProgressIndicator(
                      value: player.downloading,
                      color: scheme.onPrimary,
                    ),
                  )
                : Icon(player.playing ? Icons.pause : Icons.play_arrow),
            onPressed: active && !preparing ? player.toggle : null,
          ),
          IconButton(
            tooltip: 'Next verse',
            iconSize: 32,
            icon: const Icon(Icons.skip_next),
            onPressed: active ? () => player.step(1) : null,
          ),
          PopupMenuButton<int>(
            tooltip: _timerLabel,
            icon: Icon(
              timing ? Icons.bedtime : Icons.bedtime_outlined,
              color: timing ? scheme.primary : null,
            ),
            onSelected: (minutes) => switch (minutes) {
              < 0 => player.sleepAtChapterEnd(),
              0 => player.sleepAfter(null),
              _ => player.sleepAfter(Duration(minutes: minutes)),
            },
            itemBuilder: (_) => [
              if (timing)
                PopupMenuItem(value: 0, child: Text('$_timerLabel: turn off')),
              for (final minutes in const [10, 20, 30, 45])
                PopupMenuItem(
                  value: minutes,
                  child: Text('Stop in $minutes minutes'),
                ),
              const PopupMenuItem(
                value: -1,
                child: Text('Stop at the end of the chapter'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static String _number(double speed) =>
      speed == speed.roundToDouble() ? '${speed.round()}' : '$speed';
}
