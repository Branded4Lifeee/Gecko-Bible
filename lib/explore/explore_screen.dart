import 'package:flutter/material.dart';

import '../data/bible_repository.dart';
import '../data/user_data.dart';
import '../i18n/i18n.dart';
import '../library/library_screen.dart';
import '../search_screen.dart';
import '../settings.dart';
import '../stories/story_data.dart';
import '../study/study_home.dart';
import '../tour/tour_target.dart';
import '../ui/gallery.dart';

/// One room of Explore: a picture, and the ways in that it holds.
class ExploreRoom {
  const ExploreRoom(this.key, this.title, this.under, this.art, [this.bands]);

  final String key;
  final String title;
  final String under;
  final int art;

  /// The ways of studying in it (see [StudyHome]); null for the library.
  final List<String>? bands;
}

/// The rooms, as the website has them.
final exploreRooms = [
  ExploreRoom(
    'books',
    msg('Every book'),
    msg('All of them, by tradition and age, and the story books'),
    36,
  ),
  ExploreRoom('study', msg('Study'), msg('Guides, words and topics'), 63, [
    'guides',
    'side',
    'retold',
    'quotes',
    'variants',
    'dictionary',
    'topics',
    'themes',
    'kinds',
    'connections',
    'sermons',
  ]),
  ExploreRoom('learn', msg('Learn'), msg('Plans, paths, languages'), 46, [
    'packs',
    'plans',
    'paths',
    'memory',
    'learn',
    'language',
  ]),
  ExploreRoom(
    'see',
    msg('Maps and time'),
    msg('Places, timeline, charts'),
    59,
    ['maps', 'timeline', 'charts', 'web'],
  ),
  ExploreRoom('pray', msg('Pray'), msg('Daily prayer, seasons, comfort'), 84, [
    'prayer',
    'journal',
    'calendar',
    'feelings',
  ]),
];

/// Every way into the Bible beyond the chapter being read: search, then a few
/// rooms with a picture each.
class ExploreScreen extends StatelessWidget {
  const ExploreScreen({
    super.key,
    required this.repository,
    required this.settings,
    required this.userData,
    required this.onGo,
    required this.verse,
    this.storyBook,
    this.onUrgent,
  });

  final BibleRepository repository;
  final Settings settings;
  final UserData userData;
  final ValueChanged<Passage> onGo;

  /// The verse the reader is on.
  final Passage Function() verse;
  final Widget Function(StoryBook book, Stories stories)? storyBook;
  final VoidCallback? onUrgent;

  /// Opens a page that may return a passage to read.
  Future<void> _open(BuildContext context, WidgetBuilder page) async {
    final picked = await Navigator.of(
      context,
    ).push<Passage>(MaterialPageRoute(builder: page));
    if (picked != null && context.mounted) onGo(picked);
  }

  Widget _room(BuildContext page, ExploreRoom room) {
    void go(Passage passage) => Navigator.of(page).pop(passage);
    final bands = room.bands;
    if (bands == null) {
      return Scaffold(
        body: Stack(
          children: [
            LibraryScreen(
              repository: repository,
              settings: settings,
              userData: userData,
              onGo: go,
              storyBook: storyBook,
            ),
            const SafeArea(
              child: Padding(padding: EdgeInsets.all(4), child: BackButton()),
            ),
          ],
        ),
      );
    }
    return GalleryScaffold(
      title: t(room.title),
      plain: true,
      body: StudyHome(
        repository: repository,
        settings: settings,
        userData: userData,
        onGo: go,
        verse: verse,
        onUrgent: onUrgent,
        only: bands,
        header: false,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TabHeader(title: t('Explore')),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
            child: TourTarget(
              id: 'explore-search',
              child: Material(
                color: theme.colorScheme.surfaceContainerLow,
                shape: StadiumBorder(
                  side: BorderSide(color: theme.colorScheme.outlineVariant),
                ),
                child: InkWell(
                  customBorder: const StadiumBorder(),
                  onTap: () => _open(
                    context,
                    (_) => SearchScreen(
                      repository: repository,
                      userData: userData,
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 14,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.search,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            t('Search the Bible, people, places and words'),
                            style: theme.textTheme.bodyLarge?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          TourTarget(
            id: 'explore-rooms',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final room in exploreRooms)
                  ArtBand(
                    art: heroArt(room.art),
                    title: t(room.title),
                    under: t(room.under),
                    onTap: () => _open(context, (page) => _room(page, room)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
