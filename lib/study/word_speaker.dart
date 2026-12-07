import 'package:flutter/material.dart';

import '../data/bible_repository.dart';
import '../voice/original_speech.dart';

/// A speaker button that says one Hebrew or Greek word aloud.
class WordSpeaker extends StatelessWidget {
  const WordSpeaker({
    super.key,
    required this.text,
    required this.language,
    required this.guide,
    this.tooltip = 'Hear this word',
  });

  /// The word as written, in Hebrew or Greek.
  final String text;
  final OriginalLanguage language;

  /// The English sound guide, said where the phone has no voice for [language].
  final String guide;
  final String tooltip;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    icon: const Icon(Icons.volume_up_outlined),
    visualDensity: VisualDensity.compact,
    onPressed: () async {
      final messenger = ScaffoldMessenger.of(context);
      final heard = await wordVoice.say(
        text: text,
        language: language,
        guide: guide,
      );
      if (heard == Heard.guide) {
        final name = language == OriginalLanguage.greek ? 'Greek' : 'Hebrew';
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                'Your phone has no $name voice yet, so this is the English '
                'sound guide. You can add one in the phone\'s text-to-speech '
                'settings.',
              ),
            ),
          );
      }
    },
  );
}
