import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'about_screen.dart';

const sourceAddress = 'https://github.com/GhostKrampus/Gecko-Bible';

/// Keep in step with the version in pubspec.yaml.
const appVersion = '0.11.0';

/// Who made the app and where its source is.
class AppInfoScreen extends StatelessWidget {
  const AppInfoScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('About')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Gecko Bible',
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineMedium?.copyWith(
              fontFamily: 'Spectral',
              color: theme.colorScheme.primary,
            ),
          ),
          const Text('Version $appVersion', textAlign: TextAlign.center),
          const SizedBox(height: 20),
          const Text(
            'Made by GhostKrampus.\n\n'
            'An offline study Bible with the books most Bibles leave out. '
            'It is free. Your notes and what you type stay on your phone.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          const Text('Find the source on GitHub:', textAlign: TextAlign.center),
          const SelectableText(sourceAddress, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          FilledButton.icon(
            icon: const Icon(Icons.open_in_new),
            label: const Text('Open on GitHub'),
            onPressed: () => launchUrl(
              Uri.parse(sourceAddress),
              mode: LaunchMode.externalApplication,
            ),
          ),
          TextButton.icon(
            icon: const Icon(Icons.copy),
            label: const Text('Copy address'),
            onPressed: () =>
                Clipboard.setData(const ClipboardData(text: sourceAddress)),
          ),
          const Divider(height: 32),
          ListTile(
            title: const Text('Sources and credits'),
            subtitle: const Text('Where every text and data set comes from'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const AboutScreen()),
            ),
          ),
        ],
      ),
    );
  }
}
