import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// Reads verses one after another with the phone's own voice.
class ReadAloud extends ChangeNotifier {
  FlutterTts? _voice;
  var _run = 0;

  /// Position in the list being read, or null when silent.
  int? current;

  bool get speaking => current != null;

  Future<void> start(List<String> texts, {int from = 0}) async {
    final run = ++_run;
    final voice = _voice ??= FlutterTts();
    try {
      await voice.stop();
      await voice.awaitSpeakCompletion(true);
      for (var i = from; i < texts.length && run == _run; i++) {
        current = i;
        notifyListeners();
        await voice.speak(texts[i]);
      }
    } catch (error) {
      // No speech engine on this phone.
      debugPrint('Read aloud failed: $error');
    }
    if (run == _run) {
      current = null;
      notifyListeners();
    }
  }

  void stop() {
    if (!speaking) return;
    _run++;
    current = null;
    _voice?.stop();
    notifyListeners();
  }

  @override
  void dispose() {
    _run++;
    _voice?.stop();
    super.dispose();
  }
}
