import 'package:flutter/material.dart';

import '../data/bible_repository.dart';
import '../data/reading_plan.dart';
import '../data/user_data.dart';
import '../lists/lists_screen.dart';
import '../plans_screen.dart';
import '../settings.dart';
import '../ui/panels.dart';
import '../ui/gallery.dart';

/// How the length of a new plan is decided.
enum _Pace {
  minutes('Minutes a day'),
  date('Finish by'),
  days('Days');

  const _Pace(this.title);

  final String title;
}

/// Makes a reading plan: what to read, then how fast.
class PlanBuilderScreen extends StatefulWidget {
  const PlanBuilderScreen({
    super.key,
    required this.repository,
    required this.settings,
    required this.userData,
    this.list,
    this.now,
  });

  final BibleRepository repository;
  final Settings settings;
  final UserData userData;

  /// A reading list to start from; null to choose books.
  final int? list;

  /// Tests fix the date.
  final DateTime? now;

  @override
  State<PlanBuilderScreen> createState() => _PlanBuilderScreenState();
}

class _PlanBuilderScreenState extends State<PlanBuilderScreen> {
  late int? list = widget.list;
  final books = <int>{};
  final name = TextEditingController();

  var pace = _Pace.minutes;
  var minutes = 10;
  var days = 30;
  late DateTime finish = DateTime(today.year, today.month, today.day + 30);

  DateTime get today => widget.now ?? DateTime.now();
  BibleRepository get repository => widget.repository;

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  String get _listName =>
      widget.userData.lists().where((e) => e.id == list).firstOrNull?.name ??
      '';

  List<Passage> get chapters => switch (list) {
    final id? => listChapters(repository, widget.userData.items(id)),
    null => [
      for (final book in repository.books)
        if (books.contains(book.id))
          for (var c = 1; c <= book.chapters; c++) Passage(book.id, c),
    ],
  };

  /// Reading time for all of [chosen], at the pace [planMinutes] assumes.
  int _total(List<Passage> chosen) => planMinutes(repository, chosen);

  /// Never more days than chapters, so that no day is empty.
  int _length(List<Passage> chosen) {
    final wanted = switch (pace) {
      _Pace.minutes => (_total(chosen) / minutes).ceil(),
      _Pace.date => dayNumber(finish) - dayNumber(today) + 1,
      _Pace.days => days,
    };
    return wanted.clamp(1, chosen.isEmpty ? 1 : chosen.length);
  }

  String get _suggested {
    if (list != null) return _listName;
    final chosen = [
      for (final book in repository.books)
        if (books.contains(book.id)) book.name,
    ];
    return switch (chosen.length) {
      0 => 'My plan',
      1 => chosen.first,
      2 => '${chosen.first} and ${chosen.last}',
      final count => '${chosen.first} and ${count - 1} more',
    };
  }

  void _start() {
    final chosen = chapters;
    final key = 'own.${DateTime.now().millisecondsSinceEpoch}';
    final title = name.text.trim().isEmpty ? _suggested : name.text.trim();
    widget.settings.saveOwnPlan(
      ReadingPlan.own(key, title, chosen, _length(chosen)),
    );
    widget.settings.activePlan = key;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final chosen = chapters;
    final length = _length(chosen);
    final lists = [
      for (final each in widget.userData.lists())
        if (each.count > 0) each,
    ];
    return GalleryScaffold(
      plain: true,
      title: 'Make your own plan',
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              children: [
                const SectionLabel('What to read'),
                if (lists.isNotEmpty) ...[
                  Wrap(
                    spacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('Choose books'),
                        selected: list == null,
                        onSelected: (_) => setState(() => list = null),
                      ),
                      for (final each in lists)
                        ChoiceChip(
                          label: Text(each.name),
                          selected: list == each.id,
                          onSelected: (_) => setState(() => list = each.id),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                ],
                if (list == null) _books(context),
                const SectionLabel('How fast'),
                SegmentedButton<_Pace>(
                  showSelectedIcon: false,
                  segments: [
                    for (final each in _Pace.values)
                      ButtonSegment(value: each, label: Text(each.title)),
                  ],
                  selected: {pace},
                  onSelectionChanged: (next) =>
                      setState(() => pace = next.single),
                ),
                const SizedBox(height: 10),
                _paceChoice(context),
                const SectionLabel('Name'),
                TextField(
                  controller: name,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    hintText: _suggested,
                    border: const OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    chosen.isEmpty
                        ? 'Choose something to read.'
                        : '${_count(chosen.length, 'chapter')} over '
                              '${_count(length, 'day')}, about '
                              '${_count((_total(chosen) / length).ceil(), 'minute')} '
                              'a day',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: 8),
                  FilledButton(
                    onPressed: chosen.isEmpty ? null : _start,
                    child: const Text('Start this plan'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  static String _count(int count, String word) =>
      '$count $word${count == 1 ? '' : 's'}';

  Widget _books(BuildContext context) {
    final sections = {for (final book in repository.books) book.section};
    return Panel(
      children: [for (final section in sections) _section(context, section)],
    );
  }

  Widget _section(BuildContext context, String section) {
    final inside = [
      for (final book in repository.books)
        if (book.section == section) book.id,
    ];
    final chosen = inside.where(books.contains).length;
    return ExpansionTile(
      shape: const Border(),
      collapsedShape: const Border(),
      leading: Checkbox(
        tristate: true,
        value: chosen == 0
            ? false
            : chosen == inside.length
            ? true
            : null,
        semanticLabel: 'All of $section',
        onChanged: (_) => setState(
          () => chosen == inside.length
              ? books.removeAll(inside)
              : books.addAll(inside),
        ),
      ),
      title: Text(section),
      subtitle: chosen == 0 ? null : Text('$chosen of ${inside.length} chosen'),
      children: [
        for (final id in inside)
          CheckboxListTile(
            dense: true,
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: const EdgeInsets.only(left: 32, right: 16),
            title: Text(repository.book(id).name),
            value: books.contains(id),
            onChanged: (on) =>
                setState(() => on! ? books.add(id) : books.remove(id)),
          ),
      ],
    );
  }

  Widget _paceChoice(BuildContext context) {
    Widget chips(
      List<int> choices,
      int now,
      String unit,
      ValueChanged<int> set,
    ) => Wrap(
      spacing: 8,
      children: [
        for (final each in choices)
          ChoiceChip(
            label: Text('$each $unit'),
            selected: now == each,
            onSelected: (_) => setState(() => set(each)),
          ),
      ],
    );
    return switch (pace) {
      _Pace.minutes => chips(
        const [5, 10, 15, 20, 30, 45],
        minutes,
        'min',
        (value) => minutes = value,
      ),
      _Pace.days => chips(
        const [7, 14, 30, 60, 90, 180, 365],
        days,
        'days',
        (value) => days = value,
      ),
      _Pace.date => Align(
        alignment: Alignment.centerLeft,
        child: OutlinedButton.icon(
          icon: const Icon(Icons.event),
          label: Text(
            MaterialLocalizations.of(context).formatMediumDate(finish),
          ),
          onPressed: () async {
            final picked = await showDatePicker(
              context: context,
              initialDate: finish,
              firstDate: today,
              lastDate: DateTime(today.year + 5, today.month, today.day),
            );
            if (picked != null) setState(() => finish = picked);
          },
        ),
      ),
    };
  }
}
