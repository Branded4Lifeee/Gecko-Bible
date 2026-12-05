import 'dart:async';

import 'package:flutter/foundation.dart';

import '../settings.dart';
import '../voice/audio.dart';
import 'directory.dart';
import 'station.dart';

enum RadioState { idle, connecting, playing, paused, failed }

/// Plays one station and carries on wherever the reader goes.
class RadioPlayer extends ChangeNotifier {
  RadioPlayer({
    required this.audio,
    required this.settings,
    required this.directory,
    required this.blocked,
    this.beforePlay,
    this.patience = const Duration(seconds: 3),
  }) {
    audio.onRadio = _event;
  }

  final AudioOut audio;
  final Settings settings;
  final RadioDirectory directory;

  /// Whether radio is off where this phone is.
  final bool Function() blocked;

  /// Ends any reading aloud, so that only one thing is heard.
  final Future<void> Function()? beforePlay;

  /// How long to wait before the first new try at a lost station.
  final Duration patience;

  Station? station;
  var state = RadioState.idle;

  /// Something to tell the listener, or null.
  String? problem;

  /// The stations next and previous move through.
  List<Station> lineup = const [];

  /// The directory's last answer, kept while the app is open.
  List<Station>? stations;

  var _run = 0;
  var _tries = 0;
  Timer? _retry;

  bool get active => state != RadioState.idle;

  /// Playing or about to.
  bool get playing =>
      state == RadioState.playing || state == RadioState.connecting;

  Future<List<Station>> load() async =>
      stations = await directory.christianStations();

  /// Plays [next]; [among] are the stations around it.
  Future<void> play(Station next, {List<Station>? among}) async {
    if (blocked()) return;
    if (among != null) lineup = List.of(among);
    settings.radioLast = next;
    unawaited(directory.chosen(next));
    await _start(next);
  }

  Future<void> _start(Station next) async {
    final run = ++_run;
    _retry?.cancel();
    _tries = 0;
    station = next;
    state = RadioState.connecting;
    problem = null;
    notifyListeners();
    await beforePlay?.call();
    if (run == _run) await _connect(run);
  }

  Future<void> _connect(int run) async {
    try {
      await audio.stream(
        station!.url,
        title: station!.name,
        subtitle: 'Christian radio',
      );
    } catch (error) {
      debugPrint('Radio: $error');
      if (run == _run) _lost();
    }
  }

  /// The stream broke off: try again a few times before giving up.
  void _lost() {
    final run = _run;
    _retry?.cancel();
    if (_tries < 3) {
      _tries++;
      state = RadioState.connecting;
      _retry = Timer(patience * _tries, () {
        if (run == _run) _connect(run);
      });
    } else {
      state = RadioState.failed;
      problem = "Couldn't play this. Check your connection or try another.";
      unawaited(audio.pause());
    }
    notifyListeners();
  }

  /// From the phone's player and the controls among the notifications.
  void _event(String event) {
    if (!active) return;
    switch (event) {
      case 'playing' when playing:
        _tries = 0;
        state = RadioState.playing;
        notifyListeners();
      case 'buffering' when state == RadioState.playing:
        state = RadioState.connecting;
        notifyListeners();
      case 'error' || 'ended' when playing:
        _lost();
      case 'play':
        resume();
      case 'pause':
        pause();
      case 'next':
        skip(1);
      case 'previous':
        skip(-1);
      case 'stop':
        stop();
    }
  }

  /// A broadcast can't be held, so pausing hangs up and playing joins again.
  Future<void> pause() async {
    if (!playing) return;
    _run++;
    _retry?.cancel();
    state = RadioState.paused;
    notifyListeners();
    await audio.pause();
  }

  Future<void> resume() async {
    final last = station;
    if (playing || !active || last == null || blocked()) return;
    await _start(last);
  }

  Future<void> toggle() => playing ? pause() : resume();

  /// On or back one station, going round at the ends.
  Future<void> skip(int by) async {
    if (!active || lineup.isEmpty) return;
    final at = lineup.indexWhere((each) => each.id == station?.id);
    await play(lineup[((at < 0 ? 0 : at) + by) % lineup.length]);
  }

  Future<void> stop() async {
    if (!active) return;
    _run++;
    _retry?.cancel();
    state = RadioState.idle;
    problem = null;
    notifyListeners();
    await audio.stop();
  }

  /// Reading aloud is starting and will take over the sound: only hang up.
  void yieldToReading() {
    if (!active) return;
    final was = playing;
    _run++;
    _retry?.cancel();
    state = RadioState.idle;
    problem = null;
    notifyListeners();
    if (was) unawaited(audio.pause());
  }

  @override
  void dispose() {
    _run++;
    _retry?.cancel();
    if (active) audio.stop();
    super.dispose();
  }
}
