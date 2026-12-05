import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'data/backup.dart';
import 'data/bible_repository.dart';
import 'data/user_data.dart';
import 'device/device.dart';
import 'settings.dart';
import 'study/mark_bar.dart';

enum _Backup {
  save('Save a backup file'),
  open('Restore from a file'),
  copy('Copy a backup as text'),
  paste('Restore from copied text');

  const _Backup(this.title);

  final String title;

  bool get needsDevice => this == save || this == open;
}

/// Every highlight, bookmark and note. Pops with the chosen [Passage].
class MarksScreen extends StatelessWidget {
  const MarksScreen({
    super.key,
    required this.repository,
    required this.userData,
    required this.settings,
  });

  final BibleRepository repository;
  final UserData userData;
  final Settings settings;

  Future<void> _backUp(
    BuildContext context,
    _Backup how,
    Device? device,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    void say(String message) =>
        messenger.showSnackBar(SnackBar(content: Text(message)));
    try {
      switch (how) {
        case _Backup.copy:
          final text = makeBackup(userData, settings);
          await Clipboard.setData(ClipboardData(text: text));
          say('Backup copied. Paste it somewhere safe, such as email.');
        case _Backup.save:
          final day = DateTime.now().toIso8601String().substring(0, 10);
          final saved = await device!.saveFile(
            'gecko-bible-backup-$day.json',
            makeBackup(userData, settings),
          );
          if (saved) say('Backup saved.');
        case _Backup.paste:
          final copied = await Clipboard.getData(Clipboard.kTextPlain);
          say(_restore(copied?.text ?? ''));
        case _Backup.open:
          final text = await device!.openFile();
          if (text != null) say(_restore(text));
      }
    } on FormatException {
      say(
        how == _Backup.open
            ? 'That file is not a Gecko Bible backup.'
            : 'Copy a Gecko Bible backup first, then restore.',
      );
    } on PlatformException {
      say('The phone could not use that file.');
    }
  }

  String _restore(String text) {
    final got = restoreBackup(text, userData, settings);
    String many(int count, String name) =>
        '$count $name${count == 1 ? '' : 's'}';
    return 'Restored ${[many(got.marks, 'mark'), if (got.plans > 0) many(got.plans, 'reading plan'), if (got.lists > 0) many(got.lists, 'reading list')].join(', ')}.';
  }

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: userData, builder: _page);

  Widget _page(BuildContext context, Widget? _) {
    final device = DeviceScope.of(context);
    final marks = userData.all();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Bookmarks and notes'),
        actions: [
          PopupMenuButton<_Backup>(
            tooltip: 'Back up and restore',
            icon: const Icon(Icons.settings_backup_restore),
            onSelected: (how) => _backUp(context, how, device),
            itemBuilder: (_) => [
              for (final how in _Backup.values)
                if (device != null || !how.needsDevice)
                  PopupMenuItem(value: how, child: Text(how.title)),
            ],
          ),
        ],
      ),
      body: marks.isEmpty
          ? const Center(child: Text('Tap a verse to mark it.'))
          : ListView.builder(
              itemCount: marks.length,
              itemBuilder: (context, index) {
                final (passage, mark) = marks[index];
                final name = repository.book(passage.book).name;
                final color = mark.highlight;
                return ListTile(
                  leading: Icon(
                    mark.bookmarked
                        ? Icons.bookmark
                        : mark.note.isNotEmpty
                        ? Icons.note
                        : Icons.circle,
                    color: color == null
                        ? null
                        : highlightColors[color].withAlpha(255),
                  ),
                  title: Text('$name ${passage.chapter}:${passage.verse}'),
                  subtitle: Text(
                    mark.note.isEmpty
                        ? repository.verseText(passage)
                        : mark.note,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onTap: () => Navigator.of(context).pop(passage),
                );
              },
            ),
    );
  }
}
