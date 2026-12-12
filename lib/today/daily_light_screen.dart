import 'package:flutter/material.dart';

import '../data/bible_repository.dart';
import '../data/daily_light.dart';
import '../ui/gallery.dart';
import '../i18n/i18n.dart';

String _month(int month) => switch (month) {
  1 => t('January'),
  2 => t('February'),
  3 => t('March'),
  4 => t('April'),
  5 => t('May'),
  6 => t('June'),
  7 => t('July'),
  8 => t('August'),
  9 => t('September'),
  10 => t('October'),
  11 => t('November'),
  _ => t('December'),
};

/// Whether the evening reading is the one to offer at this hour.
bool eveningAt(DateTime time) => time.hour >= 16;

/// A morning and an evening reading for each day. Pops with a [Passage] to
/// read.
class DailyLightScreen extends StatefulWidget {
  const DailyLightScreen({super.key, this.now, this.light});

  /// Tests fix the time of day.
  final DateTime? now;

  /// Tests give the readings; otherwise they come from the bundle.
  final Future<DailyLight>? light;

  @override
  State<DailyLightScreen> createState() => _DailyLightScreenState();
}

class _DailyLightScreenState extends State<DailyLightScreen> {
  late final today = widget.now ?? DateTime.now();
  late var date = DateTime(today.year, today.month, today.day);
  late var evening = eveningAt(today);
  late final loading = widget.light ?? DailyLight.load();

  bool get isToday => date.month == today.month && date.day == today.day;

  void _step(int days) =>
      setState(() => date = DateTime(date.year, date.month, date.day + days));

  @override
  Widget build(BuildContext context) {
    return GalleryScaffold(
      plain: true,
      title: t('Daily Light'),
      body: FutureBuilder<DailyLight>(
        future: loading,
        builder: (context, snapshot) {
          final light = snapshot.data;
          if (light == null) {
            return Center(
              child: snapshot.hasError
                  ? Text(t('The readings could not be opened.'))
                  : const CircularProgressIndicator(),
            );
          }
          final reading = light.of(date, evening: evening);
          return ListView(
            padding: EdgeInsets.fromLTRB(
              20,
              0,
              20,
              MediaQuery.paddingOf(context).bottom + 32,
            ),
            children: [
              _picker(context),
              const SizedBox(height: 20),
              _ReadingView(
                reading: reading,
                onPassage: (passage) => Navigator.of(context).pop(passage),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _picker(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              tooltip: t('Day before'),
              icon: const Icon(Icons.chevron_left),
              onPressed: () => _step(-1),
            ),
            Expanded(
              child: Text(
                fill(t('{month} {day}'), {
                  'month': _month(date.month),
                  'day': date.day,
                }),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            IconButton(
              tooltip: t('Day after'),
              icon: const Icon(Icons.chevron_right),
              onPressed: () => _step(1),
            ),
          ],
        ),
        SegmentedButton<bool>(
          showSelectedIcon: false,
          segments: [
            ButtonSegment(value: false, label: Text(t('Morning'))),
            ButtonSegment(value: true, label: Text(t('Evening'))),
          ],
          selected: {evening},
          onSelectionChanged: (chosen) =>
              setState(() => evening = chosen.single),
        ),
        if (!isToday)
          Align(
            alignment: Alignment.center,
            child: TextButton(
              onPressed: () => setState(
                () => date = DateTime(today.year, today.month, today.day),
              ),
              child: Text(t('Back to today')),
            ),
          ),
      ],
    );
  }
}

class _ReadingView extends StatelessWidget {
  const _ReadingView({required this.reading, required this.onPassage});

  final DailyReading reading;
  final ValueChanged<Passage> onPassage;

  static const _body = TextStyle(
    fontFamily: 'Spectral',
    fontSize: 17,
    height: 1.6,
  );

  InlineSpan _quote(BuildContext context, DailyQuote quote) {
    final place = quote.place;
    final scheme = Theme.of(context).colorScheme;
    return TextSpan(
      children: [
        TextSpan(text: quote.text),
        if (place != null)
          WidgetSpan(
            alignment: PlaceholderAlignment.baseline,
            baseline: TextBaseline.alphabetic,
            child: Semantics(
              button: true,
              label: fill(t('Read {place}'), {'place': place.label}),
              child: InkWell(
                onTap: () => onPassage(place.target),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text(
                    place.label,
                    style: Theme.of(
                      context,
                    ).textTheme.labelMedium?.copyWith(color: scheme.primary),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          _quote(context, reading.key),
          style: _body.copyWith(
            fontSize: 22,
            fontStyle: FontStyle.italic,
            height: 1.45,
          ),
        ),
        for (final paragraph in reading.paragraphs)
          Padding(
            padding: const EdgeInsets.only(top: 18),
            child: Text.rich(
              TextSpan(
                children: [
                  for (var i = 0; i < paragraph.length; i++) ...[
                    if (i > 0) const TextSpan(text: ' — '),
                    _quote(context, paragraph[i]),
                  ],
                ],
              ),
              style: _body,
            ),
          ),
        if (!reading.matched && reading.places.isNotEmpty) ...[
          const SizedBox(height: 24),
          Text(t('Taken from'), style: theme.textTheme.titleSmall),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            children: [
              for (final place in reading.places)
                ActionChip(
                  visualDensity: VisualDensity.compact,
                  label: Text(place.label),
                  onPressed: () => onPassage(place.target),
                ),
            ],
          ),
        ],
        const SizedBox(height: 28),
        Text(
          t(
            'Daily Light on the Daily Path, by Samuel Bagster, is in the public domain. Its verses are from the King James Version.',
          ),
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }
}
