import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// One of the voices installed on the phone.
class PhoneVoice {
  const PhoneVoice(this.name, this.locale);

  final String name;
  final String locale;
}

/// The phone's own reading voice.
abstract class Speech {
  /// Completes when [text] has been said or [stop] is called. [onWord] is told
  /// which characters are being said, where the phone knows.
  Future<void> speak(
    String text, {
    required double speed,
    PhoneVoice? voice,
    void Function(int start, int end)? onWord,
  });
  Future<void> stop();

  /// English voices that work without a connection.
  Future<List<PhoneVoice>> voices();
}

class PhoneSpeech implements Speech {
  FlutterTts? _tts;
  void Function(int start, int end)? _onWord;

  FlutterTts get _engine {
    if (_tts case final tts?) return tts;
    final tts = _tts = FlutterTts();
    tts.setProgressHandler(
      (text, start, end, word) => _onWord?.call(start, end),
    );
    return tts;
  }

  @override
  Future<void> speak(
    String text, {
    required double speed,
    PhoneVoice? voice,
    void Function(int start, int end)? onWord,
  }) async {
    final tts = _engine;
    await tts.awaitSpeakCompletion(true);
    // The plugin's half is the phone's normal pace.
    await tts.setSpeechRate(speed / 2);
    if (voice != null) {
      await tts.setVoice({'name': voice.name, 'locale': voice.locale});
    }
    _onWord = onWord;
    await tts.speak(text);
  }

  @override
  Future<void> stop() async {
    _onWord = null;
    await _tts?.stop();
  }

  @override
  Future<List<PhoneVoice>> voices() async {
    try {
      final all = await _engine.getVoices as List;
      return [
        for (final voice in all.cast<Map>())
          if ('${voice['locale']}'.toLowerCase().startsWith('en') &&
              voice['network_required'] != '1' &&
              !'${voice['features']}'.contains('notInstalled'))
            PhoneVoice('${voice['name']}', '${voice['locale']}'),
      ]..sort(
        (a, b) => '${a.locale}${a.name}'.compareTo('${b.locale}${b.name}'),
      );
    } catch (error) {
      debugPrint('No voices listed: $error');
      return const [];
    }
  }
}
