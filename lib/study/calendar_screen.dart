import 'package:flutter/material.dart';

import '../data/bible_repository.dart';
import '../data/calendar.dart';
import '../data/refs.dart';
import '../ui/gallery.dart';

/// The coming feasts of the church year and the Jewish year, each with a few
/// readings. Pops with a [Passage] to read.
class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key, required this.repository, this.now});

  final BibleRepository repository;

  /// The date to count from; the clock's, unless a test says otherwise.
  final DateTime? now;

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  FeastKind? only;

  DateTime get now => widget.now ?? DateTime.now();

  void _show(FeastDay day) {
    final repository = widget.repository;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                day.feast.name,
                style: Theme.of(sheet).textTheme.headlineSmall,
              ),
              const SizedBox(height: 4),
              Text(
                feastDate(day.date),
                style: TextStyle(color: Theme.of(sheet).colorScheme.primary),
              ),
              if (day.feast.kind == FeastKind.jewish)
                const Text('Begins at sundown the evening before.'),
              const SizedBox(height: 12),
              Text(day.feast.about, style: const TextStyle(height: 1.5)),
              const SizedBox(height: 16),
              Text('Read', style: Theme.of(sheet).textTheme.titleMedium),
              for (final reading in day.feast.readings)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(reading.label),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    final passage = resolveRef(repository, reading.ref);
                    if (passage == null) return;
                    Navigator.of(sheet).pop();
                    Navigator.of(context).pop(passage);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final coming = upcomingFeasts(
      now,
      count: 16,
      kinds: only == null ? {FeastKind.church, FeastKind.jewish} : {only!},
    );
    return GalleryScaffold(
      title: 'Feasts and seasons',
      art: heroArt(69),
      body: ListView(
        padding: EdgeInsets.only(
          bottom: MediaQuery.paddingOf(context).bottom + 24,
        ),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('All'),
                  selected: only == null,
                  showCheckmark: false,
                  onSelected: (_) => setState(() => only = null),
                ),
                for (final kind in FeastKind.values)
                  ChoiceChip(
                    label: Text(kind.title),
                    selected: only == kind,
                    showCheckmark: false,
                    onSelected: (_) => setState(() => only = kind),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          for (final day in coming)
            GalleryRow(
              title: day.feast.name,
              under:
                  '${feastShort(day.date)}, ${daysUntil(day.date, now)}'
                  '${day.feast.kind == FeastKind.jewish ? '. Begins at sundown the evening before' : ''}',
              onTap: () => _show(day),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: Text(
              'Church dates follow the Western churches. Jewish dates follow '
              'the fixed Hebrew calendar.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}
