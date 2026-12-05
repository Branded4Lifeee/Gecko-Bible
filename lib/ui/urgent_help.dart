import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'helplines.dart';

/// Shown wherever someone's words suggest they may be in danger. The line
/// offered follows the country the phone is set to, and names it, since that
/// setting is not always where the person is.
class UrgentHelpCard extends StatelessWidget {
  const UrgentHelpCard({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final local = helplineFor(
      View.of(context).platformDispatcher.locale.countryCode,
    );
    return Card(
      color: theme.colorScheme.secondaryContainer,
      margin: const EdgeInsets.only(top: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'If you might hurt yourself or you are in danger, please reach '
              'a person now. Telling someone near you helps too.',
              style: TextStyle(color: theme.colorScheme.onSurface),
            ),
            const SizedBox(height: 12),
            if (local != null) ...[
              Text(
                'In ${_the(local.country)}: ${local.service}',
                style: TextStyle(color: theme.colorScheme.onSurface),
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                icon: const Icon(Icons.call),
                label: Text('Call ${local.number}'),
                onPressed: () => launchUrl(local.dial),
              ),
              const SizedBox(height: 8),
            ],
            Text(
              local == null
                  ? 'Call your local emergency number.'
                  : 'If you are somewhere else, or it does not connect, call '
                        'your local emergency number.',
              style: TextStyle(color: theme.colorScheme.onSurface),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  showDragHandle: true,
                  isScrollControlled: true,
                  useSafeArea: true,
                  builder: (_) => const _Countries(),
                ),
                child: const Text('Lines in other countries'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _the(String country) =>
      country.startsWith('United') ? 'the $country' : country;
}

class _Countries extends StatelessWidget {
  const _Countries();

  @override
  Widget build(BuildContext context) {
    return ListView(
      shrinkWrap: true,
      children: [
        ListTile(
          title: const Text('Another country'),
          subtitle: const Text('findahelpline.com (needs the internet)'),
          trailing: const Icon(Icons.open_in_new),
          onTap: () => launchUrl(
            helplineDirectory,
            mode: LaunchMode.externalApplication,
          ),
        ),
        for (final line in helplines)
          ListTile(
            title: Text('${line.country}  ·  ${line.number}'),
            subtitle: Text(line.service),
            trailing: const Icon(Icons.call),
            onTap: () => launchUrl(line.dial),
          ),
      ],
    );
  }
}
