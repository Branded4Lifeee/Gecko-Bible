import 'package:flutter/material.dart';

import 'ui/gallery.dart';

import 'data/backup_actions.dart';
import 'data/bible_repository.dart';
import 'data/study_share.dart';
import 'data/user_data.dart';
import 'device/device.dart';
import 'device/note_lock.dart';
import 'settings.dart';
import 'study/mark_bar.dart';
import 'study/paths_content.dart';
import 'study/paths_screen.dart';
import 'study/share_study.dart';
import 'ui/panels.dart';

/// Every highlight, bookmark, note and study answer. Pops with the chosen
/// [Passage].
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
  Widget build(BuildContext context) => NoteGate(
    child: ListenableBuilder(listenable: widget.userData, builder: _page),
  );

  Widget _page(BuildContext context, Widget? _) {
    final device = DeviceScope.of(context);
    final folders = widget.userData.folders();
    if (!folders.contains(folder)) folder = null;
    final marks = [
      for (final each in widget.userData.all())
        if (folder == null || each.$2.folder == folder) each,
    ];
    // Study answers are in no folder.
    final answers = [
      for (final (id, step, answer)
          in folder == null
              ? widget.userData.answers()
              : const <(String, int, String)>[])
        if (findPath(widget.repository, id) case final path?
            when step >= 0 && step < path.steps.length)
          (path, step, answer),
    ];
    return GalleryScaffold(
      title: 'Notes and highlights',
      art: heroArt(44),
      actions: [
        PopupMenuButton<String>(
          tooltip: 'Share notes',
          icon: const Icon(Icons.ios_share),
          onSelected: (choice) {
            if (choice == 'share') {
              showShareStudy(
                context,
                repository: widget.repository,
                study: Study.fromMarks(folder ?? 'My notes', marks),
              );
            } else {
              showOpenStudy(
                context,
                repository: widget.repository,
                userData: widget.userData,
                settings: widget.settings,
              );
            }
          },
          itemBuilder: (_) => [
            if (marks.any(
              (each) => each.$2.note.isNotEmpty || each.$2.highlight != null,
            ))
              PopupMenuItem(
                value: 'share',
                child: Text(
                  folder == null ? 'Share my notes' : 'Share "$folder"',
                ),
              ),
            const PopupMenuItem(
              value: 'open',
              child: Text('Open a study someone sent'),
            ),
          ],
        ),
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
      body: marks.isEmpty && answers.isEmpty
          ? const Center(child: Text('Tap a verse to mark it.'))
          : ListView(
              padding: EdgeInsets.only(
                bottom: MediaQuery.paddingOf(context).bottom + 24,
              ),
              children: [
                if (folders.isNotEmpty) _folders(folders),
                for (final each in marks) _tile(each),
                if (answers.isNotEmpty) ...[
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12),
                    child: SectionLabel('Study answers'),
                  ),
                  for (final each in answers) _answer(each),
                ],
              ],
            ),
    );
  }

  Widget _answer((StudyPath, int, String) entry) {
    final (path, step, answer) = entry;
    return ListTile(
      leading: const Icon(Icons.edit_note),
      title: Text(path.steps[step].title),
      subtitle: Text(
        '${path.title}\n$answer',
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
      ),
      onTap: () async {
        final navigator = Navigator.of(context);
        final picked = await navigator.push<Passage>(
          MaterialPageRoute(
            builder: (_) => StepScreen(
              repository: widget.repository,
              userData: widget.userData,
              settings: widget.settings,
              path: path,
              index: step,
            ),
          ),
        );
        if (picked != null && mounted) navigator.pop(picked);
      },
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
