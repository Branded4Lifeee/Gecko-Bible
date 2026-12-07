import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../data/bible_repository.dart';
import '../settings.dart';
import 'audio.dart';
import 'original_speech.dart';
import 'speech.dart';
import 'timings.dart';
import 'voice_store.dart';
import 'voices.dart';

enum PlayState { idle, preparing, playing, paused }

/// Reads the Bible aloud and knows where it has got to, down to the letter.
class ReadingPlayer extends ChangeNotifier {
  ReadingPlayer({
    required this.repository,
    required this.settings,
    required this.speech,
    this.store,
    this.audio,
    int Function()? clock,
  }) : _clock = clock {
    audio?.onCommand = _command;
  }

  final BibleRepository repository;
  final Settings settings;
  final Speech speech;

  /// Null where nothing can be downloaded or played, leaving the phone voice.
  final VoiceStore? store;
  final AudioOut? audio;

  final int Function()? _clock;
  final _watch = Stopwatch()..start();
  int get _now => _clock?.call() ?? _watch.elapsedMilliseconds;

  /// The chapter being read, or null.
  Passage? passage;
  List<Verse> verses = const [];

  /// Which of [verses] is being read.
  var current = 0;
  var state = PlayState.idle;

  /// Something to tell the listener, or null.
  String? problem;

  /// How much of a download has arrived, from 0 to 1.
  double? downloading;

  /// Who is reading this chapter.
  Voice reader = Voice.phone;
  ChapterTimings? timings;

  /// A reading list being played, each entry a chapter or one verse of it;
  /// null when reading straight on.
  List<Passage>? queue;
  var queueAt = 0;

  /// The last of [verses] to read before going on, or null for all of them.
  int? _until;

  /// Told of each chapter that is read through to its end.
  void Function(Passage passage)? onFinished;

  /// Whether reading stops at the end of this chapter.
  var stopAtEnd = false;

  /// When the sleep timer will pause the reading.
  DateTime? sleepAt;

  var _run = 0;
  Timer? _poll;
  Timer? _sleep;

  // A recording: where it was, and when that was.
  var _position = 0;
  var _at = 0;
  var length = 0;

  // The phone's voice: the word being said.
  (int, int)? _word;
  var _wordAt = 0;
  var _verseAt = 0;
  var _heardWords = false;
  var _heldFill = 0.0;

  // Whether this chapter is being read in Hebrew, Aramaic or Greek.
  var _original = false;

  /// Whether the phone is reading the original language, not English.
  bool get readingOriginal => _original;

  /// What the original is called, for the listener.
  String get originalName =>
      verses.any(
        (verse) =>
            verse.language == OriginalLanguage.greek &&
            speakableOriginal(verse) != null,
      )
      ? 'Greek'
      : 'Hebrew';

  bool get active => state != PlayState.idle;
  bool get playing => state == PlayState.playing;
  bool get recorded => reader.kind != VoiceKind.phone;
  double get speed => settings.voiceSpeed;

  Book get book => repository.book(passage!.book);
  String get title => '${book.name} ${passage!.chapter}';

  /// Milliseconds into the recording now.
  int get position => playing && recorded
      ? _position + ((_now - _at) * speed).round()
      : _position;

  /// Whether the spoken letters can be followed.
  bool get followsLetters => !_original && (!recorded || timings != null);

  /// The phone voice that was chosen, if one was.
  PhoneVoice? get phoneVoice {
    final parts = settings.phoneVoice?.split('|');
    return parts?.length == 2 ? PhoneVoice(parts![0], parts[1]) : null;
  }

  /// Reads [next] from the verse at [from] in its chapter.
  Future<void> start(Passage next, {int from = 0, bool play = true}) {
    queue = null;
    _until = null;
    return _begin(next, from: from, play: play);
  }

  /// Reads each of [entries] in turn: a whole chapter, or one verse of it.
  Future<void> playAll(List<Passage> entries, {int at = 0}) async {
    if (entries.isEmpty) return;
    queue = List.of(entries);
    await _playEntry(at.clamp(0, entries.length - 1));
  }

  Future<void> _playEntry(int at, {bool play = true}) async {
    queueAt = at;
    final entry = queue![at];
    var from = 0;
    _until = null;
    if (entry.verse != null) {
      final index = repository
          .chapter(entry)
          .indexWhere((verse) => verse.number == entry.verse);
      if (index >= 0) from = _until = index;
    }
    await _begin(entry, from: from, play: play);
  }

  Future<void> _begin(Passage next, {int from = 0, bool play = true}) async {
    final run = ++_run;
    await _quiet();
    if (run != _run) return;
    final chapter = repository.chapter(next);
    if (chapter.isEmpty) return stop();
    passage = Passage(next.book, next.chapter);
    verses = chapter;
    current = from.clamp(0, chapter.length - 1);
    timings = null;
    problem = null;
    downloading = null;
    _position = 0;
    length = 0;
    _word = null;
    _heldFill = 0;
    // Reading the original needs the phone to have a voice for its language.
    _original = false;
    if (settings.listenOriginal) {
      final needed = {
        for (final verse in chapter)
          if (speakableOriginal(verse) != null) speechLanguage(verse.language),
      };
      if (needed.isNotEmpty) {
        final missing = <String>[];
        for (final language in needed) {
          if (!await speech.canSpeak(language)) {
            missing.add(language == 'el-GR' ? 'Greek' : 'Hebrew');
          }
        }
        if (run != _run) return;
        if (missing.isEmpty) {
          _original = true;
        } else {
          problem =
              'Your phone has no ${missing.join(' or ')} voice yet, so it is '
              'reading in English. You can add one in the phone\'s '
              'text-to-speech settings.';
        }
      }
    }
    state = PlayState.preparing;
    reader = _original
        ? Voice.phone
        : Voice.byId(settings.voice).forBook(book.code);
    notifyListeners();

    final store = this.store, audio = this.audio;
    if (recorded && store != null && audio != null) {
      try {
        final sound = await store.chapter(
          reader,
          book.code,
          next.chapter,
          onProgress: (received, total) {
            if (run != _run || total == null || total == 0) return;
            downloading = received / total;
            notifyListeners();
          },
        );
        if (run != _run) return;
        downloading = null;
        timings = sound.timings;
        _position = _startOf(current);
        await audio.load(
          sound.sound.path,
          startMs: _position,
          speed: speed,
          title: title,
          subtitle: reader.name,
          play: play,
        );
        if (run != _run) return;
        _at = _now;
        state = play ? PlayState.playing : PlayState.paused;
        _poll = Timer.periodic(
          const Duration(milliseconds: 200),
          (_) => look(),
        );
        notifyListeners();
        unawaited(_fetchAhead());
        return;
      } catch (error) {
        if (run != _run) return;
        debugPrint('Cannot play: $error');
        problem =
            '${error is VoiceProblem ? error.message : "That reading couldn't be played."} '
            'Your phone is reading instead.';
        downloading = null;
        timings = null;
      }
    }
    reader = Voice.phone;
    if (play) {
      await _speak(run);
    } else {
      state = PlayState.paused;
      notifyListeners();
    }
  }

  /// Has the next chapter ready, so reading carries straight on.
  Future<void> _fetchAhead() async {
    final next = switch (queue) {
      final entries? => entries.elementAtOrNull(queueAt + 1),
      null when passage == null || !settings.keepReading => null,
      null => repository.adjacent(passage!, 1),
    };
    final store = this.store;
    if (next == null || store == null) return;
    final code = repository.book(next.book).code;
    final voice = Voice.byId(settings.voice).forBook(code);
    if (voice.kind == VoiceKind.phone) return;
    try {
      await store.chapter(voice, code, next.chapter);
    } catch (_) {
      // It is tried again when it is wanted.
    }
  }

  Future<void> _hold() async {
    try {
      await audio?.hold(
        title: title,
        subtitle: _original
            ? '${Voice.phone.name}, in $originalName'
            : Voice.phone.name,
        playing: playing,
      );
    } catch (error) {
      debugPrint('No controls: $error');
    }
  }

  Future<void> _speak(int run) async {
    state = PlayState.playing;
    notifyListeners();
    await _hold();
    try {
      for (var i = current; i <= (_until ?? verses.length - 1); i++) {
        if (run != _run) return;
        current = i;
        _word = null;
        _heldFill = 0;
        _verseAt = _now;
        notifyListeners();
        // A verse with no original in the chapter is read in English.
        final original = _original ? speakableOriginal(verses[i]) : null;
        final text = original ?? verses[i].english;
        if (text.trim().isEmpty) continue;
        await speech.speak(
          text,
          speed: speed,
          voice: original == null ? phoneVoice : null,
          language: original == null
              ? null
              : speechLanguage(verses[i].language),
          // The words said are the original's, not the English on screen.
          onWord: original != null
              ? null
              : (start, end) {
                  if (run != _run) return;
                  _word = (start, end);
                  _wordAt = _now;
                  _heardWords = true;
                },
        );
      }
    } catch (error) {
      debugPrint('Read aloud stopped: $error');
      if (run == _run) {
        problem = "Your phone's voice couldn't read this.";
        state = PlayState.paused;
        notifyListeners();
      }
      return;
    }
    if (run == _run) await _ended();
  }

  /// Takes note of where the recording has got to.
  Future<void> look() async {
    final run = _run;
    if (!recorded || !active || state == PlayState.preparing) return;
    final seen = await audio?.state();
    if (run != _run || seen == null) return;
    _position = seen.position;
    _at = _now;
    length = seen.duration;
    var changed = false;
    final now = seen.playing ? PlayState.playing : PlayState.paused;
    if (now != state) {
      state = now;
      changed = true;
    }
    final spoken = timings?.at(seen.position);
    if (spoken != null) {
      final index = verses.indexWhere((verse) => verse.ord == spoken.ord);
      if (_until case final last? when index > last && seen.playing) {
        await _ended();
        return;
      }
      if (index >= 0 && index != current) {
        current = index;
        changed = true;
      }
    }
    if (changed) notifyListeners();
  }

  /// How many characters of the verse being read have been said, with the
  /// fraction of the way through the next.
  double filled() {
    if (_original) return 0;
    if (!active || verses.isEmpty || state == PlayState.preparing) return 0;
    final characters = verses[current].english.runes.length;
    if (recorded) {
      final verse = timings?.of(verses[current].ord);
      if (verse == null) return 0;
      final done = verse.filled(position);
      // Should the text ever differ from the text that was timed.
      return verse.length == characters
          ? done
          : done / verse.length * characters;
    }
    if (!playing) return _heldFill;
    if (_word case (final start, final end)) {
      return min(end.toDouble(), start + (_now - _wordAt) * speed * 0.018);
    }
    // Some phones do not say which word they are on, so keep an even pace.
    final waited = _now - _verseAt;
    return _heardWords || waited < 1200
        ? 0
        : min(characters.toDouble(), waited * speed * 0.014);
  }

  int _startOf(int index) => index == 0
      // From the top, so the chapter is named.
      ? 0
      : timings?.of(verses[index].ord)?.start ?? 0;

  Future<void> pause() async {
    if (!playing) return;
    if (recorded) {
      _position = position;
      state = PlayState.paused;
      notifyListeners();
      await audio?.pause();
    } else {
      _heldFill = filled();
      _run++;
      state = PlayState.paused;
      notifyListeners();
      await speech.stop();
      await _hold();
    }
  }

  Future<void> resume() async {
    if (state != PlayState.paused) return;
    problem = null;
    if (recorded) {
      _at = _now;
      state = PlayState.playing;
      notifyListeners();
      await audio?.play();
    } else {
      await _speak(++_run);
    }
  }

  Future<void> toggle() => playing ? pause() : resume();

  /// Jumps to the verse at [index].
  Future<void> seekVerse(int index) async {
    if (!active || index < 0 || index >= verses.length) return;
    // Choosing another verse carries on from there.
    if (index != _until) _until = null;
    if (recorded) {
      if (timings == null) return;
      current = index;
      _position = _startOf(index);
      _at = _now;
      notifyListeners();
      await audio?.seek(_position);
    } else {
      final was = state;
      final run = ++_run;
      current = index;
      _heldFill = 0;
      await speech.stop();
      if (run != _run) return;
      if (was == PlayState.paused) {
        notifyListeners();
      } else {
        await _speak(run);
      }
    }
  }

  /// On or back one verse; by fifteen seconds where verses are not timed.
  Future<void> step(int by) async {
    if (!active || state == PlayState.preparing) return;
    if (recorded && timings == null) {
      _position = max(0, position + by * 15000);
      _at = _now;
      notifyListeners();
      await audio?.seek(_position);
    } else if (current + by >= verses.length || current + by < 0) {
      await skipChapter(by);
    } else {
      await seekVerse(current + by);
    }
  }

  Future<void> skipChapter(int by) async {
    if (passage == null) return;
    if (queue case final entries?) {
      final at = queueAt + by;
      if (at >= 0 && at < entries.length) await _playEntry(at);
      return;
    }
    final next = repository.adjacent(passage!, by);
    if (next != null) await start(next);
  }

  Future<void> setSpeed(double value) async {
    final at = position;
    settings.voiceSpeed = value;
    _position = at;
    _at = _now;
    notifyListeners();
    if (recorded) {
      await audio?.setSpeed(speed);
    } else if (playing) {
      await seekVerse(current);
    }
  }

  /// Takes up a voice just chosen, from the verse being read.
  Future<void> changeVoice() async {
    if (!active) {
      notifyListeners();
      return;
    }
    await _begin(passage!, from: current, play: state != PlayState.paused);
  }

  /// Pauses after [time]; null turns the timer off.
  void sleepAfter(Duration? time) {
    _sleep?.cancel();
    stopAtEnd = false;
    sleepAt = time == null ? null : DateTime.now().add(time);
    if (time != null) {
      _sleep = Timer(time, () {
        sleepAt = null;
        pause();
      });
    }
    notifyListeners();
  }

  void sleepAtChapterEnd() {
    sleepAfter(null);
    stopAtEnd = true;
    notifyListeners();
  }

  Future<void> _ended() async {
    if (passage case final done? when _until == null) onFinished?.call(done);
    if (queue case final entries?) {
      return stopAtEnd || queueAt + 1 >= entries.length
          ? stop()
          : _playEntry(queueAt + 1);
    }
    final next = passage == null || stopAtEnd || !settings.keepReading
        ? null
        : repository.adjacent(passage!, 1);
    if (next == null) return stop();
    await start(next);
  }

  void _command(String command) {
    switch (command) {
      case 'play':
        resume();
      case 'pause':
        pause();
      case 'next':
        skipChapter(1);
      case 'previous':
        skipChapter(-1);
      case 'stop':
        stop();
      case 'ended':
        if (recorded && playing) _ended();
    }
  }

  /// Ends whatever sound there is, keeping the place.
  Future<void> _quiet() async {
    _poll?.cancel();
    _poll = null;
    try {
      await speech.stop();
      if (recorded && active) await audio?.pause();
    } catch (error) {
      debugPrint('Could not stop: $error');
    }
  }

  Future<void> stop() async {
    final was = active;
    _run++;
    _poll?.cancel();
    _poll = null;
    _sleep?.cancel();
    sleepAt = null;
    stopAtEnd = false;
    state = PlayState.idle;
    passage = null;
    queue = null;
    _until = null;
    downloading = null;
    notifyListeners();
    if (!was) return;
    try {
      await speech.stop();
      await audio?.stop();
    } catch (error) {
      debugPrint('Could not stop: $error');
    }
  }

  @override
  void dispose() {
    _run++;
    _poll?.cancel();
    _sleep?.cancel();
    if (active) {
      speech.stop();
      audio?.stop();
    }
    super.dispose();
  }
}
