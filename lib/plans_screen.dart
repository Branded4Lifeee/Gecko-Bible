import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'data/bible_repository.dart';
import 'data/reading_plan.dart';
import 'data/study_share.dart';
import 'data/user_data.dart';
import 'device/device.dart';
import 'library/bookshelf_screen.dart';
import 'plans/group_plans.dart';
import 'plans/plan_builder.dart';
import 'settings.dart';
import 'study/book_guide_screen.dart';
import 'study/share_study.dart';
import 'ui/panels.dart';
import 'ui/gallery.dart';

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
    required this.userData,
  });

  final BibleRepository repository;
  final Settings settings;
  final UserData userData;

  /// The usual length of a day's reading.
  int _usual(ReadingPlan plan) {
    final chapters = plan
        .schedule(repository.books, repository.chapterLengths)
        .expand((day) => day)
        .toList();
    return (planMinutes(repository, chapters) / plan.days).ceil();
  }

  /// Asks for the link of a plan a group shares, and follows it.
  Future<void> _joinGroup(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final field = TextEditingController();
    final text = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Join a group plan'),
        content: TextField(
          controller: field,
          decoration: const InputDecoration(
            labelText: 'Paste the link',
            hintText: 'https://branded4life.net/StudyBible/group/…',
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(field.text),
            child: const Text('Find it'),
          ),
        ],
      ),
    );
    field.dispose();
    if (text == null) return;
    final id = groupIdFrom(text);
    if (id == null) {
      messenger.showSnackBar(
        const SnackBar(content: Text('That is not a group plan link.')),
      );
      return;
    }
    try {
      final plan = await fetchGroup(id);
      if (!context.mounted) return;
      final join = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(plan.title),
          content: Text(
            '${plan.days} days, ${plan.chapters.length} chapters. Plans have '
            'no dates, so there is nothing to fall behind.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Not now'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Follow this plan'),
            ),
          ],
        ),
      );
      if (join == true) {
        joinGroup(settings, id, plan);
        messenger.showSnackBar(
          SnackBar(content: Text('Following ${plan.title}.')),
        );
      }
    } on Object catch (error) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            error is HttpException
                ? error.message
                : 'The group could not be reached. Try again with a connection.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return GalleryScaffold(
      title: 'Reading plans',
      art: heroArt(15),
      body: ListenableBuilder(
        listenable: settings,
        builder: (context, _) {
          final followed = settings.followed;
          final others = [
            for (final plan in settings.plans)
              if (!settings.follows(plan.key)) plan,
          ];
          Widget card(ReadingPlan plan) => _card(context, plan, _usual(plan));
          return ListView(
            padding: EdgeInsets.fromLTRB(
              16,
              0,
              16,
              MediaQuery.paddingOf(context).bottom + 24,
            ),
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Text(
                  'Plans have no dates, so there is nothing to fall behind. '
                  'Follow as many as you like. Reading a chapter ticks it '
                  'off.',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              FilledButton.icon(
                icon: const Icon(Icons.add),
                label: const Text('Make your own plan'),
                onPressed: () => Navigator.of(context).push<void>(
                  MaterialPageRoute(
                    builder: (_) => PlanBuilderScreen(
                      repository: repository,
                      settings: settings,
                      userData: userData,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                icon: const Icon(Icons.download),
                label: const Text('Open a plan someone sent'),
                onPressed: () => showOpenStudy(
                  context,
                  repository: repository,
                  userData: userData,
                  settings: settings,
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                icon: const Icon(Icons.shelves),
                label: const Text('Your bookshelf'),
                onPressed: () => _go(
                  context,
                  BookshelfScreen(
                    repository: repository,
                    settings: settings,
                    userData: userData,
                  ),
                ),
              ),
              if (DeviceScope.of(context) case final device?) ...[
                const SizedBox(height: 14),
                _Reminder(device: device, settings: settings),
              ],
              const SizedBox(height: 8),
              OutlinedButton.icon(
                icon: const Icon(Icons.groups),
                label: const Text('Join a group plan'),
                onPressed: () => _joinGroup(context),
              ),
              if (followed.isNotEmpty) ...[
                const SectionLabel('On Today'),
                for (final plan in followed) card(plan),
              ],
              for (final group in {for (final plan in others) plan.group}) ...[
                SectionLabel(group.isEmpty ? 'Your plans' : group),
                for (final plan in others)
                  if (plan.group == group) card(plan),
              ],
            ],
          );
        },
      ),
    );
  }

  /// Opens a page that may return a passage, and passes it on.
  Future<void> _go(BuildContext context, Widget screen) async {
    final picked = await Navigator.of(
      context,
    ).push<Passage>(MaterialPageRoute(builder: (_) => screen));
    if (picked != null && context.mounted) Navigator.of(context).pop(picked);
  }

  Widget _card(BuildContext context, ReadingPlan plan, int minutes) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final read = settings.daysRead(plan.key).length;
    final active = settings.follows(plan.key);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: scheme.outlineVariant, width: 0.8),
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: () => _go(
            context,
            _PlanScreen(repository: repository, settings: settings, plan: plan),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
            child: Row(
              children: [
                _Ring(
                  value: read / plan.days,
                  size: 52,
                  child: Text(
                    '${(100 * read / plan.days).floor()}%',
                    textScaler: TextScaler.noScaling,
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        plan.title,
                        style: TextStyle(
                          fontFamily: 'Spectral',
                          fontSize: 19,
                          // Those being followed are picked out.
                          color: active ? scheme.primary : null,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '$read of ${plan.days} days  ·  about $minutes min a day',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The optional daily reminder, off until the reader turns it on.
class _Reminder extends StatelessWidget {
  const _Reminder({required this.device, required this.settings});

  /// Offered when first turned on.
  static const _morning = 8 * 60;

  final Device device;
  final Settings settings;

  Future<void> _set(ScaffoldMessengerState messenger, int? minutes) async {
    try {
      if (minutes != null && !await device.allowNotifications()) {
        messenger.showSnackBar(
          SnackBar(
            content: const Text('Notifications are off for Branded 4 Life.'),
            action: SnackBarAction(
              label: 'Settings',
              onPressed: device.openNotificationSettings,
            ),
          ),
        );
        return;
      }
      await device.setReminder(minutes);
      settings.reminderMinutes = minutes;
    } on PlatformException {
      messenger.showSnackBar(
        const SnackBar(content: Text('The phone could not set the reminder.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final minutes = settings.reminderMinutes;
    final time = minutes == null
        ? null
        : TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Panel(
        children: [
          SwitchListTile(
            title: const Text('Daily reminder'),
            subtitle: Text(
              time == null
                  ? 'A notification with the day\'s reading'
                  : 'Every day around ${time.format(context)}',
            ),
            value: time != null,
            onChanged: (on) =>
                _set(ScaffoldMessenger.of(context), on ? _morning : null),
          ),
          if (time != null)
            ListTile(
              leading: const Icon(Icons.schedule),
              title: const Text('Change the time'),
              onTap: () async {
                final messenger = ScaffoldMessenger.of(context);
                final picked = await showTimePicker(
                  context: context,
                  initialTime: time,
                );
                if (picked == null) return;
                await _set(messenger, picked.hour * 60 + picked.minute);
              },
            ),
        ],
      ),
    );
  }
}

/// A circle of progress with something in the middle.
class _Ring extends StatelessWidget {
  const _Ring({required this.value, required this.size, required this.child});

  final double value;
  final double size;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: CircularProgressIndicator(
              value: value,
              strokeWidth: size / 12,
              strokeCap: StrokeCap.round,
              backgroundColor: Theme.of(
                context,
              ).colorScheme.outlineVariant.withValues(alpha: 0.5),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

/// One plan: every day as a square, with the chosen day docked below.
class _PlanScreen extends StatefulWidget {
  const _PlanScreen({
    required this.repository,
    required this.settings,
    required this.plan,
  });

  final BibleRepository repository;
  final Settings settings;
  final ReadingPlan plan;

  @override
  State<_PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends State<_PlanScreen> {
  static const _cell = 44.0, _gap = 8.0;

  late final schedule = widget.plan.schedule(
    widget.repository.books,
    widget.repository.chapterLengths,
  );

  /// The day the reader touched; otherwise the next one is shown.
  int? picked;
  ScrollController? scroll;

  ReadingPlan get plan => widget.plan;
  Settings get settings => widget.settings;

  /// The group this plan is shared with, and who finished the group's day.
  GroupPlan? group;
  Finished? finished;
  int? finishedDay;

  @override
  void initState() {
    super.initState();
    _loadGroup();
  }

  Future<void> _loadGroup() async {
    final id = settings.groupOf(plan.key);
    if (id == null) return;
    try {
      final got = await fetchGroup(id);
      if (!mounted) return;
      setState(() => group = got);
    } on Object {
      // Offline: the plan works without it.
    }
    await _loadFinished();
  }

  /// The day whose finishers are shown: the group's day, while it lasts.
  int _askedDay(int shown) {
    final today = group?.dayOn(DateTime.now());
    return today != null && today >= 0 && today < plan.days ? today : shown;
  }

  Future<void> _loadFinished([int? day]) async {
    final id = settings.groupOf(plan.key);
    if (id == null) return;
    final asked = day ?? _askedDay(picked ?? 0);
    final got = await groupFinished(id, asked);
    if (!mounted) return;
    setState(() {
      finished = got;
      finishedDay = asked;
    });
  }

  @override
  void dispose() {
    scroll?.dispose();
    super.dispose();
  }

  /// Puts the plan up for a group and offers its link to send.
  Future<void> _shareGroup(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    DateTime? start;
    if (settings.groupOf(plan.key) == null) {
      final now = DateTime.now();
      start = await showDatePicker(
        context: context,
        helpText: 'Start together on',
        initialDate: now,
        firstDate: now.subtract(const Duration(days: 365)),
        lastDate: now.add(const Duration(days: 365)),
      );
      if (start == null || !context.mounted) return;
    }
    try {
      final id = await shareGroup(settings, plan, start: start);
      unawaited(_loadGroup());
      final counts = await groupCounts(id);
      if (!context.mounted) return;
      final link = groupLink(id);
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Read with a group'),
          content: SelectableText(
            'Anyone with this link can follow the plan. Each person ticks '
            'days on their own phone. The group sees how many have read each '
            'day, and the first names of those who choose to show one.\n\n$link'
            '${counts == null ? '' : '\n\n${counts.readers} so far.'}',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Close'),
            ),
            TextButton(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: link));
                Navigator.of(context).pop();
                messenger.showSnackBar(
                  const SnackBar(content: Text('Link copied.')),
                );
              },
              child: const Text('Copy the link'),
            ),
          ],
        ),
      );
    } on Object catch (error) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            error is HttpException
                ? error.message
                : 'The group could not be reached. Try again with a connection.',
          ),
        ),
      );
    }
  }

  Widget _options() => ListenableBuilder(
    listenable: settings,
    builder: (context, _) {
      final choices = <String, VoidCallback>{
        if (settings.follows(plan.key))
          'Take off Today': () => settings.unfollow(plan.key)
        else
          'Show on Today': () => settings.activePlan = plan.key,
        'Share plan': () => showShareStudy(
          context,
          repository: widget.repository,
          study: Study.fromPlan(
            plan,
            plan.chapters ?? [for (final day in schedule) ...day],
          ),
        ),
        if (plan.isOwn) 'Share with a group': () => _shareGroup(context),
        if (plan.isOwn)
          'Delete plan': () async {
            final sure = await showDialog<bool>(
              context: context,
              builder: (context) => AlertDialog(
                title: Text('Delete "${plan.title}"?'),
                content: const Text('Its ticks are deleted with it.'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    child: const Text('Keep it'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(true),
                    child: const Text('Delete'),
                  ),
                ],
              ),
            );
            if (sure != true || !mounted) return;
            Navigator.of(this.context).pop();
            settings.deleteOwnPlan(plan.key);
          },
      };
      return PopupMenuButton<String>(
        tooltip: 'Plan options',
        onSelected: (choice) => choices[choice]!(),
        itemBuilder: (_) => [
          for (final choice in choices.keys)
            PopupMenuItem(value: choice, child: Text(choice)),
        ],
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    return GalleryScaffold(
      plain: true,
      title: plan.title,
      actions: [_options()],
      body: ListenableBuilder(
        listenable: settings,
        builder: (context, _) {
          final read = settings.daysRead(plan.key);
          // The first day not yet ticked.
          var next = 0;
          while (next < plan.days && read.contains(next)) {
            next++;
          }
          final shown = picked ?? min(next, plan.days - 1);
          return Column(
            children: [
              Expanded(child: _days(read, next, shown)),
              _dock(read, shown),
            ],
          );
        },
      ),
    );
  }

  Widget _days(Set<int> read, int next, int shown) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, box) {
        final columns = max(4, (box.maxWidth - 32 + _gap) ~/ (_cell + _gap));
        // Long plans open near where the reader has got to.
        final row = min(next, plan.days - 1) ~/ columns;
        scroll ??= ScrollController(
          initialScrollOffset: row > 6 ? (row - 3) * (_cell + _gap) : 0,
        );
        return CustomScrollView(
          controller: scroll,
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                child: Row(
                  children: [
                    _Ring(
                      value: read.length / plan.days,
                      size: 96,
                      child: Text(
                        '${read.length}',
                        textScaler: TextScaler.noScaling,
                        style: TextStyle(
                          fontFamily: 'Spectral',
                          fontSize: 30,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 18),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${read.length} of ${plan.days} days read',
                            style: theme.textTheme.titleMedium,
                          ),
                          Text(
                            next == plan.days
                                ? 'Finished. Every day is ticked.'
                                : 'Next is day ${next + 1}.',
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SliverPadding(
              padding: EdgeInsets.symmetric(horizontal: 12),
              sliver: SliverToBoxAdapter(child: SectionLabel('Days')),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              sliver: SliverGrid.builder(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  mainAxisSpacing: _gap,
                  crossAxisSpacing: _gap,
                  mainAxisExtent: _cell,
                ),
                itemCount: plan.days,
                itemBuilder: (context, day) => _square(
                  day,
                  read: read.contains(day),
                  next: day == next,
                  shown: day == shown,
                ),
              ),
            ),
            if (settings.groupOf(plan.key) case final id?)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                sliver: SliverToBoxAdapter(child: _groupBox(id, read, shown)),
              ),
          ],
        );
      },
    );
  }

  /// The group's day, who finished it, days missed, and the name shown.
  Widget _groupBox(String id, Set<int> read, int shown) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final today = group?.dayOn(DateTime.now());
    final behind = today != null && today > 0
        ? missedDays(read, min(today, plan.days))
        : const <int>[];
    final asked = finishedDay ?? _askedDay(shown);
    final f = finished;
    String when(DateTime d) =>
        MaterialLocalizations.of(context).formatMediumDate(d);
    final name = settings.groupName(id);
    return Panel(
      children: [
        ListTile(
          leading: const Icon(Icons.groups),
          title: const Text('Read with a group'),
          subtitle: Text(switch (today) {
            null => 'Shared with a group by link.',
            < 0 => 'The group starts on ${when(group!.startDay!)}.',
            final d when d >= plan.days =>
              'The group has reached the end of the plan.',
            final d =>
              'Started ${when(group!.startDay!)}. The group is on day ${d + 1} today.',
          }),
        ),
        if (f != null)
          ListTile(
            leading: const Icon(Icons.check_circle_outline),
            title: Text(
              f.names.isEmpty && f.others == 0
                  ? 'No one has finished day ${asked + 1} yet.'
                  : 'Finished day ${asked + 1}: ${[...f.names, if (f.others > 0) f.names.isEmpty ? '${f.others} ${f.others == 1 ? 'person' : 'people'}' : '${f.others} more'].join(', ')}',
            ),
          ),
        if (behind.isNotEmpty) ...[
          ListTile(
            leading: Icon(Icons.history, color: scheme.primary),
            title: Text(
              behind.length == 1
                  ? 'You missed 1 day.'
                  : 'You missed ${behind.length} days.',
            ),
            subtitle: const Text(
              'Read the missed days in any order; each one ticks off as you finish it.',
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton(
                  onPressed: () => setState(() => picked = behind.first),
                  child: Text('Catch up: day ${behind.first + 1}'),
                ),
                for (final d in behind.skip(1).take(13))
                  OutlinedButton(
                    onPressed: () => setState(() => picked = d),
                    child: Text('${d + 1}'),
                  ),
              ],
            ),
          ),
        ],
        ListTile(
          leading: const Icon(Icons.badge_outlined),
          title: Text(
            name.isEmpty
                ? 'Show my first name to the group'
                : 'Shown to the group as $name',
          ),
          subtitle: const Text(
            'Without a name, the group sees only how many have read each day, never who.',
          ),
          onTap: () => _askName(id, name),
        ),
      ],
    );
  }

  Future<void> _askName(String id, String now) async {
    final field = TextEditingController(text: now);
    final messenger = ScaffoldMessenger.of(context);
    final chosen = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Your first name for the group'),
        content: TextField(
          controller: field,
          autofocus: true,
          maxLength: 30,
          decoration: const InputDecoration(hintText: 'Optional'),
        ),
        actions: [
          if (now.isNotEmpty)
            TextButton(
              onPressed: () => Navigator.of(context).pop(''),
              child: const Text('Hide my name'),
            ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(field.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    field.dispose();
    if (chosen == null) return;
    try {
      await setGroupName(settings, id, chosen);
      await _loadFinished();
    } on Object {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'The name could not be saved. Try again with a connection.',
          ),
        ),
      );
    }
  }

  Widget _square(
    int day, {
    required bool read,
    required bool next,
    required bool shown,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(
        width: shown ? 2.5 : 1,
        color: shown
            ? scheme.onSurface
            : next
            ? scheme.primary
            : scheme.outlineVariant.withValues(alpha: 0.5),
      ),
    );
    return Semantics(
      button: true,
      selected: shown,
      label: 'Day ${day + 1}, ${read ? 'read' : 'not read'}',
      excludeSemantics: true,
      child: Material(
        color: read ? scheme.primary : scheme.surfaceContainerLow,
        shape: shape,
        child: InkWell(
          customBorder: shape,
          onTap: () => setState(() => picked = day),
          child: Center(
            child: Text(
              '${day + 1}',
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                fontSize: 13,
                color: read ? scheme.onPrimary : scheme.onSurface,
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// What to read on one day, and a way to tick it off.
  Widget _dock(Set<int> read, int day) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final done = read.contains(day);
    void mark() {
      // Ticking moves on to the next day; unticking stays put.
      setState(() => picked = done ? day : null);
      settings.activePlan = plan.key;
      settings.setDayRead(plan.key, day, !done);
      // The list of who finished catches up once the tick has been sent.
      Future<void>.delayed(const Duration(seconds: 2), () {
        if (mounted) _loadFinished();
      });
    }

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: Material(
          color: scheme.surfaceContainerHigh,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: scheme.primary.withValues(alpha: 0.4)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Day ${day + 1}  ·  '
                  '${planMinutes(widget.repository, schedule[day])} min'
                  '${done ? '  ·  read' : ''}',
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final (label, passage) in planRuns(
                      widget.repository,
                      schedule[day],
                    ))
                      ActionChip(
                        avatar: const Icon(Icons.arrow_forward, size: 16),
                        label: Text(label),
                        onPressed: () {
                          settings.activePlan = plan.key;
                          Navigator.of(context).pop(passage);
                        },
                      ),
                  ],
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    icon: const Icon(Icons.info_outline, size: 18),
                    label: Text(
                      'About ${widget.repository.book(schedule[day].first.book).name}',
                    ),
                    onPressed: () => Navigator.of(context).push<void>(
                      MaterialPageRoute(
                        builder: (_) => BookGuideScreen(
                          repository: widget.repository,
                          book: widget.repository.book(
                            schedule[day].first.book,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                done
                    ? OutlinedButton(
                        onPressed: mark,
                        child: const Text('Mark unread'),
                      )
                    : FilledButton.icon(
                        icon: const Icon(Icons.check),
                        onPressed: mark,
                        label: const Text('Mark read'),
                      ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
