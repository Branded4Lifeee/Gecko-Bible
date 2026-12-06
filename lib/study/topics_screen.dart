import 'package:flutter/material.dart';

import '../data/bible_repository.dart';
import '../data/topics.dart';
import '../ui/gallery.dart';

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
              itemCount: parts.length + 1,
              itemBuilder: (context, index) {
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
