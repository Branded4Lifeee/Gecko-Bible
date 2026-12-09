import 'package:flutter/material.dart';

import '../data/bible_repository.dart';
import '../settings.dart';

class DisplaySheet extends StatelessWidget {
  const DisplaySheet({
    super.key,
    required this.settings,
    this.translations = Translation.values,
  });

  final Settings settings;

  /// The older translations on offer where the phone is.
  final List<Translation> translations;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) => ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          SwitchListTile(
            title: const Text('Reading focus'),
            subtitle: const Text(
              'Just the words: no original language, other translation, '
              'art, footnote marks or map',
            ),
            value: settings.focusReading,
            onChanged: (value) => settings.focusReading = value,
          ),
          SwitchListTile(
            title: const Text('Original language'),
            subtitle: const Text('Hebrew, Aramaic or Greek under each verse'),
            value: settings.showOriginal,
            onChanged: (value) => settings.showOriginal = value,
          ),
          ListTile(
            title: const Text('Another translation'),
            subtitle: Text(
              translations.length == Translation.values.length
                  ? 'Under each verse of the Old and New Testament'
                  : 'Under each verse of the Old and New Testament. The King '
                        "James isn't offered in the United Kingdom for now.",
            ),
          ),
          Wrap(
            spacing: 8,
            children: [
              for (final each in [null, ...translations])
                ChoiceChip(
                  label: Text(each?.title ?? 'None'),
                  selected: each == null
                      ? !translations.contains(settings.beside)
                      : settings.beside == each,
                  onSelected: (_) => settings.beside = each,
                ),
            ],
          ),
          SwitchListTile(
            title: const Text('Art beside the text'),
            subtitle: const Text('Engravings next to what they picture'),
            value: settings.showArt,
            onChanged: (value) => settings.showArt = value,
          ),
          SwitchListTile(
            title: const Text('Footnote marks'),
            subtitle: const Text('Tap a small letter to read the note'),
            value: settings.showNotes,
            onChanged: (value) => settings.showNotes = value,
          ),
          SwitchListTile(
            title: const Text('Mark chapters read'),
            subtitle: const Text('When you reach the end of one'),
            value: settings.autoRead,
            onChanged: (value) => settings.autoRead = value,
          ),
          const ListTile(title: Text('Typeface')),
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: const Text('Classic'),
                selected: settings.readingFont == ReadingFont.classic,
                onSelected: (_) => settings.readingFont = ReadingFont.classic,
              ),
              ChoiceChip(
                label: const Text('Easy to read'),
                selected: settings.readingFont == ReadingFont.clear,
                onSelected: (_) => settings.readingFont = ReadingFont.clear,
              ),
            ],
          ),
          const ListTile(title: Text('Line spacing')),
          Wrap(
            spacing: 8,
            children: [
              for (final (label, value) in [
                ('Standard', Settings.lineSpacings[0]),
                ('Roomy', Settings.lineSpacings[1]),
                ('Extra roomy', Settings.lineSpacings[2]),
              ])
                ChoiceChip(
                  label: Text(label),
                  selected: settings.lineSpacing == value,
                  onSelected: (_) => settings.lineSpacing = value,
                ),
            ],
          ),
          const ListTile(title: Text('Text size')),
          Slider(
            min: Settings.minTextSize,
            max: Settings.maxTextSize,
            divisions: 10,
            label: '${settings.textSize.round()}',
            value: settings.textSize,
            onChanged: (value) => settings.textSize = value,
          ),
          Wrap(
            spacing: 8,
            children: [
              for (final appearance in Appearance.values)
                ChoiceChip(
                  label: Text(appearance.name),
                  selected: settings.appearance == appearance,
                  onSelected: (_) => settings.appearance = appearance,
                ),
            ],
          ),
        ],
      ),
    );
  }
}
