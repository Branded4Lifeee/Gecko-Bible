import 'package:flutter/material.dart';

import 'data/backup_actions.dart';
import 'data/bible_repository.dart';
import 'data/user_data.dart';
import 'device/device.dart';
import 'settings.dart';
import 'study/mark_bar.dart';

/// Every highlight, bookmark and note. Pops with the chosen [Passage].
class MarksScreen extends StatefulWidget {
  const MarksScreen({
    super.key,
    required this.repository,
    required this.userData,
    required this.settings,
  });

  final BibleRepository repository;
  final UserData userData;
  final Settings settings;

  @override
  State<MarksScreen> createState() => _MarksScreenState();
}

class _MarksScreenState extends State<MarksScreen> {
  /// The folder being looked at; null for all of them.
  String? folder;

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: widget.userData, builder: _page);

  Widget _page(BuildContext context, Widget? _) {
    final device = DeviceScope.of(context);
    final folders = widget.userData.folders();
    if (!folders.contains(folder)) folder = null;
    final marks = [
      for (final each in widget.userData.all())
        if (folder == null || each.$2.folder == folder) each,
    ];
    return Scaffold(
      appBar: AppBar(
        title: const Text('Bookmarks and notes'),
        actions: [
          PopupMenuButton<BackupWay>(
            tooltip: 'Back up and restore',
            icon: const Icon(Icons.settings_backup_restore),
            onSelected: (how) => runBackup(
              ScaffoldMessenger.of(context),
              how,
              widget.userData,
              widget.settings,
              device,
            ),
            itemBuilder: (_) => [
              for (final how in BackupWay.values)
                if (device != null || !how.needsDevice)
                  PopupMenuItem(value: how, child: Text(how.title)),
            ],
          ),
        ],
      ),
      body: marks.isEmpty
          ? const Center(child: Text('Tap a verse to mark it.'))
          : Column(
              children: [
                if (folders.isNotEmpty) _folders(folders),
                Expanded(
                  child: ListView.builder(
                    itemCount: marks.length,
                    itemBuilder: (context, index) => _tile(marks[index]),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _folders(List<String> folders) => SizedBox(
    height: 56,
    child: ListView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      children: [
        for (final each in [null, ...folders])
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            child: ChoiceChip(
              label: Text(each ?? 'All'),
              selected: folder == each,
              onSelected: (_) => setState(() => folder = each),
            ),
          ),
      ],
    ),
  );

  Widget _tile((Passage, Mark) entry) {
    final (passage, mark) = entry;
    final name = widget.repository.book(passage.book).name;
    final color = mark.highlight;
    return ListTile(
      leading: Icon(
        mark.bookmarked
            ? Icons.bookmark
            : mark.note.isNotEmpty
            ? Icons.note
            : Icons.circle,
        color: color == null ? null : highlightColors[color].withAlpha(255),
      ),
      title: Text('$name ${passage.chapter}:${passage.verse}'),
      subtitle: Text(
        mark.note.isEmpty ? widget.repository.verseText(passage) : mark.note,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: mark.folder.isEmpty || folder != null
          ? null
          : Text(mark.folder),
      onTap: () => Navigator.of(context).pop(passage),
    );
  }
}
