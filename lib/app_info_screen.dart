import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'about_screen.dart';
import 'ui/gallery.dart';
import 'update/update_views.dart';
import 'update/updates.dart';

const sourceAddress = 'https://github.com/GhostKrampus/Gecko-Bible';

/// Keep both in step with the version in pubspec.yaml.
const appVersion = '0.37.0';
const appBuild = 41;

/// Who made the app and where its source is.
class AppInfoScreen extends StatelessWidget {
  const AppInfoScreen({super.key, this.updates});

  final Updates? updates;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GalleryScaffold(
      title: 'About',
      art: heroArt(93),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          MediaQuery.paddingOf(context).bottom + 24,
        ),
        children: [
          Center(
            child: ExcludeSemantics(
              child: Image.asset('assets/brand/mark.webp', height: 132),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Branded 4 Life Study Bible',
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
            title: const Text("What's new"),
            subtitle: const Text('What changed in each version'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const ChangelogScreen(installed: appVersion),
              ),
            ),
          ),
          if (updates case final updates?) UpdateSettings(updates: updates),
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
