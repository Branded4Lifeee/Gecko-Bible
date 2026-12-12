import 'package:flutter/material.dart';

import '../data/bible_repository.dart';
import '../settings.dart';
import '../i18n/i18n.dart';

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
            title: Text(t('Reading focus')),
            subtitle: Text(
              t(
                'Just the words: no original language, other translation, art, footnote marks or map',
              ),
            ),
            value: settings.focusReading,
            onChanged: (value) => settings.focusReading = value,
          ),
          SwitchListTile(
            title: Text(t('Original language')),
            subtitle: Text(t('Hebrew, Aramaic or Greek under each verse')),
            value: settings.showOriginal,
            onChanged: (value) => settings.showOriginal = value,
          ),
          ListTile(
            title: Text(t('Another translation')),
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
                  label: Text(each?.title ?? t('None')),
                  selected: each == null
                      ? !translations.contains(settings.beside)
                      : settings.beside == each,
                  onSelected: (_) => settings.beside = each,
                ),
            ],
          ),
          SwitchListTile(
            title: Text(t('Art beside the text')),
            subtitle: Text(t('Engravings next to what they picture')),
            value: settings.showArt,
            onChanged: (value) => settings.showArt = value,
          ),
          SwitchListTile(
            title: Text(t('Footnote marks')),
            subtitle: Text(t('Tap a small letter to read the note')),
            value: settings.showNotes,
            onChanged: (value) => settings.showNotes = value,
          ),
          SwitchListTile(
            title: Text(t('Mark chapters read')),
            subtitle: Text(t('When you reach the end of one')),
            value: settings.autoRead,
            onChanged: (value) => settings.autoRead = value,
          ),
          ListTile(title: Text(t('Typeface'))),
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: Text(t('Classic')),
                selected: settings.readingFont == ReadingFont.classic,
                onSelected: (_) => settings.readingFont = ReadingFont.classic,
              ),
              ChoiceChip(
                label: Text(t('Easy to read')),
                selected: settings.readingFont == ReadingFont.clear,
                onSelected: (_) => settings.readingFont = ReadingFont.clear,
              ),
            ],
          ),
          SwitchListTile(
            title: Text(t('Wider letters and words')),
            subtitle: Text(t('More room between letters, for easier reading')),
            value: settings.widerLetters,
            onChanged: (value) => settings.widerLetters = value,
          ),
          SwitchListTile(
            title: Text(t('Reading ruler')),
            subtitle: Text(
              t(
                'A band across the line you touch, with the lines around it dimmed',
              ),
            ),
            value: settings.readingRuler,
            onChanged: (value) => settings.readingRuler = value,
          ),
          ListTile(title: Text(t('Line spacing'))),
          Wrap(
            spacing: 8,
            children: [
              for (final (label, value) in [
                (t('Standard'), Settings.lineSpacings[0]),
                (t('Roomy'), Settings.lineSpacings[1]),
                (t('Extra roomy'), Settings.lineSpacings[2]),
              ])
                ChoiceChip(
                  label: Text(label),
                  selected: settings.lineSpacing == value,
                  onSelected: (_) => settings.lineSpacing = value,
                ),
            ],
          ),
          ListTile(
            title: Text(t('Text size')),
            subtitle: Text(t('Up to large print')),
          ),
          Slider(
            min: Settings.minTextSize,
            max: Settings.maxTextSize,
            divisions: 13,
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
