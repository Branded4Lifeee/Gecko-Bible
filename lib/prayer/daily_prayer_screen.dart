/// Daily prayer: Morning, Noonday and Evening Prayer and Compline, with the day's
/// psalms, readings and collect from the Daily Office lectionary.
library;

import 'package:flutter/material.dart';

import '../data/bible_repository.dart';
import '../data/prayerbook.dart';
import '../settings.dart';
import '../ui/gallery.dart';
import 'prayer_book_screen.dart';
import 'service_view.dart';

const _months = [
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

const _days = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

/// "Monday, December 7".
String longDate(DateTime date) =>
    '${_days[date.weekday - 1]}, ${_months[date.month - 1]} ${date.day}';

/// "Psalm 25 · Isa 5:8–12, 18–23 · 1 Thess 5:1–11".
String officeSummary(OfficeAppointment office) {
  final psalms = office.psalms.map(
    (text) => PsalmRef.parse(text)?.label ?? text,
  );
  return [
    ...psalms,
    ...office.readings.map((reading) => reading.citation),
  ].join(' · ');
}

/// The services of the day, and which book of the prayer book each is read from.
enum Office {
  morning('Morning Prayer', 'morning-rite-one', 'morning-rite-two'),
  noonday('Noonday Prayer', 'noonday', 'noonday'),
  evening('Evening Prayer', 'evening-rite-one', 'evening-rite-two'),
  compline('Compline', 'compline', 'compline'),
  worship('An Order of Worship for the Evening', 'owe', 'owe');

  const Office(this.title, this.traditional, this.modern);

  /// The four of every day, in the order of the day.
  static const daily = [morning, noonday, evening, compline];

  final String title;
  final String traditional;
  final String modern;
}

/// Pops with a [Passage] when the reader chooses to open a reading.
class DailyPrayerScreen extends StatefulWidget {
  const DailyPrayerScreen({
    super.key,
    required this.repository,
    required this.settings,
    this.now,
  });

  final BibleRepository repository;
  final Settings settings;

  /// Tests fix the day.
  final DateTime? now;

  @override
  State<DailyPrayerScreen> createState() => _DailyPrayerScreenState();
}

class _DailyPrayerScreenState extends State<DailyPrayerScreen> {
  late final today = widget.now ?? DateTime.now();
  late var date = DateTime(today.year, today.month, today.day);

  PrayerBookRepository get prayer => widget.repository.prayer;

  bool get isToday =>
      date.year == today.year &&
      date.month == today.month &&
      date.day == today.day;

  void _step(int days) =>
      setState(() => date = DateTime(date.year, date.month, date.day + days));

  Future<void> _open(Widget screen) async {
    final picked = await Navigator.of(
      context,
    ).push<Passage>(MaterialPageRoute(builder: (_) => screen));
    if (picked != null && mounted) Navigator.of(context).pop(picked);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final day = prayer.churchDay(date);
    final appointment = prayer.appointment(day);
    final bottom = MediaQuery.paddingOf(context).bottom + 28;
    return GalleryScaffold(
      title: 'Daily prayer',
      art: heroArt(84),
      body: ListenableBuilder(
        listenable: widget.settings,
        builder: (context, _) => ListView(
          padding: EdgeInsets.only(bottom: bottom),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 0),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Day before',
                    icon: const Icon(Icons.chevron_left),
                    onPressed: () => _step(-1),
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        Semantics(
                          header: true,
                          child: Text(
                            longDate(date),
                            style: theme.textTheme.titleLarge,
                          ),
                        ),
                        Text(
                          appointment.title,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: theme.colorScheme.primary,
                          ),
                        ),
                        Text(
                          '${day.weekName} · Year ${day.year == 1 ? 'One' : 'Two'}',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Day after',
                    icon: const Icon(Icons.chevron_right),
                    onPressed: () => _step(1),
                  ),
                ],
              ),
            ),
            if (!isToday)
              Align(
                child: TextButton(
                  onPressed: () => setState(
                    () => date = DateTime(today.year, today.month, today.day),
                  ),
                  child: const Text('Back to today'),
                ),
              ),
            if (appointment.note.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                child: Text(appointment.note, style: theme.textTheme.bodySmall),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
              child: SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: false, label: Text('Modern wording')),
                  ButtonSegment(
                    value: true,
                    label: Text('Traditional wording'),
                  ),
                ],
                selected: {widget.settings.prayerTraditional},
                onSelectionChanged: (chosen) =>
                    widget.settings.prayerTraditional = chosen.first,
              ),
            ),
            for (final office in Office.daily)
              GalleryRow(
                title: office.title,
                under: switch (office) {
                  Office.morning => officeSummary(appointment.morning),
                  Office.evening => officeSummary(appointment.evening),
                  Office.noonday => 'A short prayer for the middle of the day',
                  _ => 'Prayers at the close of the day',
                },
                onTap: () => _open(
                  OfficeScreen(
                    repository: widget.repository,
                    settings: widget.settings,
                    office: office,
                    date: date,
                  ),
                ),
              ),
            GalleryRow(
              title: 'Prayer book',
              under: 'Psalms, canticles, collects, the Great Litany and more',
              onTap: () => _open(
                PrayerBookScreen(
                  repository: widget.repository,
                  settings: widget.settings,
                  now: today,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
              child: Text(prayerBookCredit, style: theme.textTheme.bodySmall),
            ),
          ],
        ),
      ),
    );
  }
}

/// One service, set out for the day it is read on. Pops with a [Passage] when
/// the reader chooses to open a reading.
class OfficeScreen extends StatelessWidget {
  const OfficeScreen({
    super.key,
    required this.repository,
    required this.settings,
    required this.office,
    required this.date,
  });

  final BibleRepository repository;
  final Settings settings;
  final Office office;
  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final prayer = repository.prayer;
    final day = prayer.churchDay(date);
    final appointment = prayer.appointment(day);
    return GalleryScaffold(
      plain: true,
      title: office.title,
      body: ListenableBuilder(
        listenable: settings,
        builder: (context, _) {
          final traditional = settings.prayerTraditional;
          final service = prayer.service(
            traditional ? office.traditional : office.modern,
          );
          if (service == null) {
            return const Center(child: Text('This service is not here.'));
          }
          final today = switch (office) {
            Office.morning => appointment.morning,
            Office.evening || Office.worship => appointment.evening,
            _ => null,
          };
          final psalms = today == null || today.psalms.isEmpty
              ? null
              : PsalmsBlock(repository: repository, psalms: today.psalms);
          final readings = today == null || today.readings.isEmpty
              ? null
              : ReadingsBlock(
                  repository: repository,
                  readings: today.readings,
                  onGo: (passage) => Navigator.of(context).pop(passage),
                );
          return SelectionArea(
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                20,
                0,
                20,
                MediaQuery.paddingOf(context).bottom + 40,
              ),
              children: [
                Text(longDate(date), style: theme.textTheme.titleLarge),
                Text(
                  appointment.title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 10),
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
                ServiceView(
                  service: service,
                  seasons: sentenceSeasons(day),
                  before: {
                    if (psalms != null) ...{
                      'psalms': psalms,
                      'selection-from-the-psalter': psalms,
                    },
                    if (readings != null) ...{
                      'lessons': readings,
                      'bible-reading': readings,
                    },
                  },
                  afterRubric: {
                    'The Collect of the Day': CollectBlock(
                      collect: prayer.collectOf(day, traditional: traditional),
                    ),
                  },
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 24),
                  child: Text(
                    prayerBookCredit,
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
