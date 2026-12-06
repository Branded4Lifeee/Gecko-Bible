import 'package:flutter/material.dart';

import '../data/bible_repository.dart';
import '../data/daily_light.dart';
import '../ui/gallery.dart';

const _months = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July', //
  'August', 'September', 'October', 'November', 'December',
];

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
      title: 'Daily Light',
      body: FutureBuilder<DailyLight>(
        future: loading,
        builder: (context, snapshot) {
          final light = snapshot.data;
          if (light == null) {
            return Center(
              child: snapshot.hasError
                  ? const Text('The readings could not be opened.')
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
              tooltip: 'Day before',
              icon: const Icon(Icons.chevron_left),
              onPressed: () => _step(-1),
            ),
            Expanded(
              child: Text(
                '${_months[date.month - 1]} ${date.day}',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            IconButton(
              tooltip: 'Day after',
              icon: const Icon(Icons.chevron_right),
              onPressed: () => _step(1),
            ),
          ],
        ),
        SegmentedButton<bool>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: false, label: Text('Morning')),
            ButtonSegment(value: true, label: Text('Evening')),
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
              child: const Text('Back to today'),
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
              label: 'Read ${place.label}',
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
          Text('Taken from', style: theme.textTheme.titleSmall),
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
          'Daily Light on the Daily Path, by Samuel Bagster, is in the public '
          'domain. Its verses are from the King James Version.',
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }
}
