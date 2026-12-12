import 'package:flutter/material.dart';

import '../data/bible_repository.dart';
import '../data/reading_plan.dart';
import '../data/topics.dart';
import '../data/user_data.dart';
import '../i18n/i18n.dart';
import '../memory/memory_screen.dart';
import '../plans_screen.dart';
import '../settings.dart';
import '../ui/gallery.dart';
import 'topics_screen.dart';

/// A ready-made course: a reading plan, a theme to follow through the Bible and
/// verses to learn by heart, taken up in one tap. The same packs, with the same
/// keys, are on the website (web/src/lib/packs.ts), so a backup or sync carries
/// a pack's plan both ways: it is kept as a plan of the reader's own.
class StudyPack {
  const StudyPack({
    required this.id,
    required this.title,
    required this.about,
    required this.chapters,
    required this.topic,
    required this.topicName,
    required this.verses,
  });

  final String id;
  final String title;
  final String about;

  /// One chapter a day, in order.
  final List<Passage> chapters;

  /// A Nave's topic id.
  final int topic;
  final String topicName;
  final List<Passage> verses;

  String get planKey => 'own.pack-$id';
}

List<Passage> _run(int book, int from, int to) => [
  for (var c = from; c <= to; c++) Passage(book, c),
];

final studyPacks = [
  StudyPack(
    id: 'romans',
    title: msg('Romans, a chapter a day'),
    about: msg(
      'The good news set out from start to finish, with what it means to be made right with God.',
    ),
    chapters: _run(60, 1, 16),
    topic: 2890,
    topicName: msg('Justification'),
    verses: const [
      Passage(60, 3, 23),
      Passage(60, 5, 8),
      Passage(60, 6, 23),
      Passage(60, 8, 1),
      Passage(60, 8, 28),
      Passage(60, 12, 2),
    ],
  ),
  StudyPack(
    id: 'hard-times',
    title: msg('Psalms for hard times'),
    about: msg(
      'Psalms prayed in fear, grief and waiting, and the trust they come back to.',
    ),
    chapters: [
      for (final n in const [13, 23, 27, 31, 34, 40, 42, 46, 56, 61, 62, 71])
        Passage(19, n),
      for (final n in const [77, 86, 91, 103, 116, 121, 130, 139, 142])
        Passage(19, n),
    ],
    topic: 4734,
    topicName: msg('Suffering'),
    verses: const [
      Passage(19, 34, 18),
      Passage(19, 46, 1),
      Passage(19, 55, 22),
      Passage(19, 23, 4),
      Passage(19, 121, 2),
    ],
  ),
  StudyPack(
    id: 'john',
    title: msg('Meet Jesus in John'),
    about: msg(
      'The fourth Gospel in three weeks: who Jesus is, and why it matters to believe.',
    ),
    chapters: _run(58, 1, 21),
    topic: 1783,
    topicName: msg('Faith'),
    verses: const [
      Passage(58, 1, 1),
      Passage(58, 3, 16),
      Passage(58, 11, 25),
      Passage(58, 14, 6),
      Passage(58, 15, 5),
    ],
  ),
  StudyPack(
    id: 'proverbs',
    title: msg('A month of Proverbs'),
    about: msg(
      'One chapter for each day of the month: plain wisdom for work, words and friends.',
    ),
    chapters: _run(20, 1, 31),
    topic: 5156,
    topicName: msg('Wisdom'),
    verses: const [
      Passage(20, 3, 5),
      Passage(20, 3, 6),
      Passage(20, 4, 23),
      Passage(20, 16, 3),
      Passage(20, 18, 10),
    ],
  ),
  StudyPack(
    id: 'mark',
    title: msg('Mark, the Gospel in action'),
    about: msg('The shortest Gospel, fast and full of what Jesus did.'),
    chapters: _run(56, 1, 16),
    topic: 3386,
    topicName: msg('Miracles'),
    verses: const [
      Passage(56, 1, 15),
      Passage(56, 8, 34),
      Passage(56, 10, 45),
      Passage(56, 11, 24),
    ],
  ),
  StudyPack(
    id: 'hope',
    title: msg('Comfort and hope in Isaiah'),
    about: msg(
      'Isaiah 40 to 66: comfort for people far from home, and the servant who would come.',
    ),
    chapters: _run(23, 40, 66),
    topic: 2378,
    topicName: msg('Hope'),
    verses: const [
      Passage(23, 40, 31),
      Passage(23, 41, 10),
      Passage(23, 43, 2),
      Passage(23, 53, 5),
      Passage(23, 55, 8),
    ],
  ),
];

/// Whether the pack's plan has been taken up.
bool packStarted(Settings settings, StudyPack pack) =>
    settings.ownPlans.any((plan) => plan.key == pack.planKey);

/// Takes up a pack: its plan becomes one of the reader's own and the one worked
/// on, and its verses go into Learn by heart. Verses already being learned keep
/// their place. The title is kept in the language shown at the time.
void startPack(Settings settings, UserData userData, StudyPack pack) {
  settings.saveOwnPlan(
    ReadingPlan.own(
      pack.planKey,
      t(pack.title),
      pack.chapters,
      pack.chapters.length,
    ),
  );
  settings.activePlan = pack.planKey;
  for (final verse in pack.verses) {
    if (!userData.isLearning(verse)) userData.learn(verse);
  }
}

/// The day to read next: the first not yet ticked.
int packNext(Settings settings, StudyPack pack) {
  final done = settings.daysRead(pack.planKey);
  var next = 0;
  while (next < pack.chapters.length && done.contains(next)) {
    next++;
  }
  return next;
}

/// Every pack. Pops with a [Passage] to read.
class StudyPacksScreen extends StatelessWidget {
  const StudyPacksScreen({
    super.key,
    required this.repository,
    required this.settings,
    required this.userData,
  });

  final BibleRepository repository;
  final Settings settings;
  final UserData userData;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) => GalleryScaffold(
        title: t('Study packs'),
        body: ListView(
          padding: EdgeInsets.only(
            bottom: MediaQuery.paddingOf(context).bottom + 24,
          ),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: Text(
                t(
                  'A ready-made course: a reading plan, a theme to follow and verses to learn, all started with one tap.',
                ),
              ),
            ),
            for (final pack in studyPacks)
              GalleryRow(
                title: t(pack.title),
                under: _under(pack),
                onTap: () async {
                  final picked = await Navigator.of(context).push<Passage>(
                    MaterialPageRoute(
                      builder: (_) => StudyPackScreen(
                        repository: repository,
                        settings: settings,
                        userData: userData,
                        pack: pack,
                      ),
                    ),
                  );
                  if (picked != null && context.mounted) {
                    Navigator.of(context).pop(picked);
                  }
                },
              ),
          ],
        ),
      ),
    );
  }

  String _under(StudyPack pack) {
    final days = pack.chapters.length;
    if (packStarted(settings, pack)) {
      final next = packNext(settings, pack);
      return next >= days
          ? t('Finished')
          : fill(t('Day {n} of {all}'), {'n': next + 1, 'all': days});
    }
    return [
      fill(t('{n} days'), {'n': days}),
      t(pack.topicName),
      fill(t('{n} verses'), {'n': pack.verses.length}),
    ].join(' · ');
  }
}

/// One pack: what is in it, and once started, where the reader is in each part.
class StudyPackScreen extends StatelessWidget {
  const StudyPackScreen({
    super.key,
    required this.repository,
    required this.settings,
    required this.userData,
    required this.pack,
  });

  final BibleRepository repository;
  final Settings settings;
  final UserData userData;
  final StudyPack pack;

  String _name(Passage p) =>
      '${repository.book(p.book).name} ${p.chapter}'
      '${p.verse == null ? '' : ':${p.verse}'}';

  Future<void> _openTheme(BuildContext context) async {
    final topic = repository.topics.all
        .where((each) => each.id == pack.topic)
        .firstOrNull;
    if (topic == null) return;
    final steps = themeSteps(repository.topics.parts(topic), [
      for (final b in repository.books) b.id,
    ]);
    if (steps.isEmpty) return;
    final picked = await Navigator.of(context).push<Passage>(
      MaterialPageRoute(
        builder: (_) => ThemeFollowScreen(
          repository: repository,
          topic: topic,
          steps: steps,
        ),
      ),
    );
    if (picked != null && context.mounted) Navigator.of(context).pop(picked);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([settings, userData]),
      builder: (context, _) {
        final theme = Theme.of(context);
        final scheme = theme.colorScheme;
        final days = pack.chapters.length;
        final started = packStarted(settings, pack);
        final next = packNext(settings, pack);
        final place = settings.themeStep(pack.topic);
        Widget part(String text) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('❧  ', style: TextStyle(color: scheme.primary)),
              Expanded(child: Text(text)),
            ],
          ),
        );
        Widget heading(String text) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 4),
          child: Text(
            text.toUpperCase(),
            style: theme.textTheme.labelMedium?.copyWith(
              color: scheme.onSurfaceVariant,
              letterSpacing: 1.2,
            ),
          ),
        );
        return GalleryScaffold(
          title: t(pack.title),
          body: ListView(
            padding: EdgeInsets.only(
              bottom: MediaQuery.paddingOf(context).bottom + 24,
            ),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(t(pack.about)),
                    const SizedBox(height: 12),
                    part(fill(t('A reading plan of {n} days'), {'n': days})),
                    part(
                      fill(
                        t(
                          'The theme of {theme}, followed through the whole Bible',
                        ),
                        {'theme': t(pack.topicName)},
                      ),
                    ),
                    part(
                      fill(t('{n} verses to learn by heart'), {
                        'n': pack.verses.length,
                      }),
                    ),
                  ],
                ),
              ),
              if (!started) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                  child: FilledButton(
                    onPressed: () => startPack(settings, userData, pack),
                    child: Text(t('Start this pack')),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Text(
                    t(
                      'Adds the plan to Today and the verses to Learn by heart. Nothing is dated, so you cannot fall behind.',
                    ),
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                ),
              ] else ...[
                heading(t('Reading')),
                if (next >= days)
                  GalleryRow(title: t('Finished'), line: false)
                else
                  GalleryRow(
                    title: _name(pack.chapters[next]),
                    under: fill(t('Day {n} of {all}'), {
                      'n': next + 1,
                      'all': days,
                    }),
                    line: false,
                    onTap: () => Navigator.of(context).pop(pack.chapters[next]),
                  ),
                if (settings.plan(pack.planKey) case final plan?)
                  GalleryRow(
                    title: t('See every day'),
                    onTap: () async {
                      final picked = await Navigator.of(context).push<Passage>(
                        MaterialPageRoute(
                          builder: (_) => planScreen(
                            repository: repository,
                            settings: settings,
                            plan: plan,
                          ),
                        ),
                      );
                      if (picked != null && context.mounted) {
                        Navigator.of(context).pop(picked);
                      }
                    },
                  ),
                heading(t('Theme')),
                GalleryRow(
                  title: t(pack.topicName),
                  under: place > 0
                      ? fill(t('Passage {n}, carry on'), {'n': place + 1})
                      : t('Follow it one passage at a time'),
                  line: false,
                  onTap: () => _openTheme(context),
                ),
                heading(t('Learn by heart')),
                for (final verse in pack.verses)
                  GalleryRow(
                    title: _name(verse),
                    line: false,
                    leading: Icon(
                      userData.isLearning(verse)
                          ? Icons.check_circle
                          : Icons.radio_button_unchecked,
                      color: userData.isLearning(verse)
                          ? scheme.primary
                          : scheme.onSurfaceVariant,
                      size: 20,
                    ),
                    trailing: const SizedBox.shrink(),
                  ),
                GalleryRow(
                  title: t('Practise them'),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => MemoryScreen(
                        repository: repository,
                        userData: userData,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
