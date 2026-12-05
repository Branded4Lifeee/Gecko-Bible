import 'package:flutter/material.dart';

import 'data/bible_repository.dart';
import 'data/reading_plan.dart';
import 'settings.dart';

/// One label and starting chapter for each unbroken run within a book.
List<(String, Passage)> planRuns(
  BibleRepository repository,
  List<Passage> chapters,
) {
  final runs = <(Passage, Passage)>[];
  for (final passage in chapters) {
    if (runs.isNotEmpty && runs.last.$2.book == passage.book) {
      runs.last = (runs.last.$1, passage);
    } else {
      runs.add((passage, passage));
    }
  }
  return [
    for (final (first, last) in runs)
      (
        '${repository.book(first.book).name} ${first.chapter}'
            '${last.chapter == first.chapter ? '' : '–${last.chapter}'}',
        first,
      ),
  ];
}

/// About 1,000 characters a minute is an unhurried reading pace.
int planMinutes(BibleRepository repository, List<Passage> chapters) {
  final size = chapters.fold(
    0,
    (sum, p) => sum + (repository.chapterLengths[(p.book, p.chapter)] ?? 0),
  );
  return (size / 1000).ceil();
}

/// The list of reading plans. Pops with a [Passage] to read.
class PlansScreen extends StatelessWidget {
  const PlansScreen({
    super.key,
    required this.repository,
    required this.settings,
  });

  final BibleRepository repository;
  final Settings settings;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Reading plans')),
      body: ListenableBuilder(
        listenable: settings,
        builder: (context, _) => ListView(
          children: [
            for (final plan in ReadingPlan.all)
              ListTile(
                title: Text(plan.title),
                subtitle: Text(
                  '${settings.daysRead(plan.key).length} of ${plan.days} days',
                ),
                onTap: () async {
                  final picked = await Navigator.of(context).push<Passage>(
                    MaterialPageRoute(
                      builder: (_) => _PlanScreen(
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
          ],
        ),
      ),
    );
  }
}

class _PlanScreen extends StatelessWidget {
  const _PlanScreen({
    required this.repository,
    required this.settings,
    required this.plan,
  });

  final BibleRepository repository;
  final Settings settings;
  final ReadingPlan plan;

  @override
  Widget build(BuildContext context) {
    final schedule = plan.schedule(repository.books, repository.chapterLengths);
    final theme = Theme.of(context);

    Widget day(BuildContext context, int day, Set<int> read) => ListTile(
      leading: Checkbox(
        value: read.contains(day),
        onChanged: (value) {
          settings.activePlan = plan.key;
          settings.setDayRead(plan.key, day, value ?? false);
        },
      ),
      title: Text(
        'Day ${day + 1}  ·  ${planMinutes(repository, schedule[day])} min',
      ),
      subtitle: Wrap(
        spacing: 8,
        children: [
          for (final (label, passage) in planRuns(repository, schedule[day]))
            ActionChip(
              label: Text(label),
              onPressed: () {
                settings.activePlan = plan.key;
                Navigator.of(context).pop(passage);
              },
            ),
        ],
      ),
    );

    return Scaffold(
      appBar: AppBar(title: Text(plan.title)),
      body: ListenableBuilder(
        listenable: settings,
        builder: (context, _) {
          final read = settings.daysRead(plan.key);
          // The first day not yet ticked. There are no dates to fall behind.
          var next = 0;
          while (next < plan.days && read.contains(next)) {
            next++;
          }
          return ListView.builder(
            itemCount: schedule.length + 1,
            itemBuilder: (context, index) {
              if (index > 0) return day(context, index - 1, read);
              return Card(
                margin: const EdgeInsets.all(12),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              next == plan.days ? 'Finished' : 'Up next',
                              style: theme.textTheme.titleMedium,
                            ),
                            const SizedBox(height: 8),
                            LinearProgressIndicator(
                              value: read.length / plan.days,
                            ),
                            const SizedBox(height: 4),
                            Text('${read.length} of ${plan.days} days read'),
                          ],
                        ),
                      ),
                      if (next < plan.days) day(context, next, read),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
