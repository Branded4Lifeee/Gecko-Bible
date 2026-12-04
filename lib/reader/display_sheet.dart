import 'package:flutter/material.dart';

import '../settings.dart';

class DisplaySheet extends StatelessWidget {
  const DisplaySheet({super.key, required this.settings});

  final Settings settings;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) => ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          SwitchListTile(
            title: const Text('Original language'),
            subtitle: const Text('Hebrew, Aramaic or Greek under each verse'),
            value: settings.showOriginal,
            onChanged: (value) => settings.showOriginal = value,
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
