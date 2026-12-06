import 'package:flutter/material.dart';

import '../app_info_screen.dart';
import '../compare/parallels_screen.dart';
import '../data/backup_actions.dart';
import '../data/bible_repository.dart';
import '../data/reading_plan.dart';
import '../data/user_data.dart';
import '../device/device.dart';
import '../home_widgets/home_widgets.dart';
import '../home_widgets/looks_screen.dart';
import '../library/timeline_screen.dart';
import '../lists/lists_screen.dart';
import '../marks_screen.dart';
import '../memory/memory_screen.dart';
import '../plans_screen.dart';
import '../search_screen.dart';
import '../settings.dart';
import '../study/dictionary_screen.dart';
import '../study/mark_bar.dart';
import '../study/paths_content.dart';
import '../study/paths_screen.dart';
import '../theme.dart';
import '../tour/tour_target.dart';
import '../ui/backdrop.dart';
import '../ui/panels.dart';
import '../update/update_views.dart';
import '../update/updates.dart';

/// Where the app opens: carry on reading, the day's plan, the tools and what
/// was marked lately.
class TodayScreen extends StatelessWidget {
  const TodayScreen({
    super.key,
    required this.repository,
    required this.settings,
    required this.userData,
    required this.onGo,
    required this.onResume,
    this.onListen,
    this.radioScreen,
    this.storiesScreen,
    this.updates,
    this.homeWidgets,
    this.onTour,
    this.now,
  });

  final BibleRepository repository;
  final Settings settings;
  final UserData userData;

  /// Opens a passage in the reader.
  final ValueChanged<Passage> onGo;

  /// Returns to the reader as it was left.
  final VoidCallback onResume;

  /// Reads a list aloud.
  final void Function(List<Passage> entries)? onListen;

  /// The radio's page; null where it can't be played.
  final Widget Function()? radioScreen;

  /// The picture stories' page.
  final Widget Function()? storiesScreen;

  final Updates? updates;

  /// Null where there are no home screen widgets.
  final HomeWidgets? homeWidgets;

  /// Starts the tour again.
  final VoidCallback? onTour;

  /// Tests fix the time of day.
  final DateTime? now;

  static const _days = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];
  static const _months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  /// Opens a page that may return a passage.
  Future<void> _open(BuildContext context, Widget screen) async {
    final picked = await Navigator.of(
      context,
    ).push<Passage>(MaterialPageRoute(builder: (_) => screen));
    if (picked != null && context.mounted) onGo(picked);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final time = now ?? DateTime.now();
    final greeting = time.hour < 12
        ? 'Good morning'
        : time.hour < 18
        ? 'Good afternoon'
        : 'Good evening';
    return Backdrop(
      child: SafeArea(
        bottom: false,
        child: ListenableBuilder(
          listenable: Listenable.merge([
            settings,
            userData,
            ?updates,
            ?updates?.installer,
          ]),
          // Built whole, so that the tour can scroll to any part of it.
          builder: (context, _) => SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              16,
              20,
              16,
              MediaQuery.paddingOf(context).bottom + 20,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${_days[time.weekday - 1]}, '
                                '${_months[time.month - 1]} ${time.day}'
                            .toUpperCase(),
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          letterSpacing: 2.4,
                        ),
                      ),
                      Text(
                        greeting,
                        style: const TextStyle(
                          fontFamily: 'Spectral',
                          fontSize: 36,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                TourTarget(id: 'search', child: _search(context)),
                if (updates?.offered case final update?) ...[
                  const SizedBox(height: 12),
                  Panel(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.system_update_outlined),
                        title: Text('Version ${update.version} is ready'),
                        subtitle: Text(updateStatus(updates!.installer)),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => showUpdate(context, updates!, update),
                      ),
                    ],
                  ),
                ],
                if (_backUpDue(time)) ...[
                  const SizedBox(height: 12),
                  _backUpCard(context, time),
                ],
                const SectionLabel('Continue reading'),
                TourTarget(id: 'continue', child: _continue(context)),
                ..._recent(),
                const SectionLabel("Today's reading"),
                TourTarget(id: 'plan', child: _plans(context)),
                ..._study(context, time),
                if (storiesScreen != null) ...[
                  const SectionLabel('Picture stories'),
                  _stories(context),
                ],
                const SectionLabel('Tools'),
                TourTarget(id: 'tools', child: _tools(context)),
                ..._extras(context),
                ..._marks(context),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Verses due to practice and the study path under way, if there are any.
  List<Widget> _study(BuildContext context, DateTime time) {
    final today = dayNumber(time);
    final due = userData.memories().where((each) => each.due <= today).length;
    var path = findPath(repository, settings.activePath);
    final next = path == null ? 0 : pathProgress(userData, path).next;
    // A finished path has nothing to carry on with.
    if (path != null && next == path.steps.length) path = null;
    if (due == 0 && path == null) return const [];
    const chevron = Icon(Icons.chevron_right);
    return [
      const SectionLabel('Study'),
      Panel(
        children: [
          if (due > 0)
            ListTile(
              leading: const Icon(Icons.psychology_outlined),
              title: Text(
                due == 1 ? '1 verse to practice' : '$due verses to practice',
              ),
              subtitle: const Text('Learn by heart'),
              trailing: chevron,
              onTap: () => _open(context, _memory()),
            ),
          if (path != null)
            ListTile(
              leading: const Icon(Icons.signpost_outlined),
              title: const Text('Continue your study'),
              subtitle: Text(
                '${path.title}  ·  step ${next + 1} of ${path.steps.length}',
              ),
              trailing: chevron,
              onTap: () => _open(
                context,
                StepScreen(
                  repository: repository,
                  userData: userData,
                  settings: settings,
                  path: path!,
                  index: next,
                ),
              ),
            ),
        ],
      ),
    ];
  }

  Widget _memory() =>
      MemoryScreen(repository: repository, userData: userData, now: now);

  List<Widget> _extras(BuildContext context) {
    final widgets = homeWidgets;
    final tour = onTour;
    const chevron = Icon(Icons.chevron_right);
    return [
      const SectionLabel('More'),
      TourTarget(
        id: 'extras',
        child: Panel(
          children: [
            if (widgets != null)
              ListTile(
                leading: const Icon(Icons.widgets_outlined),
                title: const Text('Home screen widgets'),
                subtitle: const Text('Choose a look and add one'),
                trailing: chevron,
                onTap: () => _open(
                  context,
                  WidgetLooksScreen(settings: settings, homeWidgets: widgets),
                ),
              ),
            if (tour != null)
              ListTile(
                leading: const Icon(Icons.school_outlined),
                title: const Text('How to use the app'),
                subtitle: const Text('Take the tour again'),
                trailing: chevron,
                onTap: tour,
              ),
            ListTile(
              leading: const Icon(Icons.info_outline),
              title: const Text('About'),
              subtitle: const Text('Version, updates and sources'),
              trailing: chevron,
              onTap: () => _open(context, AppInfoScreen(updates: updates)),
            ),
          ],
        ),
      ),
    ];
  }

  Widget _search(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final shape = StadiumBorder(
      side: BorderSide(color: scheme.primary.withValues(alpha: 0.45)),
    );
    return Material(
      color: scheme.surfaceContainerLow,
      shape: shape,
      child: InkWell(
        customBorder: shape,
        onTap: () => _open(
          context,
          SearchScreen(repository: repository, userData: userData),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Row(
            children: [
              Icon(Icons.search, color: scheme.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Verse, name, word or feeling',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _continue(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final passage = settings.lastPassage;
    final book = repository.book(passage.book);
    final opening = repository
        .chapter(passage)
        .where((verse) => verse.label != '0')
        .firstOrNull;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(24),
      side: BorderSide(color: scheme.primary.withValues(alpha: 0.35)),
    );
    return Material(
      shape: shape,
      clipBehavior: Clip.antiAlias,
      color: Colors.transparent,
      child: Ink(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: dark
                ? const [Lapis.high, Lapis.raised]
                : [scheme.secondaryContainer, scheme.surfaceContainerLow],
          ),
        ),
        child: InkWell(
          onTap: onResume,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            book.name,
                            style: const TextStyle(
                              fontFamily: 'Spectral',
                              fontSize: 26,
                              fontWeight: FontWeight.w600,
                              height: 1.2,
                            ),
                          ),
                          Text(
                            'Chapter ${passage.chapter} of ${book.chapters}',
                            style: TextStyle(color: scheme.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                    ExcludeSemantics(
                      child: Text(
                        '${passage.chapter}',
                        style: TextStyle(
                          fontFamily: 'Spectral',
                          fontSize: 56,
                          height: 1,
                          color: scheme.primary,
                        ),
                      ),
                    ),
                  ],
                ),
                if (opening != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    opening.english,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'Spectral',
                      fontSize: 16,
                      height: 1.5,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                LinearProgressIndicator(
                  value: passage.chapter / book.chapters,
                  minHeight: 3,
                  borderRadius: BorderRadius.circular(2),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Whether there is enough here to be sorry to lose, and no recent copy.
  bool _backUpDue(DateTime time) {
    final today = dayNumber(time);
    final last = settings.backedUp;
    return userData.kept >= 5 &&
        (last == null || today - last >= 30) &&
        today >= settings.backupQuiet;
  }

  Widget _backUpCard(BuildContext context, DateTime time) {
    final device = DeviceScope.of(context);
    return Panel(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Keep your notes safe',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              const Text(
                'They live only on this phone. Save a backup somewhere else '
                'in case it is lost.',
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  FilledButton.tonal(
                    onPressed: () => runBackup(
                      ScaffoldMessenger.of(context),
                      device == null ? BackupWay.copy : BackupWay.save,
                      userData,
                      settings,
                      device,
                    ),
                    child: const Text('Back up now'),
                  ),
                  TextButton(
                    onPressed: () =>
                        settings.backupQuiet = dayNumber(time) + 30,
                    child: const Text('Not now'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Chips for places read lately, other than the one to carry on with.
  List<Widget> _recent() {
    final last = settings.lastPassage;
    final places = [
      for (final each in settings.recentPlaces)
        if (each.book != last.book) each,
    ];
    if (places.isEmpty) return const [];
    return [
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        children: [
          for (final place in places.take(5))
            ActionChip(
              avatar: const Icon(Icons.history, size: 16),
              label: Text(
                '${repository.book(place.book).name} ${place.chapter}',
              ),
              onPressed: () => onGo(place),
            ),
        ],
      ),
    ];
  }

  /// A card for each plan being followed.
  Widget _plans(BuildContext context) {
    final theme = Theme.of(context);
    final followed = settings.followed;
    final all = TextButton(
      onPressed: () => _open(
        context,
        PlansScreen(
          repository: repository,
          settings: settings,
          userData: userData,
        ),
      ),
      child: const Text('All plans'),
    );

    if (followed.isEmpty) {
      return _card([
        Text('Read a little each day', style: theme.textTheme.titleMedium),
        const SizedBox(height: 4),
        const Text('Plans have no dates, so there is nothing to fall behind.'),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            FilledButton(
              onPressed: () => settings.activePlan = ReadingPlan.all.first.key,
              child: const Text('Start John in 21 days'),
            ),
            all,
          ],
        ),
      ]);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final plan in followed) ...[
          _plan(context, plan),
          const SizedBox(height: 10),
        ],
        Align(alignment: Alignment.centerRight, child: all),
      ],
    );
  }

  Widget _card(List<Widget> children) => Panel(
    children: [
      Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    ],
  );

  Widget _plan(BuildContext context, ReadingPlan plan) {
    final theme = Theme.of(context);
    final read = settings.daysRead(plan.key);
    final next = settings.nextDay(plan);
    if (next == plan.days) {
      return _card([
        Text(plan.title, style: theme.textTheme.titleMedium),
        const Text('Finished. Every day is ticked.'),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () => settings.unfollow(plan.key),
            child: const Text('Take off Today'),
          ),
        ),
      ]);
    }
    final chapters = plan.schedule(
      repository.books,
      repository.chapterLengths,
    )[next];
    return _card([
      Text(plan.title, style: theme.textTheme.titleMedium),
      const SizedBox(height: 4),
      Text(
        'Day ${next + 1} of ${plan.days}  ·  '
        '${planMinutes(repository, chapters)} min',
        style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        children: [
          for (final (label, passage) in planRuns(repository, chapters))
            ActionChip(
              avatar: const Icon(Icons.arrow_forward, size: 16),
              label: Text(label),
              onPressed: () => onGo(passage),
            ),
        ],
      ),
      const SizedBox(height: 8),
      LinearProgressIndicator(
        value: read.length / plan.days,
        minHeight: 3,
        borderRadius: BorderRadius.circular(2),
      ),
      const SizedBox(height: 8),
      Align(
        alignment: Alignment.centerLeft,
        child: FilledButton.tonalIcon(
          icon: const Icon(Icons.check),
          label: const Text('Mark day read'),
          onPressed: () {
            settings.activePlan = plan.key;
            settings.setDayRead(plan.key, next, true);
          },
        ),
      ),
    ]);
  }

  /// A way into the picture stories that shows what is inside.
  Widget _stories(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
      side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.6)),
    );
    return Material(
      color: scheme.surfaceContainerLow,
      clipBehavior: Clip.antiAlias,
      shape: shape,
      child: InkWell(
        onTap: () => _open(context, storiesScreen!()),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 104,
              child: Row(
                spacing: 2,
                children: [
                  for (final picture in ['kids-01', 'art-052', 'kids-23'])
                    Expanded(
                      child: Image.asset(
                        'assets/stories/$picture.webp',
                        height: 104,
                        fit: BoxFit.cover,
                        alignment: Alignment.center,
                        excludeFromSemantics: true,
                      ),
                    ),
                ],
              ),
            ),
            const ListTile(
              title: Text('For children and grown-ups'),
              subtitle: Text('Fifty simple stories and a hundred engravings'),
              trailing: Icon(Icons.chevron_right),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tools(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tools = <(IconData, String, Widget Function())>[
      (
        Icons.playlist_play,
        'Lists',
        () => ListsScreen(
          repository: repository,
          userData: userData,
          settings: settings,
          onListen: onListen,
        ),
      ),
      if (radioScreen case final screen?) (Icons.radio, 'Radio', screen),
      (
        Icons.bookmark_border,
        'Notes',
        () => MarksScreen(
          repository: repository,
          userData: userData,
          settings: settings,
        ),
      ),
      (
        Icons.calendar_month_outlined,
        'Plans',
        () => PlansScreen(
          repository: repository,
          settings: settings,
          userData: userData,
        ),
      ),
      (
        Icons.signpost_outlined,
        'Paths',
        () => PathsScreen(
          repository: repository,
          userData: userData,
          settings: settings,
        ),
      ),
      (Icons.psychology_outlined, 'Learn', _memory),
      (
        Icons.splitscreen,
        'Side by side',
        () => ParallelsScreen(repository: repository),
      ),
      (
        Icons.menu_book_outlined,
        'Dictionary',
        () => DictionaryScreen(study: repository.study),
      ),
      (
        Icons.timeline,
        'Timeline',
        () => TimelineScreen(repository: repository),
      ),
    ];
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
      side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.6)),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth > 560 ? 6 : 3;
        final width = (constraints.maxWidth - 10 * (columns - 1)) / columns;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final (icon, label, screen) in tools)
              SizedBox(
                width: width,
                child: Material(
                  color: scheme.surfaceContainerLow,
                  shape: shape,
                  child: InkWell(
                    customBorder: shape,
                    onTap: () => _open(context, screen()),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Column(
                        children: [
                          Icon(icon, color: scheme.primary),
                          const SizedBox(height: 8),
                          Text(label, textAlign: TextAlign.center),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  List<Widget> _marks(BuildContext context) {
    final recent = userData.recent(3);
    if (recent.isEmpty) return const [];
    return [
      SectionLabel(
        'Marked lately',
        trailing: TextButton(
          onPressed: () => _open(
            context,
            MarksScreen(
              repository: repository,
              userData: userData,
              settings: settings,
            ),
          ),
          child: const Text('All'),
        ),
      ),
      Panel(
        children: [
          for (final (passage, mark) in recent)
            ListTile(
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
              title: Text(
                '${repository.book(passage.book).name} '
                '${passage.chapter}:${passage.verse}',
              ),
              subtitle: Text(
                mark.note.isEmpty ? repository.verseText(passage) : mark.note,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              onTap: () => onGo(passage),
            ),
        ],
      ),
    ];
  }
}
