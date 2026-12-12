import 'dart:math';

import 'package:flutter/material.dart';

import '../art/art_content.dart';
import '../art/art_image.dart';
import '../art/art_places.dart';
import '../art/art_screen.dart';
import '../data/backup_actions.dart';
import '../data/bible_repository.dart';
import '../data/calendar.dart';
import '../data/reading_plan.dart';
import '../data/user_data.dart';
import '../device/device.dart';
import '../memory/memory_screen.dart';
import '../plans_screen.dart';
import '../prayer/daily_prayer_screen.dart';
import '../search_screen.dart';
import '../study/calendar_screen.dart';
import '../settings.dart';
import '../stories/picture_store.dart';
import '../study/paths_content.dart';
import '../study/paths_screen.dart';
import '../tour/tour_target.dart';
import 'daily_light_screen.dart';
import '../ui/gallery.dart';
import '../update/update_views.dart';
import '../update/updates.dart';
import '../i18n/i18n.dart';

/// Where the app opens: today's reading over its picture, and under it only
/// what is waiting for the reader.
class TodayScreen extends StatelessWidget {
  const TodayScreen({
    super.key,
    required this.repository,
    required this.settings,
    required this.userData,
    required this.onGo,
    required this.onResume,
    this.onHear,
    this.pictureStore,
    this.updates,
    this.now,
  });

  final BibleRepository repository;
  final Settings settings;
  final UserData userData;

  /// Opens a passage in the reader.
  final ValueChanged<Passage> onGo;

  /// Returns to the reader as it was left.
  final VoidCallback onResume;

  /// Reads a chapter aloud.
  final ValueChanged<Passage>? onHear;

  /// Null where nothing can be downloaded.
  final PictureStore? pictureStore;

  final Updates? updates;

  /// Tests fix the time of day.
  final DateTime? now;

  /// Engravings that head Today on days whose reading has none of its own.
  static const _turns = [57, 68, 78, 36, 91, 92, 63];

  /// Opens a page that may return a passage.
  Future<void> _open(BuildContext context, Widget screen) async {
    final picked = await Navigator.of(
      context,
    ).push<Passage>(MaterialPageRoute(builder: (_) => screen));
    if (picked != null && context.mounted) onGo(picked);
  }

  /// The plan whose next day heads the page, if one is under way.
  (ReadingPlan, int, List<Passage>)? _today() {
    final plan = settings.currentPlan;
    if (plan == null || !settings.follows(plan.key)) return null;
    final next = settings.nextDay(plan);
    if (next >= plan.days) return null;
    final chapters = plan.schedule(
      repository.books,
      repository.chapterLengths,
    )[next];
    return chapters.isEmpty ? null : (plan, next, chapters);
  }

  /// The art for [chapters], else for where the reader is, else the day's turn.
  /// The second value says whether it pictures the reading.
  (Engraving, bool) _art(List<Passage> chapters, DateTime time) {
    for (final each in chapters) {
      for (final placed in artIn(repository, each.book, each.chapter)) {
        if (artIsLarge(placed.art, pictureStore)) return (placed.art, true);
      }
    }
    return (engraving(_turns[dayNumber(time) % _turns.length]), false);
  }

  @override
  Widget build(BuildContext context) {
    final time = now ?? DateTime.now();
    return ListenableBuilder(
      listenable: Listenable.merge([
        settings,
        userData,
        ?pictureStore,
        ?updates,
        ?updates?.installer,
      ]),
      // Built whole, so that the tour can scroll to any part of it.
      builder: (context, _) {
        final today = _today();
        return SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _hero(context, time, today),
              ..._rows(context, time, today),
            ],
          ),
        );
      },
    );
  }

  Widget _hero(
    BuildContext context,
    DateTime time,
    (ReadingPlan, int, List<Passage>)? today,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final greeting = time.hour < 12
        ? t('Good morning')
        : time.hour < 18
        ? t('Good afternoon')
        : t('Good evening');
    final screen = MediaQuery.sizeOf(context);
    final height = min(max(screen.height * 0.66, 380.0), 680.0);

    final last = settings.lastPassage;
    final Passage target;
    final String title;
    final String words;
    final List<Passage> chapters;
    if (today case (final plan, final day, final due)) {
      final runs = planRuns(repository, due);
      target = runs.first.$2;
      title = '${t('Today:')}\n${runs.map((run) => run.$1).join(', ')}';
      words = fill(t('Day {n} of {all}, about {min} min. {plan}.'), {
        'n': day + 1,
        'all': plan.days,
        'min': planMinutes(repository, due),
        'plan': plan.title,
      });
      chapters = due;
    } else {
      final book = repository.book(last.book);
      target = last;
      title = '${t('Continue in')}\n${book.name} ${last.chapter}';
      words =
          repository
              .chapter(last)
              .where((verse) => verse.label != '0')
              .firstOrNull
              ?.english ??
          '';
      chapters = [last];
    }
    final (art, pictures) = _art(chapters, time);
    final plain = TextButton.styleFrom(foregroundColor: scheme.onSurface);

    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: height),
      child: Stack(
        alignment: Alignment.bottomLeft,
        children: [
          Positioned.fill(
            child: GestureDetector(
              onTap: () => _open(
                context,
                ArtScreen(
                  repository: repository,
                  art: art,
                  store: pictureStore,
                  heroTag: 'art-today-${art.number}',
                ),
              ),
              child: Hero(
                tag: 'art-today-${art.number}',
                child: ArtImage(
                  art,
                  store: pictureStore,
                  alignment: const Alignment(0, -0.55),
                ),
              ),
            ),
          ),
          const Positioned.fill(
            child: IgnorePointer(child: ArtFade(from: 0.4, top: true)),
          ),
          Positioned(
            left: 20,
            right: 8,
            top: MediaQuery.paddingOf(context).top + 4,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    greeting,
                    style: const TextStyle(
                      fontFamily: 'Spectral',
                      fontSize: 20,
                    ),
                  ),
                ),
                TourTarget(
                  id: 'search',
                  child: IconButton(
                    tooltip: t('Search'),
                    iconSize: 28,
                    icon: const Icon(Icons.search),
                    onPressed: () => _open(
                      context,
                      SearchScreen(repository: repository, userData: userData),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(20, height * 0.42, 20, 12),
            child: SizedBox(
              width: double.infinity,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Semantics(
                    header: true,
                    child: Text(title, style: galleryTitle(context, 42)),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    words,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'Spectral',
                      fontSize: 16.5,
                      height: 1.45,
                    ),
                  ),
                  if (pictures) ...[
                    const SizedBox(height: 4),
                    Text(
                      fill(t('Pictured: {title}'), {'title': art.title}),
                      style: TextStyle(
                        fontSize: 12.5,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      TourTarget(
                        id: 'continue',
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 32,
                              vertical: 14,
                            ),
                          ),
                          onPressed: () =>
                              today == null ? onResume() : onGo(target),
                          child: Text(t('Read')),
                        ),
                      ),
                      if (onHear case final hear?)
                        TextButton.icon(
                          style: plain,
                          onPressed: () => hear(target),
                          icon: const Icon(Icons.play_arrow_rounded),
                          label: Text(t('Listen')),
                        ),
                      if (today case (final plan, final day, _))
                        TextButton.icon(
                          style: plain,
                          onPressed: () {
                            settings.activePlan = plan.key;
                            settings.setDayRead(plan.key, day, true);
                          },
                          icon: const Icon(Icons.check_rounded),
                          label: Text(t('Mark day read')),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _rows(
    BuildContext context,
    DateTime time,
    (ReadingPlan, int, List<Passage>)? today,
  ) {
    final day = dayNumber(time);
    final rows = <Widget>[];

    if (updates?.offered case final update?) {
      rows.add(
        GalleryRow(
          leading: const Icon(Icons.system_update_outlined),
          title: fill(t('Version {version} is ready'), {
            'version': update.version,
          }),
          under: updateStatus(updates!.installer),
          onTap: () => showUpdate(context, updates!, update),
        ),
      );
    }

    final last = settings.lastPassage;
    if (today != null) {
      rows.add(
        GalleryRow(
          title: fill(t('Continue in {place}'), {
            'place': '${repository.book(last.book).name} ${last.chapter}',
          }),
          under: t('Where you left off'),
          onTap: onResume,
        ),
      );
    }

    for (final plan in settings.followed) {
      if (plan.key == today?.$1.key) continue;
      final next = settings.nextDay(plan);
      if (next >= plan.days) {
        rows.add(
          GalleryRow(
            title: plan.title,
            under: t('Finished. Every day is ticked.'),
            trailing: TextButton(
              onPressed: () => settings.unfollow(plan.key),
              child: Text(t('Take off Today')),
            ),
          ),
        );
        continue;
      }
      final chapters = plan.schedule(
        repository.books,
        repository.chapterLengths,
      )[next];
      final runs = planRuns(repository, chapters);
      rows.add(
        GalleryRow(
          title: plan.title,
          under: fill(t('Day {n} of {all}: {places}'), {
            'n': next + 1,
            'all': plan.days,
            'places': runs.map((run) => run.$1).join(', '),
          }),
          onTap: runs.isEmpty ? null : () => onGo(runs.first.$2),
        ),
      );
    }

    final due = userData.memories().where((each) => each.due <= day).length;
    if (due > 0) {
      rows.add(
        GalleryRow(
          title: due == 1
              ? t('1 verse to practice')
              : fill(t('{n} verses to practice'), {'n': due}),
          under: t('Learn by heart'),
          onTap: () => _open(
            context,
            MemoryScreen(repository: repository, userData: userData, now: now),
          ),
        ),
      );
    }

    final path = findPath(repository, settings.activePath);
    if (path != null) {
      final next = pathProgress(userData, path).next;
      // A finished path has nothing to carry on with.
      if (next < path.steps.length) {
        rows.add(
          GalleryRow(
            title: t('Continue your study'),
            under: fill(t('{title}: step {n} of {all}'), {
              'title': path.title,
              'n': next + 1,
              'all': path.steps.length,
            }),
            onTap: () => _open(
              context,
              StepScreen(
                repository: repository,
                userData: userData,
                settings: settings,
                path: path,
                index: next,
              ),
            ),
          ),
        );
      }
    }

    if (repository.prayer.available) {
      final prayer = repository.prayer;
      final church = prayer.churchDay(time);
      final appointment = prayer.appointment(church);
      rows.add(
        TourTarget(
          id: 'prayer',
          child: GalleryRow(
            title: t('Daily prayer'),
            under:
                '${appointment.title}. '
                '${eveningAt(time) ? t('Evening Prayer') : t('Morning Prayer')}: '
                '${officeSummary(eveningAt(time) ? appointment.evening : appointment.morning)}',
            onTap: () => _open(
              context,
              DailyPrayerScreen(
                repository: repository,
                settings: settings,
                now: now,
              ),
            ),
          ),
        ),
      );
    }

    // The next feast within a fortnight, church or Jewish.
    final coming = upcomingFeasts(time, count: 1);
    if (coming.isNotEmpty &&
        coming.first.date
                .difference(DateTime.utc(time.year, time.month, time.day))
                .inDays <=
            14) {
      final next = coming.first;
      rows.add(
        GalleryRow(
          title: next.feast.name,
          under:
              '${feastDate(next.date)}, ${daysUntil(next.date, time)}. '
              '${t('Touch for readings.')}',
          onTap: () =>
              _open(context, CalendarScreen(repository: repository, now: now)),
        ),
      );
    }

    // Its verses are the King James Version, which is held back in the UK.
    if (!repository.inUk) {
      rows.add(
        GalleryRow(
          title: t('Daily Light'),
          under: eveningAt(time)
              ? t('An evening reading made of verses')
              : t('A morning reading made of verses'),
          onTap: () => _open(context, DailyLightScreen(now: now)),
        ),
      );
    }

    Widget plans() => PlansScreen(
      repository: repository,
      settings: settings,
      userData: userData,
    );
    if (settings.followed.isEmpty) {
      rows.add(
        TourTarget(
          id: 'plan',
          child: GalleryRow(
            title: t('Read a little each day'),
            under: t('Plans have no dates, so you cannot fall behind.'),
            onTap: () => _open(context, plans()),
            trailing: TextButton(
              onPressed: () => settings.activePlan = ReadingPlan.all.first.key,
              child: Text(t('Start John')),
            ),
          ),
        ),
      );
    } else {
      rows.add(
        TourTarget(
          id: 'plan',
          child: GalleryRow(
            title: t('Reading plans'),
            onTap: () => _open(context, plans()),
          ),
        ),
      );
    }

    if (_backUpDue(day)) rows.add(_backUp(context, day));
    return rows;
  }

  /// Whether there is enough here to be sorry to lose, and no recent copy.
  bool _backUpDue(int today) {
    final last = settings.backedUp;
    return userData.kept >= 5 &&
        (last == null || today - last >= 30) &&
        today >= settings.backupQuiet;
  }

  Widget _backUp(BuildContext context, int today) {
    final device = DeviceScope.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Divider(),
          const SizedBox(height: 12),
          Text(
            t('Keep your notes safe'),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 4),
          Text(
            t(
              'They live only on this phone. Save a backup somewhere else in case it is lost.',
            ),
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
                child: Text(t('Back up now')),
              ),
              TextButton(
                onPressed: () => settings.backupQuiet = today + 30,
                child: Text(t('Not now')),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
