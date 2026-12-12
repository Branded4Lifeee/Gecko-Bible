import 'package:flutter/material.dart';

import '../compare/parallels_screen.dart';
import '../compare/retold_screen.dart';
import '../connect/connect_screen.dart';
import '../connect/web_screen.dart';
import '../data/bible_repository.dart';
import '../data/user_data.dart';
import '../guide/guide_screen.dart';
import '../i18n/i18n.dart';
import '../library/timeline_screen.dart';
import '../memory/memory_screen.dart';
import '../plans_screen.dart';
import '../prayer/daily_prayer_screen.dart';
import '../prayer/prayer_journal_screen.dart';
import '../settings.dart';
import '../tour/tour_target.dart';
import '../ui/gallery.dart';
import 'aramaic_screen.dart';
import 'book_guides_screen.dart';
import 'calendar_screen.dart';
import 'kinds_screen.dart';
import 'charts_screen.dart';
import 'learn_screen.dart';
import 'dictionary_screen.dart';
import 'maps_screen.dart';
import 'quotes_screen.dart';
import 'sermons_screen.dart';
import 'study_packs.dart';
import 'variants_screen.dart';
import 'paths_screen.dart';
import 'topics_screen.dart';
import 'tyndale_views.dart';

/// The ways of studying, each behind a strip of its own picture.
class StudyHome extends StatelessWidget {
  const StudyHome({
    super.key,
    required this.repository,
    required this.settings,
    required this.userData,
    required this.onGo,
    required this.verse,
    this.onUrgent,
    this.only,
    this.header = true,
  });

  final BibleRepository repository;
  final Settings settings;
  final UserData userData;
  final ValueChanged<Passage> onGo;

  /// The verse the reader is on, where Connections starts.
  final Passage Function() verse;

  /// Called when urgent help appears, so that nothing is left covering it.
  final VoidCallback? onUrgent;

  /// The ways to show, in this order (an Explore room); null for all.
  final List<String>? only;

  /// Whether to show the tab's own heading.
  final bool header;

  /// Opens a page that may return a passage to read.
  Future<void> _open(BuildContext context, WidgetBuilder page) async {
    final picked = await Navigator.of(
      context,
    ).push<Passage>(MaterialPageRoute(builder: page));
    if (picked != null && context.mounted) onGo(picked);
  }

  @override
  Widget build(BuildContext context) {
    final bands = <(String, String, String, int, WidgetBuilder)>[
      (
        'side',
        t('Side by side'),
        t('One story as different books tell it'),
        63,
        (_) => ParallelsScreen(repository: repository),
      ),
      (
        'retold',
        t('Told again'),
        t('Stories told twice, or retold by Josephus'),
        91,
        (_) => RetoldScreen(repository: repository),
      ),
      (
        'paths',
        t('Study paths'),
        t('Guided studies, a step at a time'),
        92,
        (_) => PathsScreen(
          repository: repository,
          userData: userData,
          settings: settings,
        ),
      ),
      (
        'packs',
        t('Study packs'),
        t('A plan, a theme and verses to learn, in one tap'),
        46,
        (_) => StudyPacksScreen(
          repository: repository,
          settings: settings,
          userData: userData,
        ),
      ),
      (
        'plans',
        t('Reading plans'),
        t('A little each day, with a daily reminder'),
        92,
        (_) => PlansScreen(
          repository: repository,
          settings: settings,
          userData: userData,
        ),
      ),
      (
        'memory',
        t('Learn by heart'),
        t('Keep verses in your memory'),
        46,
        (_) => MemoryScreen(repository: repository, userData: userData),
      ),
      (
        'connections',
        t('Connections'),
        t('Follow how one verse leads to another'),
        58,
        (page) => ConnectScreen(
          repository: repository,
          start: verse(),
          onGo: (passage) => Navigator.of(page).pop(passage),
        ),
      ),
      (
        'web',
        t('Every connection'),
        t('All the links between verses, at once'),
        38,
        (page) => WebScreen(
          repository: repository,
          onGo: (passage) => Navigator.of(page).pop(passage),
        ),
      ),
      (
        'kinds',
        t('Browse by kind'),
        t('Parables, miracles, prayers and promises'),
        75,
        (_) => KindsScreen(repository: repository),
      ),
      (
        'calendar',
        t('Feasts and seasons'),
        t('Church and Jewish feasts, with readings'),
        69,
        (_) => CalendarScreen(repository: repository),
      ),
      (
        'guides',
        t('Book guides'),
        t('Who wrote each book, and what to look for'),
        31,
        (page) => BookGuidesScreen(repository: repository),
      ),
      (
        'quotes',
        t('The Old Testament in the New'),
        t('Where the New Testament uses the old words'),
        57,
        (page) => QuotesScreen(repository: repository),
      ),
      (
        'charts',
        t('Charts and family trees'),
        t('Kings, journeys, feasts and who came from whom'),
        63,
        (page) => ChartsScreen(repository: repository),
      ),
      (
        'variants',
        t('Where the copies differ'),
        t('What the oldest manuscripts leave out'),
        15,
        (page) => VariantsScreen(repository: repository),
      ),
      (
        'learn',
        t('Learn Hebrew and Greek'),
        t('The letters, then the words you will meet most'),
        46,
        (_) => LearnScreen(repository: repository, settings: settings),
      ),
      (
        'dictionary',
        t('Dictionary'),
        t('People, places and words'),
        61,
        (_) => DictionaryScreen(study: repository.study),
      ),
      (
        'topics',
        t('Topics'),
        t('Every verse on a subject'),
        36,
        (_) => TopicsScreen(repository: repository),
      ),
      (
        'themes',
        t('Themes and people'),
        t('Study Bible articles to read'),
        44,
        (_) => ArticlesScreen(repository: repository),
      ),
      (
        'sermons',
        t('Sermon notes'),
        t('Notes for a sermon or study, with verses opened out'),
        68,
        (_) => SermonsScreen(repository: repository, settings: settings),
      ),
      (
        'prayer',
        t('Daily prayer'),
        t('Psalms, readings and the prayer book'),
        84,
        (_) => DailyPrayerScreen(repository: repository, settings: settings),
      ),
      (
        'journal',
        t('Prayer journal'),
        t('What you pray for, with verses and answered days'),
        69,
        (_) => PrayerJournalScreen(repository: repository, settings: settings),
      ),
      (
        'language',
        t('Aramaic'),
        t('The words Jesus spoke, and to hear them'),
        78,
        (_) => AramaicScreen(repository: repository),
      ),
      (
        'maps',
        t('Maps'),
        t('Where it happened'),
        59,
        (_) => MapsScreen(repository: repository),
      ),
      (
        'timeline',
        t('Timeline'),
        t('When the books were written'),
        6,
        (_) => TimelineScreen(repository: repository, userData: userData),
      ),
      (
        'feelings',
        t('How are you?'),
        t('Verses for what you are going through'),
        64,
        (page) => GuideScreen(
          repository: repository,
          userData: userData,
          settings: settings,
          onGo: (passage) => Navigator.of(page).pop(passage),
          onUrgent: onUrgent,
        ),
      ),
    ];
    final shown = switch (only) {
      null => bands,
      final ids => [
        for (final id in ids) ...bands.where((band) => band.$1 == id),
      ],
    };
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (header) TabHeader(title: t('Study')),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (id, title, under, art, page) in shown)
                TourTarget(
                  id: 'study-$id',
                  child: ArtBand(
                    art: heroArt(art),
                    title: title,
                    under: under,
                    onTap: () => _open(context, page),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
