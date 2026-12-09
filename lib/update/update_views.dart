import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../ui/panels.dart';
import 'changelog.dart';
import 'update_install.dart';
import 'updates.dart';
import '../ui/gallery.dart';

/// The changelog as panels, split into what is new to this phone and the rest.
List<Widget> changelogSections(
  BuildContext context,
  List<Release> releases,
  String installed,
) {
  final newer = [
    for (final release in releases)
      if (isNewerVersion(release.version, installed)) release,
  ];
  final older = [
    for (final release in releases)
      if (!isNewerVersion(release.version, installed)) release,
  ];
  final theme = Theme.of(context);
  Widget panel(Release release) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Panel(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Version ${release.version}'
                '${release.version == installed ? '  ·  on this phone' : ''}',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontFamily: 'Spectral',
                  color: theme.colorScheme.primary,
                ),
              ),
              for (final change in release.changes)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('•  '),
                      Expanded(child: Text(change)),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  );
  return [
    if (newer.isNotEmpty) ...[
      const SectionLabel('New for you'),
      for (final release in newer) panel(release),
    ],
    if (older.isNotEmpty) ...[
      SectionLabel(newer.isEmpty ? 'All versions' : 'Earlier versions'),
      for (final release in older) panel(release),
    ],
  ];
}

/// The history bundled with this version, readable without a connection.
class ChangelogScreen extends StatefulWidget {
  const ChangelogScreen({super.key, required this.installed});

  final String installed;

  @override
  State<ChangelogScreen> createState() => _ChangelogScreenState();
}

class _ChangelogScreenState extends State<ChangelogScreen> {
  late final text = rootBundle.loadString('CHANGELOG.md');

  @override
  Widget build(BuildContext context) {
    return GalleryScaffold(
      title: "What's new",
      body: FutureBuilder<String>(
        future: text,
        builder: (context, loaded) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
          children: loaded.hasData
              ? changelogSections(
                  context,
                  parseChangelog(loaded.data!),
                  widget.installed,
                )
              : const [],
        ),
      ),
    );
  }
}

/// The message about a newer version. Nothing here is required.
Future<void> showUpdate(BuildContext context, Updates updates, Update update) {
  updates.seen(update);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => UpdateSheet(updates: updates, update: update),
  );
}

class UpdateSheet extends StatefulWidget {
  const UpdateSheet({super.key, required this.updates, required this.update});

  final Updates updates;
  final Update update;

  @override
  State<UpdateSheet> createState() => _UpdateSheetState();
}

class _UpdateSheetState extends State<UpdateSheet> {
  Update get update => widget.update;
  UpdateInstall? get installer => widget.updates.installer;

  /// Downloads, then goes straight on to installing if the sheet is still
  /// open. Closed, the download carries on and Today says when it is ready.
  Future<void> _start(UpdateInstall installer) async {
    if (await installer.download(update) && mounted) await installer.install();
  }

  Future<void> _inBrowser() async {
    var opened = false;
    try {
      opened = await launchUrl(
        update.download,
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {}
    if (opened || !mounted) return;
    await Clipboard.setData(ClipboardData(text: update.download.toString()));
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Could not open the browser'),
        content: const Text(
          'The download address was copied. Paste it into your browser.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  List<Widget> _actions(UpdateInstall installer) {
    final error = Theme.of(context).colorScheme.error;
    return [
      if (installer.problem case final problem?)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            problem,
            textAlign: TextAlign.center,
            style: TextStyle(color: error),
          ),
        ),
      switch (installer.stage) {
        Stage.idle => FilledButton.icon(
          icon: const Icon(Icons.download),
          label: Text('Download and install (${megabytes(update.size)} MB)'),
          onPressed: () => _start(installer),
        ),
        Stage.downloading => Column(
          children: [
            LinearProgressIndicator(value: installer.received / installer.size),
            const SizedBox(height: 8),
            Text(
              'Downloading ${megabytes(installer.received)} of '
              '${megabytes(installer.size)} MB',
            ),
            TextButton(
              onPressed: installer.cancel,
              child: const Text('Cancel download'),
            ),
          ],
        ),
        Stage.ready || Stage.installing => FilledButton.icon(
          icon: const Icon(Icons.system_update),
          label: const Text('Install'),
          onPressed: installer.install,
        ),
      },
      if (installer.problem != null)
        TextButton(
          onPressed: _inBrowser,
          child: const Text('Download in the browser instead'),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final updates = widget.updates;
    return FractionallySizedBox(
      heightFactor: 0.9,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Version ${update.version} is ready',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontFamily: 'Spectral',
                  ),
                ),
                const SizedBox(height: 4),
                Text('You have ${updates.installed}. Updating is optional.'),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              children: changelogSections(
                context,
                update.releases,
                updates.installed,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: ListenableBuilder(
              listenable: installer ?? updates,
              builder: (context, _) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (installer case final installer?)
                    ..._actions(installer)
                  else
                    FilledButton.icon(
                      icon: const Icon(Icons.download),
                      label: const Text('Download in the browser'),
                      onPressed: _inBrowser,
                    ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      TextButton(
                        onPressed: () {
                          installer?.cancel();
                          updates.skip();
                          Navigator.of(context).pop();
                        },
                        child: const Text('Skip this version'),
                      ),
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Later'),
                      ),
                    ],
                  ),
                  Text(
                    'Android asks you to confirm, and the first time to allow '
                    'installs from Branded 4 Life. Your notes stay.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

int megabytes(int bytes) => (bytes / 1000000).round();

/// What Today says under the new version, as the download goes along.
String updateStatus(UpdateInstall? installer) => switch (installer?.stage) {
  Stage.downloading =>
    'Downloading ${megabytes(installer!.received)} of '
        '${megabytes(installer.size)} MB',
  Stage.ready || Stage.installing => 'Downloaded. Tap to install.',
  _ => "See what's new. Updating is optional.",
};

/// The update choices on the About page.
class UpdateSettings extends StatefulWidget {
  const UpdateSettings({super.key, required this.updates});

  final Updates updates;

  @override
  State<UpdateSettings> createState() => _UpdateSettingsState();
}

class _UpdateSettingsState extends State<UpdateSettings> {
  var looking = false;
  Checked? result;

  Future<void> _check() async {
    setState(() => looking = true);
    final found = await widget.updates.check();
    if (!mounted) return;
    setState(() {
      looking = false;
      result = found;
    });
    final update = widget.updates.latest;
    if (update != null) await showUpdate(context, widget.updates, update);
  }

  @override
  Widget build(BuildContext context) {
    final updates = widget.updates;
    return ListenableBuilder(
      listenable: updates,
      builder: (context, _) => Column(
        children: [
          ListTile(
            title: const Text('Check for updates'),
            subtitle: Text(
              looking
                  ? 'Looking…'
                  : switch (result) {
                      Checked.failed =>
                        'Could not check. The app works fine without it.',
                      Checked.current => 'You have the latest version.',
                      _ =>
                        updates.latest == null
                            ? 'Needs the internet'
                            : 'Version ${updates.latest!.version} is ready',
                    },
            ),
            trailing: const Icon(Icons.refresh),
            onTap: looking ? null : _check,
          ),
          SwitchListTile(
            title: const Text('Check by itself'),
            subtitle: const Text(
              'About once a day, when there is internet, the app asks GitHub '
              'whether there is a newer version. Your notes and what you type '
              'are not sent. GitHub sees your internet address, as any '
              'website does.',
            ),
            value: updates.automatic,
            onChanged: (value) => updates.automatic = value,
          ),
        ],
      ),
    );
  }
}
