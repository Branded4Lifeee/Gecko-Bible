import 'package:flutter/material.dart';

import 'data/bible_repository.dart';
import 'data/reading_plan.dart';
import 'settings.dart';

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

  String _describe(List<Passage> chapters) {
    String name(Passage passage) =>
        '${repository.book(passage.book).name} ${passage.chapter}';
    final first = chapters.first;
    final last = chapters.last;
    if (chapters.length == 1) return name(first);
    return first.book == last.book
        ? '${name(first)}–${last.chapter}'
        : '${name(first)} – ${name(last)}';
  }

  @override
  Widget build(BuildContext context) {
    final schedule = plan.schedule(repository.books);
    return Scaffold(
      appBar: AppBar(title: Text(plan.title)),
      body: ListenableBuilder(
        listenable: settings,
        builder: (context, _) {
          final read = settings.daysRead(plan.key);
          return ListView.builder(
            itemCount: schedule.length,
            itemBuilder: (context, day) => ListTile(
              leading: Checkbox(
                value: read.contains(day),
                onChanged: (value) =>
                    settings.setDayRead(plan.key, day, value ?? false),
              ),
              title: Text('Day ${day + 1}'),
              subtitle: Text(_describe(schedule[day])),
              onTap: () => Navigator.of(context).pop(schedule[day].first),
            ),
          );
        },
      ),
    );
  }
}
