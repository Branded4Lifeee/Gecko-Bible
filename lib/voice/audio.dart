import 'package:flutter/services.dart';

/// Where the player is.
class AudioState {
  const AudioState({
    required this.position,
    required this.duration,
    required this.playing,
  });

  final int position;
  final int duration;
  final bool playing;
}

/// Plays a sound file with the phone's own player, which carries on with the
/// screen off and shows its controls with the notifications.
abstract class AudioOut {
  Future<void> load(
    String path, {
    required int startMs,
    required double speed,
    required String title,
    required String subtitle,
    required bool play,
  });
  Future<void> play();
  Future<void> pause();
  Future<void> seek(int ms);
  Future<void> setSpeed(double speed);
  Future<void> stop();
  Future<AudioState?> state();

  /// Keeps the app awake, with controls, while the phone's voice reads.
  Future<void> hold({
    required String title,
    required String subtitle,
    required bool playing,
  });

  /// "play", "pause", "next", "previous", "stop" or "ended".
  set onCommand(void Function(String command) listener);
}

/// Talks to android_kotlin/Playback.kt.
class AndroidAudio implements AudioOut {
  static const _channel = MethodChannel('gecko/audio');

  @override
  Future<void> load(
    String path, {
    required int startMs,
    required double speed,
    required String title,
    required String subtitle,
    required bool play,
  }) => _channel.invokeMethod('load', {
    'path': path,
    'start': startMs,
    'speed': speed,
    'title': title,
    'subtitle': subtitle,
    'play': play,
  });

  @override
  Future<void> play() => _channel.invokeMethod('play');

  @override
  Future<void> pause() => _channel.invokeMethod('pause');

  @override
  Future<void> seek(int ms) => _channel.invokeMethod('seek', {'ms': ms});

  @override
  Future<void> setSpeed(double speed) =>
      _channel.invokeMethod('speed', {'speed': speed});

  @override
  Future<void> stop() => _channel.invokeMethod('stop');

  @override
  Future<AudioState?> state() async {
    final map = await _channel.invokeMapMethod<String, Object?>('state');
    if (map == null) return null;
    return AudioState(
      position: map['position'] as int,
      duration: map['duration'] as int,
      playing: map['playing'] as bool,
    );
  }

  @override
  Future<void> hold({
    required String title,
    required String subtitle,
    required bool playing,
  }) => _channel.invokeMethod('hold', {
    'title': title,
    'subtitle': subtitle,
    'playing': playing,
  });

  @override
  set onCommand(void Function(String command) listener) =>
      _channel.setMethodCallHandler((call) async {
        if (call.method == 'command') listener(call.arguments as String);
      });
}
