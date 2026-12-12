import 'package:flutter/material.dart';

import '../data/bible_repository.dart';
import '../data/user_data.dart';
import '../device/device.dart';
import '../i18n/i18n.dart';
import '../prayer/prayer_journal_screen.dart';
import '../settings.dart';
import '../study/sermons_screen.dart';
import '../ui/gallery.dart';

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

/// What a year held, counted from what is kept on the phone.
class YearInBible {
  YearInBible(
    this.year,
    BibleRepository repository,
    UserData userData,
    Settings settings,
  ) {
    final read = userData.chaptersRead();
    for (final MapEntry(key: (book, _), value: at) in read.entries) {
      final when = DateTime.fromMillisecondsSinceEpoch(at);
      if (when.year != year) continue;
      chapters++;
      perMonth[when.month - 1]++;
      days.add(DateUtils.dateOnly(when));
      byBook[book] = (byBook[book] ?? 0) + 1;
    }
    for (final book in repository.books) {
      if (book.chapters == 0) continue;
      final all = [for (var c = 1; c <= book.chapters; c++) read[(book.id, c)]];
      if (all.every(
        (at) =>
            at != null && DateTime.fromMillisecondsSinceEpoch(at).year == year,
      )) {
        finished.add(book.name);
      }
    }
    sermons = sermonsOf(
      settings,
    ).where((s) => s.date.startsWith('$year')).length;
    answeredPrayers =
        prayersIn(
            settings,
          ).where((p) => p.answered.startsWith('$year')).toList()
          ..sort((a, b) => a.answered.compareTo(b.answered));
    answered = answeredPrayers.length;
    learning = userData.memories().length;
    final marks = userData.all();
    notes = marks.where((m) => m.$2.note.isNotEmpty).length;
    highlights = marks.where((m) => m.$2.highlight != null).length;
  }

  final int year;
  var chapters = 0;
  final perMonth = List.filled(12, 0);
  final days = <DateTime>{};
  final byBook = <int, int>{};
  final finished = <String>[];
  var sermons = 0;
  var answered = 0;

  /// The prayers answered this year, the earliest first.
  var answeredPrayers = <Prayer>[];
  var learning = 0;
  var notes = 0;
  var highlights = 0;

  int get busiest {
    var best = 0;
    for (var m = 1; m < 12; m++) {
      if (perMonth[m] > perMonth[best]) best = m;
    }
    return best;
  }

  String summary() =>
      'My $year in the Bible: $chapters chapters read on ${days.length} '
      'days${finished.isEmpty ? '' : ', ${finished.length} books finished'}. '
      'Branded 4 Life Study Bible.';
}

/// Your year: a look back over what was read, written and learned.
class YourYearScreen extends StatefulWidget {
  const YourYearScreen({
    super.key,
    required this.repository,
    required this.userData,
    required this.settings,
  });

  final BibleRepository repository;
  final UserData userData;
  final Settings settings;

  @override
  State<YourYearScreen> createState() => _YourYearScreenState();
}

class _YourYearScreenState extends State<YourYearScreen> {
  var year = DateTime.now().year;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final years = {
      DateTime.now().year,
      for (final at in widget.userData.chaptersRead().values)
        DateTime.fromMillisecondsSinceEpoch(at).year,
      for (final p in prayersIn(widget.settings))
        if (int.tryParse(p.answered.split('-').first) case final y?) y,
    }.toList()..sort((a, b) => b.compareTo(a));
    final y = YearInBible(
      year,
      widget.repository,
      widget.userData,
      widget.settings,
    );
    final top = y.perMonth.reduce((a, b) => a > b ? a : b);
    final books =
        (y.byBook.entries.toList()..sort((a, b) => b.value.compareTo(a.value)))
            .take(3)
            .map((e) => '${widget.repository.book(e.key).name} (${e.value})');
    final device = DeviceScope.of(context);
    final facts = [
      if (y.sermons > 0)
        '${y.sermons} ${y.sermons == 1 ? 'set' : 'sets'} of sermon notes',
      if (y.answered > 0)
        '${y.answered} answered ${y.answered == 1 ? 'prayer' : 'prayers'}',
      if (y.notes > 0)
        '${y.notes} verse ${y.notes == 1 ? 'note' : 'notes'} kept in all',
      if (y.highlights > 0)
        '${y.highlights} ${y.highlights == 1 ? 'verse' : 'verses'} '
            'highlighted in all',
      if (y.learning > 0)
        '${y.learning} ${y.learning == 1 ? 'verse' : 'verses'} being learned '
            'by heart',
    ];
    return GalleryScaffold(
      title: 'Your $year',
      plain: true,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          if (years.length > 1)
            Wrap(
              spacing: 8,
              children: [
                for (final each in years)
                  ChoiceChip(
                    label: Text('$each'),
                    selected: each == year,
                    onSelected: (_) => setState(() => year = each),
                  ),
              ],
            ),
          if (y.chapters == 0)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Text(
                'Nothing marked as read in $year yet. Mark a chapter as read '
                'at the end of it and this page fills in.',
                style: theme.textTheme.bodyLarge,
              ),
            )
          else ...[
            const SizedBox(height: 16),
            Text(
              '${y.chapters}',
              style: theme.textTheme.displayLarge?.copyWith(
                fontFamily: 'Spectral',
                color: scheme.primary,
                height: 1,
              ),
            ),
            Text(
              'chapters read, on ${y.days.length} '
              '${y.days.length == 1 ? 'day' : 'days'}',
              style: theme.textTheme.bodyLarge?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            Semantics(
              label:
                  'Chapters read each month: '
                  '${[for (var m = 0; m < 12; m++) '${_months[m]} ${y.perMonth[m]}'].join(', ')}',
              child: ExcludeSemantics(
                child: SizedBox(
                  height: 140,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (var m = 0; m < 12; m++)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 3),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Container(
                                  height: 2 + 112 * y.perMonth[m] / top,
                                  decoration: BoxDecoration(
                                    color: scheme.primary,
                                    borderRadius: const BorderRadius.vertical(
                                      top: Radius.circular(4),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  _months[m][0],
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Your busiest month was ${_months[y.busiest]}, with '
              '${y.perMonth[y.busiest]} chapters.',
              style: theme.textTheme.bodyMedium,
            ),
            if (books.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'You spent the most time in ${books.join(', ')}.',
                  style: theme.textTheme.bodyMedium,
                ),
              ),
            if (y.finished.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Books finished this year: ${y.finished.join(', ')}.',
                  style: theme.textTheme.bodyMedium,
                ),
              ),
          ],
          if (facts.isNotEmpty) ...[
            const SizedBox(height: 12),
            for (final fact in facts)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  '•  $fact',
                  style: const TextStyle(fontFamily: 'Spectral', fontSize: 17),
                ),
              ),
          ],
          if (y.answeredPrayers.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.only(top: 24, bottom: 4),
              child: Text(
                t('Answered prayers').toUpperCase(),
                style: theme.textTheme.labelMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                  letterSpacing: 1.2,
                ),
              ),
            ),
            for (final p in y.answeredPrayers)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.text,
                      style: const TextStyle(
                        fontFamily: 'Spectral',
                        fontSize: 17,
                      ),
                    ),
                    Text(
                      p.date.isNotEmpty && p.date != p.answered
                          ? fill(t('Asked {asked}, answered {answered}'), {
                              'asked': p.date,
                              'answered': p.answered,
                            })
                          : fill(t('Answered {answered}'), {
                              'answered': p.answered,
                            }),
                      style: TextStyle(color: scheme.primary),
                    ),
                    if (p.note.isNotEmpty)
                      Text(
                        p.note,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
          ],
          if (y.chapters > 0 && device != null) ...[
            const SizedBox(height: 20),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                icon: const Icon(Icons.share),
                label: const Text('Share my year'),
                onPressed: () => device.share(y.summary()),
              ),
            ),
          ],
          const SizedBox(height: 20),
          Text(
            'Counted from the chapters you marked as read on this phone. A '
            'chapter read twice counts once, on the day it was last marked.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
