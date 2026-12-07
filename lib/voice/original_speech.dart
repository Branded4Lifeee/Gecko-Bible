import 'package:flutter/foundation.dart';

import '../data/bible_repository.dart';
import '../study/greek_sound.dart';
import 'speech.dart';

/// Hebrew or Aramaic written the way a phone's Hebrew voice reads it: the
/// letters alone, the vowel points, accents and the sof pasuq taken out and the
/// maqaf, which joins words, made a space.
///
/// Voices are made for the Hebrew of today, which is written without points.
String speakableHebrew(String text) => text
    .replaceAll('־', ' ')
    .replaceAll(RegExp('[֑-ׇ]'), '')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

/// The text of [verse]'s original, ready for a phone voice, or null.
String? speakableOriginal(Verse verse) {
  final text = verse.original;
  if (text == null || text.trim().isEmpty) return null;
  final said = verse.language == OriginalLanguage.greek
      ? speakableGreek(text)
      : speakableHebrew(text);
  return said.isEmpty ? null : said;
}

/// The locale a phone needs to read [language]. Aramaic is written in Hebrew
/// letters and is read by the Hebrew voice, which says it as Hebrew.
String speechLanguage(OriginalLanguage? language) =>
    language == OriginalLanguage.greek ? 'el-GR' : 'he-IL';

/// What a spoken word was said in.
enum Heard {
  /// The phone's own Hebrew or Greek voice.
  original,

  /// The English sound guide, because the phone has no such voice.
  guide,
}

/// Says single Hebrew and Greek words, so that they can be heard.
class WordVoice {
  WordVoice(this.speech);

  Speech speech;

  /// Says [text], a word of [language], in the phone's voice for it. Where the
  /// phone has none, says [guide] instead, in English sounds.
  Future<Heard> say({
    required String text,
    required OriginalLanguage? language,
    required String guide,
    double speed = 1,
  }) async {
    final locale = speechLanguage(language);
    final said = language == OriginalLanguage.greek
        ? speakableGreek(text)
        : speakableHebrew(text);
    await speech.stop();
    if (said.isNotEmpty && await speech.canSpeak(locale)) {
      try {
        await speech.speak(said, speed: speed, language: locale);
        return Heard.original;
      } catch (error) {
        debugPrint('Word not said in $locale: $error');
      }
    }
    await sayGuide(guide, speed: speed);
    return Heard.guide;
  }

  /// Says an English sound guide such as "beh-reh-SHEET". It is said in lower
  /// case, so that a voice does not spell out the capitals.
  Future<void> sayGuide(String guide, {double speed = 1}) async {
    final plain = guide.split('  (').first.toLowerCase();
    if (plain.isEmpty) return;
    await speech.stop();
    try {
      await speech.speak(plain, speed: speed);
    } catch (error) {
      debugPrint('Guide not said: $error');
    }
  }
}

/// The one voice that says single words.
final wordVoice = WordVoice(PhoneSpeech());
