import 'package:flutter/material.dart';

import '../data/bible_repository.dart';
import '../data/topics.dart';
import '../i18n/i18n.dart';
import '../reading_font.dart';
import '../settings_scope.dart';
import '../ui/gallery.dart';
import 'studies_screen.dart';

/// Opens a topic. Gives back the passage the reader chose, if one was.
Future<Passage?> openTopic(
  BuildContext context,
  BibleRepository repository,
  Topic topic,
) => Navigator.of(context).push<Passage>(
  MaterialPageRoute(
    builder: (_) => TopicScreen(repository: repository, topic: topic),
  ),
);

/// 5322 as "5,322".
String _count(int number) => number.toString().replaceAllMapped(
  RegExp(r'(\d)(?=(\d{3})+$)'),
  (match) => '${match[1]},',
);

/// Every topic of Nave's Topical Bible, to search or scroll. Pops with a
/// [Passage].
class TopicsScreen extends StatefulWidget {
  const TopicsScreen({super.key, required this.repository});

  final BibleRepository repository;

  @override
  State<TopicsScreen> createState() => _TopicsScreenState();
}

class _TopicsScreenState extends State<TopicsScreen> {
  TopicRepository get topics => widget.repository.topics;
  late var shown = topics.all;
  var typed = '';

  Future<void> _open(Topic topic) async {
    final picked = await openTopic(context, widget.repository, topic);
    if (picked != null && mounted) Navigator.of(context).pop(picked);
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom + 24;
    return GalleryScaffold(
      title: 'Topics',
      art: heroArt(36),
      body: ListView.builder(
        padding: EdgeInsets.only(bottom: bottom),
        itemCount: shown.length + 2,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
              child: TextField(
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  labelText: 'Search a subject',
                ),
                onChanged: (text) => setState(() {
                  typed = text;
                  shown = topics.search(text);
                }),
              ),
            );
          }
          if (index == 1) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                shown.isEmpty
                    ? 'No subject matches “${typed.trim()}”.'
                    : '${_count(shown.length)} subjects, each with the passages that '
                          'speak of it. From Nave’s Topical Bible.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            );
          }
          final topic = shown[index - 2];
          return ListTile(
            key: ValueKey(topic.id),
            contentPadding: const EdgeInsets.symmetric(horizontal: 20),
            title: Text(topic.term),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _open(topic),
          );
        },
      ),
    );
  }
}

/// One topic: its lines, each with the passages that go with it. Pops with a
/// [Passage] when the reader taps one.
class TopicScreen extends StatelessWidget {
  const TopicScreen({super.key, required this.repository, required this.topic});

  final BibleRepository repository;
  final Topic topic;

  Future<void> _see(BuildContext context, Topic other) async {
    final picked = await openTopic(context, repository, other);
    if (picked != null && context.mounted) Navigator.of(context).pop(picked);
  }

  @override
  Widget build(BuildContext context) {
    final parts = repository.topics.parts(topic);
    final bottom = MediaQuery.paddingOf(context).bottom + 32;
    return Scaffold(
      appBar: AppBar(title: Text(topic.term)),
      body: parts.isEmpty
          ? const Center(child: Text('Nothing is listed under this subject.'))
          : ListView.builder(
              padding: EdgeInsets.fromLTRB(20, 0, 20, bottom),
              itemCount: parts.length + 2,
              itemBuilder: (context, index) {
                if (index == 0) return _follow(context, parts);
                index--;
                if (index == parts.length) {
                  return Padding(
                    padding: const EdgeInsets.only(top: 24),
                    child: Text(
                      'Tap a passage to read it. Nave’s Topical Bible, 1896, '
                      'is in the public domain.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  );
                }
                return _PartView(
                  part: parts[index],
                  repository: repository,
                  onPassage: (passage) =>
                      Navigator.of(context).pop(passage.target),
                  onSee: (name) {
                    final other = repository.topics.named(name);
                    if (other != null) _see(context, other);
                  },
                );
              },
            ),
    );
  }
}

/// A card at the top of a topic: follow it through the Bible, one passage at
/// a time.
extension on TopicScreen {
  Widget _follow(BuildContext context, List<TopicPart> parts) {
    final steps = themeSteps(parts, [for (final b in repository.books) b.id]);
    if (steps.length < 2) return const SizedBox(height: 4);
    final theme = Theme.of(context);
    final follow = Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Card.outlined(
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: theme.colorScheme.primary),
        ),
        child: ListTile(
          leading: Icon(Icons.route_outlined, color: theme.colorScheme.primary),
          title: const Text('Follow this theme through the Bible'),
          subtitle: Text('${steps.length} passages, one at a time'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () async {
            final picked = await Navigator.of(context).push<Passage>(
              MaterialPageRoute(
                builder: (_) => ThemeFollowScreen(
                  repository: repository,
                  topic: topic,
                  steps: steps,
                ),
              ),
            );
            if (picked != null && context.mounted) {
              Navigator.of(context).pop(picked);
            }
          },
        ),
      ),
    );
    final settings = SettingsScope.maybeOf(context);
    if (settings == null) return follow;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        follow,
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            icon: const Icon(Icons.edit_note),
            label: Text(t('Make it a study')),
            onPressed: () => makeThemeStudy(
              context,
              repository: repository,
              settings: settings,
              title: topic.term,
              steps: steps,
            ),
          ),
        ),
      ],
    );
  }
}

/// Steps through a topic's passages in the order of the books. Pops with a
/// [Passage] to read it in place. Where the reader got to is remembered.
class ThemeFollowScreen extends StatefulWidget {
  const ThemeFollowScreen({
    super.key,
    required this.repository,
    required this.topic,
    required this.steps,
  });

  final BibleRepository repository;
  final Topic topic;
  final List<TopicPassage> steps;

  @override
  State<ThemeFollowScreen> createState() => _ThemeFollowScreenState();
}

class _ThemeFollowScreenState extends State<ThemeFollowScreen> {
  late int step = () {
    final saved =
        SettingsScope.maybeOf(context)?.themeStep(widget.topic.id) ?? 0;
    return saved >= 0 && saved < widget.steps.length ? saved : 0;
  }();

  void _move(int by) {
    final next = (step + by).clamp(0, widget.steps.length - 1);
    setState(() => step = next);
    SettingsScope.maybeOf(context)?.setThemeStep(widget.topic.id, next);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = widget.steps[step];
    final repository = widget.repository;
    final verses = repository.chapter(
      Passage(s.book, s.chapter < 1 ? 1 : s.chapter),
    );
    final numbered = [
      for (final v in verses)
        if (v.label != '0') v,
    ];
    final last = numbered.isEmpty ? 1 : numbered.last.number;
    final wanted = stepVerses(s, last).toSet();
    final shown = [
      for (final v in numbered)
        if (wanted.contains(v.number)) v,
    ];
    final more = s.verse == 0 || s.endChapter != s.chapter;
    final size = SettingsScope.maybeOf(context)?.textSize ?? 19;
    return Scaffold(
      appBar: AppBar(title: Text(widget.topic.term)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        children: [
          Text(
            'Passage ${step + 1} of ${widget.steps.length}, in the order of '
            'the books',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: (step + 1) / widget.steps.length,
              minHeight: 3,
            ),
          ),
          const SizedBox(height: 20),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
            child: Column(
              key: ValueKey(step),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.label(repository.book(s.book).name).toUpperCase(),
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: theme.colorScheme.primary,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 8),
                for (final v in shown)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: '${v.label}  ',
                            style: TextStyle(
                              fontSize: size * 0.65,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          TextSpan(text: v.english),
                        ],
                      ),
                      style: TextStyle(
                        fontFamily: readingFamily(context),
                        fontSize: size,
                        height: 1.55,
                      ),
                    ),
                  ),
                if (more) const Text('…'),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: step == 0 ? null : () => _move(-1),
                  child: const Text('‹ Back'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 3,
                child: FilledButton.tonal(
                  onPressed: () => Navigator.of(context).pop(s.target),
                  child: const Text('Read it in place'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  onPressed: step == widget.steps.length - 1
                      ? null
                      : () => _move(1),
                  child: const Text('Next ›'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PartView extends StatelessWidget {
  const _PartView({
    required this.part,
    required this.repository,
    required this.onPassage,
    required this.onSee,
  });

  final TopicPart part;
  final BibleRepository repository;
  final ValueChanged<TopicPassage> onPassage;
  final ValueChanged<String> onSee;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sub = part.depth > 0;
    final seeing = part.see.isNotEmpty;
    final heading = part.text == 'See' && seeing ? 'See' : part.text;
    return Padding(
      padding: EdgeInsets.only(left: sub ? 16 : 0, top: sub ? 8 : 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (heading.isNotEmpty)
            Text(
              heading,
              style: sub
                  ? theme.textTheme.bodyMedium
                  : theme.textTheme.titleSmall,
            ),
          if (seeing)
            Wrap(
              spacing: 6,
              children: [
                for (final name in part.see)
                  repository.topics.named(name) == null
                      ? Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Text(name),
                        )
                      : ActionChip(
                          visualDensity: VisualDensity.compact,
                          avatar: const Icon(Icons.subdirectory_arrow_right),
                          label: Text(name),
                          onPressed: () => onSee(name),
                        ),
              ],
            ),
          if (part.passages.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Wrap(
                spacing: 4,
                runSpacing: 0,
                children: [
                  for (final passage in part.passages)
                    ActionChip(
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      padding: EdgeInsets.zero,
                      labelStyle: theme.textTheme.labelMedium,
                      label: Text(
                        passage.label(repository.book(passage.book).name),
                      ),
                      onPressed: () => onPassage(passage),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
