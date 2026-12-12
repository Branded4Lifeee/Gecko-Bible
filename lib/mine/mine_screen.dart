import '../study/studies_screen.dart';
import 'package:flutter/material.dart';

import '../app_info_screen.dart';
import '../data/backup_actions.dart';
import '../data/bible_repository.dart';
import '../data/user_data.dart';
import '../device/device.dart';
import '../device/note_lock.dart';
import '../home_widgets/home_widgets.dart';
import '../home_widgets/looks_screen.dart';
import '../i18n/i18n.dart';
import '../lists/lists_screen.dart';
import '../marks_screen.dart';
import 'reading_map_screen.dart';
import 'your_year_screen.dart';
import '../prayer/prayer_journal_screen.dart';
import '../plans_screen.dart';
import '../study/mark_bar.dart';
import '../study/sermons_screen.dart';
import '../sync/sync_screen.dart';
import '../sync/sync_service.dart';
import '../settings.dart';
import '../tour/tour_target.dart';
import '../ui/gallery.dart';
import '../update/updates.dart';

/// What belongs to the reader: marks, lists, plans, downloads and the app's
/// own settings.
class MineScreen extends StatelessWidget {
  const MineScreen({
    super.key,
    required this.repository,
    required this.settings,
    required this.userData,
    required this.onGo,
    this.onListen,
    this.downloads,
    this.homeWidgets,
    this.onTour,
    this.updates,
    this.sync,
  });

  final BibleRepository repository;
  final Settings settings;
  final UserData userData;
  final ValueChanged<Passage> onGo;

  /// Reads a list aloud.
  final void Function(List<Passage> entries)? onListen;

  /// The offline downloads page; null where nothing can be downloaded.
  final WidgetBuilder? downloads;

  /// Null where there are no home screen widgets.
  final HomeWidgets? homeWidgets;

  /// Walks through the app again.
  final VoidCallback? onTour;

  final Updates? updates;

  /// Sync between devices; null where it is not offered.
  final Sync? sync;

  Future<void> _open(BuildContext context, WidgetBuilder page) async {
    final picked = await Navigator.of(
      context,
    ).push<Passage>(MaterialPageRoute(builder: page));
    if (picked != null && context.mounted) onGo(picked);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([settings, userData, NoteLock.open]),
    builder: (context, _) {
      final marks = userData.recent(3);
      final hide = NoteLock.hides(settings, DeviceScope.of(context));
      return SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TabHeader(
              title: t('Yours'),
              art: heroArt(75),
              trailing: TourTarget(
                id: 'settings',
                child: IconButton(
                  tooltip: t('Settings'),
                  iconSize: 28,
                  icon: const Icon(Icons.settings_outlined),
                  onPressed: () => Navigator.of(
                    context,
                  ).push<void>(MaterialPageRoute(builder: _settingsPage)),
                ),
              ),
            ),
            _stats(context),
            TourTarget(
              id: 'mine',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  GalleryRow(
                    leading: const Icon(Icons.bookmark_border),
                    title: t('Notes and highlights'),
                    under: t('What you marked and wrote'),
                    onTap: () => _open(
                      context,
                      (_) => MarksScreen(
                        repository: repository,
                        userData: userData,
                        settings: settings,
                      ),
                    ),
                  ),
                  GalleryRow(
                    leading: const Icon(Icons.school_outlined),
                    title: t('Your studies'),
                    under: t('Your notes or a theme as a study to share'),
                    onTap: () => _open(
                      context,
                      (_) => StudiesScreen(
                        repository: repository,
                        settings: settings,
                        userData: userData,
                      ),
                    ),
                  ),
                  GalleryRow(
                    leading: const Icon(Icons.playlist_play),
                    title: t('Reading lists'),
                    under: t('Your own verses and books'),
                    onTap: () => _open(
                      context,
                      (_) => ListsScreen(
                        repository: repository,
                        userData: userData,
                        settings: settings,
                        onListen: onListen,
                      ),
                    ),
                  ),
                  GalleryRow(
                    leading: const Icon(Icons.grid_view_outlined),
                    title: t('Your Bible at a glance'),
                    under: t('Every chapter, lit as you read it'),
                    onTap: () => _open(
                      context,
                      (_) => ReadingMapScreen(
                        repository: repository,
                        settings: settings,
                        userData: userData,
                      ),
                    ),
                  ),
                  GalleryRow(
                    leading: const Icon(Icons.calendar_month_outlined),
                    title: t('Reading plans'),
                    under: t('Plans, your own plan and a daily reminder'),
                    onTap: () => _open(
                      context,
                      (_) => PlansScreen(
                        repository: repository,
                        settings: settings,
                        userData: userData,
                      ),
                    ),
                  ),
                  GalleryRow(
                    leading: const Icon(Icons.volunteer_activism_outlined),
                    title: t('Prayer journal'),
                    under: t(
                      'What you pray for, with verses and answered days',
                    ),
                    onTap: () => _open(
                      context,
                      (_) => PrayerJournalScreen(
                        repository: repository,
                        settings: settings,
                      ),
                    ),
                  ),
                  GalleryRow(
                    leading: const Icon(Icons.insights_outlined),
                    title: t('Your year'),
                    under: t('What you read, learned and wrote this year'),
                    onTap: () => _open(
                      context,
                      (_) => YourYearScreen(
                        repository: repository,
                        userData: userData,
                        settings: settings,
                      ),
                    ),
                  ),
                  GalleryRow(
                    leading: const Icon(Icons.edit_note),
                    title: t('Sermon notes'),
                    under: t('Notes for a sermon or study'),
                    onTap: () => _open(
                      context,
                      (_) => SermonsScreen(
                        repository: repository,
                        settings: settings,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (marks.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 8),
                child: Text(
                  t('Marked lately'),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              for (final (passage, mark) in marks)
                GalleryRow(
                  leading: Icon(
                    mark.note.isNotEmpty
                        ? Icons.sticky_note_2_outlined
                        : mark.bookmarked
                        ? Icons.bookmark
                        : Icons.circle,
                    color: mark.highlight == null
                        ? null
                        : highlightColors[mark.highlight!].withAlpha(255),
                  ),
                  title:
                      '${repository.book(passage.book).name} '
                      '${passage.chapter}:${passage.verse}',
                  under: mark.note.isEmpty || hide
                      ? repository.verseText(passage)
                      : mark.note,
                  onTap: () => onGo(passage),
                ),
            ],
          ],
        ),
      );
    },
  );

  /// Saving, sync, downloads, widgets, the tour and About, behind the gear.
  Widget _settingsPage(BuildContext context) => GalleryScaffold(
    title: t('Settings'),
    plain: true,
    body: ListenableBuilder(
      listenable: Listenable.merge([settings, ?sync]),
      builder: (context, _) => ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          if (downloads case final page?)
            KeyedSubtree(
              key: const ValueKey('downloads'),
              child: GalleryRow(
                leading: const Icon(Icons.download_for_offline_outlined),
                title: t('Offline downloads'),
                under: t('Pictures and voices, kept on your phone'),
                onTap: () => _open(context, page),
              ),
            ),
          KeyedSubtree(
            key: const ValueKey('extras'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (homeWidgets case final homeWidgets?)
                  GalleryRow(
                    leading: const Icon(Icons.widgets_outlined),
                    title: t('Home screen widgets'),
                    under: t('Choose a look and add one'),
                    onTap: () => _open(
                      context,
                      (_) => WidgetLooksScreen(
                        settings: settings,
                        homeWidgets: homeWidgets,
                      ),
                    ),
                  ),
                _backUp(context),
                _lock(context),
                _language(context),
                if (sync case final sync?)
                  GalleryRow(
                    leading: const Icon(Icons.sync),
                    title: t('Sync between devices'),
                    under: sync.on
                        ? t('On: this phone, your other devices and the website')
                        : t('Your notes on every device, locked, no account'),
                    onTap: () => Navigator.of(context).push<void>(
                      MaterialPageRoute(builder: (_) => SyncScreen(sync: sync)),
                    ),
                  ),
                if (onTour case final tour?)
                  GalleryRow(
                    leading: const Icon(Icons.school_outlined),
                    title: t('How to use the app'),
                    under: t('Take the tour again'),
                    onTap: () {
                      Navigator.of(context).pop();
                      tour();
                    },
                  ),
                GalleryRow(
                  leading: const Icon(Icons.info_outline),
                  title: t('About'),
                  under: t('Version, updates and sources'),
                  onTap: () =>
                      _open(context, (_) => AppInfoScreen(updates: updates)),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  /// How far the reader has come, in a line.
  Widget _stats(BuildContext context) {
    final theme = Theme.of(context);
    final read = userData.chaptersRead().length;
    final marked = userData.all().length;
    final learned = userData.memories().length;
    String count(int n, String one, String many) => '$n ${n == 1 ? one : many}';
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
      child: Text(
        [
          count(read, t('chapter read'), t('chapters read')),
          count(marked, t('verse marked'), t('verses marked')),
          count(learned, t('verse learned'), t('verses learned')),
        ].join('  ·  '),
        style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }

  /// The language of the menus.
  Widget _language(BuildContext context) {
    final chosen = settings.language;
    final name = chosen.isEmpty
        ? t('Same as the phone')
        : languages.firstWhere((l) => l.$1 == chosen).$2;
    return GalleryRow(
      leading: const Icon(Icons.translate),
      title: t('Language'),
      under:
          '$name. ${t('Menus only: the Bible text keeps its own language.')}',
      onTap: () async {
        final picked = await showModalBottomSheet<String>(
          context: context,
          showDragHandle: true,
          useSafeArea: true,
          builder: (sheet) => SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final (code, own) in [
                  ('', t('Same as the phone')),
                  ...languages,
                ])
                  ListTile(
                    title: Text(own),
                    trailing: code == chosen ? const Icon(Icons.check) : null,
                    onTap: () => Navigator.of(sheet).pop(code),
                  ),
              ],
            ),
          ),
        );
        if (picked == null || picked == chosen) return;
        settings.language = picked;
        await switchMenus(picked);
      },
    );
  }

  /// Lock my notes, where the phone can ask for its own lock.
  Widget _lock(BuildContext context) {
    final device = DeviceScope.of(context);
    if (device == null) return const SizedBox.shrink();
    return SwitchListTile(
      secondary: const Icon(Icons.lock_outline),
      title: Text(t('Lock my notes')),
      subtitle: Text(t('Ask for your fingerprint or screen lock first')),
      value: settings.lockNotes,
      onChanged: (value) async {
        final messenger = ScaffoldMessenger.of(context);
        if (!await device.canLock()) {
          messenger.showSnackBar(
            SnackBar(
              content: Text(t('Set a screen lock on your phone first.')),
            ),
          );
          return;
        }
        // Turning it on or off both need the owner of the phone.
        if (await NoteLock.ask(device)) settings.lockNotes = value;
      },
    );
  }

  Widget _backUp(BuildContext context) {
    final device = DeviceScope.of(context);
    return GalleryRow(
      leading: const Icon(Icons.settings_backup_restore),
      title: t('Back up and restore'),
      under: t('Keep a copy of your notes, lists and plans'),
      onTap: () async {
        final messenger = ScaffoldMessenger.of(context);
        final how = await showModalBottomSheet<BackupWay>(
          context: context,
          showDragHandle: true,
          useSafeArea: true,
          builder: (sheet) => SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final how in BackupWay.values)
                  if (device != null || !how.needsDevice)
                    ListTile(
                      title: Text(how.title),
                      onTap: () => Navigator.of(sheet).pop(how),
                    ),
              ],
            ),
          ),
        );
        if (how == null) return;
        await runBackup(messenger, how, userData, settings, device);
      },
    );
  }
}
