/// The Book of Common Prayer to browse: its services, psalter, canticles and
/// collects.
library;

import 'package:flutter/material.dart';

import '../data/bible_repository.dart';
import '../data/prayerbook.dart';
import '../settings.dart';
import '../ui/gallery.dart';
import 'daily_prayer_screen.dart';
import 'service_view.dart';

/// The rites of the book, as groups of services: a heading and the kind of
/// service the database files under it.
const _groups = [
  ('Prayers and thanksgivings', 'prayers'),
  ('The Holy Eucharist', 'eucharist'),
  ('Holy Baptism', 'baptism'),
  ('Pastoral offices', 'pastoral'),
  ('Special days', 'special'),
  ('The catechism', 'catechism'),
  ('Ordinations and other services of the bishop', 'episcopal'),
];

/// A line under a service in the list, where the name alone is not enough.
const _blurbs = {
  'prayers': 'For the world, the church, the nation, the home and the heart',
  'thanksgivings': 'For use after the collects, or on their own',
  'catechism':
      'Questions and answers on the faith, from creation to eternal life',
  'eucharist-one': 'In traditional language',
  'eucharist-two': 'In contemporary language',
  'eucharist-prayers': 'Six forms of prayer for the church and the world',
  'confirmation': 'With forms for reception and for renewing baptismal vows',
  'marriage': 'The wedding service',
  'marriage-order': 'When a wedding is held in another way',
  'marriage-civil': 'For a couple married by a civil authority',
  'birth': 'For the birth or adoption of a child',
  'reconciliation': 'Confession to a priest, in two forms',
  'sick': 'Visits, prayers and anointing',
  'death': 'Prayers for a person near death',
  'burial-one': 'In traditional language',
  'burial-two': 'In contemporary language',
  'burial-order': 'When the full service cannot be used',
  'baptism': 'With the Baptismal Covenant',
  'ash-wednesday': 'The beginning of Lent',
  'palm-sunday': 'The procession and the Passion',
  'maundy-thursday': 'The washing of feet and the stripping of the altar',
  'good-friday':
      'The Passion, the solemn collects and the veneration of the cross',
  'holy-saturday': 'A service of waiting at the tomb',
  'easter-vigil': 'Light, readings, baptism and the first Eucharist of Easter',
};

/// Pops with a [Passage] when the reader chooses to open a reading.
class PrayerBookScreen extends StatelessWidget {
  const PrayerBookScreen({
    super.key,
    required this.repository,
    required this.settings,
    required this.now,
  });

  final BibleRepository repository;
  final Settings settings;
  final DateTime now;

  PrayerBookRepository get prayer => repository.prayer;

  Future<void> _open(BuildContext context, Widget screen) async {
    final picked = await Navigator.of(
      context,
    ).push<Passage>(MaterialPageRoute(builder: (_) => screen));
    if (picked != null && context.mounted) Navigator.of(context).pop(picked);
  }

  Widget _heading(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 20, 20, 6),
    child: Semantics(
      header: true,
      child: Text(text, style: Theme.of(context).textTheme.titleLarge),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final today = DateTime(now.year, now.month, now.day);
    final bottom = MediaQuery.paddingOf(context).bottom + 28;
    return GalleryScaffold(
      title: 'Prayer book',
      art: heroArt(84),
      body: ListView(
        padding: EdgeInsets.only(bottom: bottom),
        children: [
          _heading(context, 'The Daily Office'),
          for (final office in Office.values)
            GalleryRow(
              title: office.title,
              under: office == Office.worship
                  ? 'A service of light for the evening'
                  : null,
              onTap: () => _open(
                context,
                OfficeScreen(
                  repository: repository,
                  settings: settings,
                  office: office,
                  date: today,
                ),
              ),
            ),
          for (final (id, name) in prayer.services('devotion'))
            GalleryRow(
              title: 'Devotion: $name',
              under: 'A short prayer for one person or a family',
              onTap: () =>
                  _open(context, ServiceScreen(repository: repository, id: id)),
            ),
          _heading(context, 'The Psalter'),
          GalleryRow(
            title: 'The Psalms',
            under: 'All one hundred fifty',
            onTap: () => _open(context, PsalterScreen(repository: repository)),
          ),
          GalleryRow(
            title: 'Psalms for each day of the month',
            under: 'The whole Psalter in thirty days',
            onTap: () =>
                _open(context, PsalmDaysScreen(repository: repository)),
          ),
          _heading(context, 'Songs and prayers'),
          GalleryRow(
            title: 'Canticles',
            under: 'The songs of the Bible and of the church, 1–21',
            onTap: () =>
                _open(context, CanticlesScreen(repository: repository)),
          ),
          GalleryRow(
            title: 'Collects',
            under: 'For the church year, holy days and special needs',
            onTap: () => _open(
              context,
              CollectsScreen(repository: repository, settings: settings),
            ),
          ),
          GalleryRow(
            title: 'The Great Litany',
            under: 'A long prayer of petition, said in procession or kneeling',
            onTap: () => _open(
              context,
              ServiceScreen(repository: repository, id: 'litany'),
            ),
          ),
          for (final (heading, kind) in _groups)
            if (prayer.services(kind).isNotEmpty) ...[
              _heading(context, heading),
              for (final (id, name) in prayer.services(kind))
                GalleryRow(
                  title: name,
                  under: _blurbs[id],
                  onTap: () => _open(
                    context,
                    ServiceScreen(repository: repository, id: id),
                  ),
                ),
            ],
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
            child: Text(
              prayerBookCredit,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}

/// A service with nothing in it that changes from day to day.
class ServiceScreen extends StatelessWidget {
  const ServiceScreen({super.key, required this.repository, required this.id});

  final BibleRepository repository;
  final String id;

  @override
  Widget build(BuildContext context) {
    final service = repository.prayer.service(id);
    return GalleryScaffold(
      plain: true,
      title: service?.name ?? 'Prayer book',
      body: service == null
          ? const Center(child: Text('This service is not here.'))
          : SelectionArea(
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  20,
                  0,
                  20,
                  MediaQuery.paddingOf(context).bottom + 40,
                ),
                children: [ServiceView(service: service)],
              ),
            ),
    );
  }
}

/// The hundred and fifty psalms.
class PsalterScreen extends StatelessWidget {
  const PsalterScreen({super.key, required this.repository});

  final BibleRepository repository;

  @override
  Widget build(BuildContext context) {
    return GalleryScaffold(
      plain: true,
      title: 'The Psalms',
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          MediaQuery.paddingOf(context).bottom + 32,
        ),
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var number = 1; number <= 150; number++)
                SizedBox(
                  width: 56,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(56, 44),
                    ),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => PsalmScreen(
                          repository: repository,
                          refs: ['$number'],
                          title: 'Psalm $number',
                        ),
                      ),
                    ),
                    child: Text('$number'),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// One or more psalms, one after another.
class PsalmScreen extends StatelessWidget {
  const PsalmScreen({
    super.key,
    required this.repository,
    required this.refs,
    required this.title,
  });

  final BibleRepository repository;
  final List<String> refs;
  final String title;

  @override
  Widget build(BuildContext context) {
    return GalleryScaffold(
      plain: true,
      title: title,
      body: SelectionArea(
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            20,
            0,
            20,
            MediaQuery.paddingOf(context).bottom + 40,
          ),
          children: [PsalmsBlock(repository: repository, psalms: refs)],
        ),
      ),
    );
  }
}

/// The Psalter as thirty days: a day of the month, morning and evening.
class PsalmDaysScreen extends StatelessWidget {
  const PsalmDaysScreen({super.key, required this.repository});

  final BibleRepository repository;

  String _range(List<String> refs) =>
      refs.length == 1 ? refs.first : '${refs.first}–${refs.last}';

  @override
  Widget build(BuildContext context) {
    final prayer = repository.prayer;
    return GalleryScaffold(
      plain: true,
      title: 'Psalms for each day',
      body: ListView(
        padding: EdgeInsets.only(
          bottom: MediaQuery.paddingOf(context).bottom + 32,
        ),
        children: [
          for (var day = 1; day <= 30; day++)
            Builder(
              builder: (context) {
                final (am, pm) = prayer.psalmsOfMonthDay(day);
                return GalleryRow(
                  title: 'Day $day',
                  under: 'Morning ${_range(am)}. Evening ${_range(pm)}.',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => PsalmScreen(
                        repository: repository,
                        refs: [...am, ...pm],
                        title: 'Day $day',
                      ),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

/// The twenty-one canticles.
class CanticlesScreen extends StatelessWidget {
  const CanticlesScreen({super.key, required this.repository});

  final BibleRepository repository;

  @override
  Widget build(BuildContext context) {
    final canticles = repository.prayer.canticles();
    return GalleryScaffold(
      plain: true,
      title: 'Canticles',
      body: ListView(
        padding: EdgeInsets.only(
          bottom: MediaQuery.paddingOf(context).bottom + 32,
        ),
        children: [
          for (final canticle in canticles)
            GalleryRow(
              title: '${canticle.number}. ${canticle.title}',
              under: canticle.latin.isEmpty ? canticle.source : canticle.latin,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => CanticleScreen(canticle: canticle),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class CanticleScreen extends StatelessWidget {
  const CanticleScreen({super.key, required this.canticle});

  final Canticle canticle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GalleryScaffold(
      plain: true,
      title: canticle.title,
      body: SelectionArea(
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            20,
            0,
            20,
            MediaQuery.paddingOf(context).bottom + 40,
          ),
          children: [
            if (canticle.latin.isNotEmpty)
              Text(
                canticle.latin,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontStyle: FontStyle.italic,
                ),
              ),
            if (canticle.source.isNotEmpty)
              Text(canticle.source, style: theme.textTheme.bodySmall),
            if (canticle.note.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(canticle.note, style: theme.textTheme.bodySmall),
              ),
            const SizedBox(height: 12),
            for (final line in canticle.lines)
              line.startsWith('# ')
                  ? Padding(
                      padding: const EdgeInsets.only(top: 14, bottom: 4),
                      child: Text(
                        line.substring(2),
                        style: theme.textTheme.titleMedium,
                      ),
                    )
                  : Padding(
                      padding: const EdgeInsets.only(bottom: 9),
                      child: Text(
                        line,
                        style: TextStyle(
                          fontFamily: 'Spectral',
                          fontSize: 17,
                          height: 1.55,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                    ),
          ],
        ),
      ),
    );
  }
}

/// The collects, in the wording the reader has chosen.
class CollectsScreen extends StatelessWidget {
  const CollectsScreen({
    super.key,
    required this.repository,
    required this.settings,
  });

  final BibleRepository repository;
  final Settings settings;

  static const _groups = [
    ('church-year', 'Church year'),
    ('holy-days', 'Holy days'),
    ('common-of-saints', 'Common of saints'),
    ('various-occasions', 'Various occasions'),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GalleryScaffold(
      plain: true,
      title: 'Collects',
      body: ListenableBuilder(
        listenable: settings,
        builder: (context, _) {
          final traditional = settings.prayerTraditional;
          return ListView(
            padding: EdgeInsets.fromLTRB(
              20,
              0,
              20,
              MediaQuery.paddingOf(context).bottom + 32,
            ),
            children: [
              SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: false, label: Text('Modern')),
                  ButtonSegment(value: true, label: Text('Traditional')),
                ],
                selected: {traditional},
                onSelectionChanged: (chosen) =>
                    settings.prayerTraditional = chosen.first,
              ),
              for (final (group, name) in _groups)
                Theme(
                  data: theme.copyWith(dividerColor: Colors.transparent),
                  child: ExpansionTile(
                    key: PageStorageKey(group),
                    tilePadding: EdgeInsets.zero,
                    title: Text(name, style: theme.textTheme.titleMedium),
                    children: [
                      for (final collect in repository.prayer.collects(
                        group,
                        traditional: traditional,
                      ))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                collect.title,
                                style: theme.textTheme.labelLarge?.copyWith(
                                  color: theme.colorScheme.primary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              SelectableText(
                                collect.text,
                                style: TextStyle(
                                  fontFamily: 'Spectral',
                                  fontSize: 16.5,
                                  height: 1.5,
                                  color: theme.colorScheme.onSurface,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
