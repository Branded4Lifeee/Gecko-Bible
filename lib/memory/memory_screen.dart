import 'dart:math';

import 'package:flutter/material.dart';

import '../data/bible_repository.dart';
import '../data/user_data.dart';
import '../ui/panels.dart';
import '../ui/gallery.dart';

/// Verses offered to someone who hasn't chosen any yet.
const starterVerses = [
  'John 3:16',
  'Psalms 23:1',
  'Proverbs 3:5',
  'Philippians 4:13',
  'Romans 8:28',
];

final _word = RegExp(r"\p{L}+(?:['’]\p{L}+)*", unicode: true);

/// The words of [text] to leave out: about one in four of the longer ones,
/// spread through it, and no more than six.
List<RegExpMatch> gapsIn(String text) {
  final words = [
    for (final match in _word.allMatches(text))
      if (match[0]!.length >= 3) match,
  ];
  if (words.isEmpty) return const [];
  final count = (words.length / 4).round().clamp(1, 6);
  return [
    for (var i = 0; i < count; i++)
      words[((i + 0.5) * words.length / count).floor()],
  ];
}

/// Each word cut down to its first letter, with the punctuation kept.
String initials(String text) =>
    text.replaceAllMapped(_word, (match) => match[0]!.substring(0, 1));

String _reference(BibleRepository repository, Passage passage) =>
    '${repository.book(passage.book).name} '
    '${passage.chapter}:${passage.verse}';

/// The verses being learned. Pops with a [Passage] to open in the reader.
class MemoryScreen extends StatelessWidget {
  const MemoryScreen({
    super.key,
    required this.repository,
    required this.userData,
    this.now,
  });

  final BibleRepository repository;
  final UserData userData;

  /// Tests fix the day.
  final DateTime? now;

  void _practise(BuildContext context, List<Memory> queue) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PracticeScreen(
            repository: repository,
            userData: userData,
            queue: queue,
            now: now,
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => GalleryScaffold(
    title: 'Learn by heart',
    art: heroArt(46),
    body: ListenableBuilder(
      listenable: userData,
      builder: (context, _) {
        final all = userData.memories();
        final today = dayNumber(now ?? DateTime.now());
        final due = [
          for (final each in all)
            if (each.due <= today) each,
        ];
        return ListView(
          padding: EdgeInsets.fromLTRB(
            16,
            0,
            16,
            MediaQuery.paddingOf(context).bottom + 20,
          ),
          children: all.isEmpty
              ? _start(context)
              : [
                  Panel(
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              due.isEmpty
                                  ? 'Nothing is due today'
                                  : due.length == 1
                                  ? '1 verse to practice'
                                  : '${due.length} verses to practice',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'A verse comes round less often the better you '
                              'know it.',
                            ),
                            const SizedBox(height: 12),
                            due.isEmpty
                                ? OutlinedButton(
                                    onPressed: () => _practise(context, all),
                                    child: const Text('Practice anyway'),
                                  )
                                : FilledButton(
                                    onPressed: () => _practise(context, due),
                                    child: const Text('Practice'),
                                  ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SectionLabel('Your verses'),
                  Panel(
                    children: [
                      for (final each in all) _tile(context, each, today),
                    ],
                  ),
                  const Padding(
                    padding: EdgeInsets.fromLTRB(4, 12, 4, 0),
                    child: Text(
                      'To add one, tap a verse while reading and choose Learn '
                      'by heart.',
                    ),
                  ),
                ],
        );
      },
    ),
  );

  List<Widget> _start(BuildContext context) => [
    const Text(
      'Tap a verse while reading and choose Learn by heart, or start with one '
      'of these.',
    ),
    const SizedBox(height: 12),
    Wrap(
      spacing: 8,
      children: [
        for (final reference in starterVerses)
          ActionChip(
            avatar: const Icon(Icons.add, size: 16),
            label: Text(reference),
            onPressed: () =>
                userData.learn(repository.reference(reference)!, now: now),
          ),
      ],
    ),
  ];

  Widget _tile(BuildContext context, Memory memory, int today) {
    final days = memory.due - today;
    return Material(
      type: MaterialType.transparency,
      child: ListTile(
        title: Text(_reference(repository, memory.passage)),
        subtitle: Text(
          '${days <= 0
              ? 'Due now'
              : days == 1
              ? 'Tomorrow'
              : 'In $days days'}  ·  '
          '${repository.verseText(memory.passage)}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: PopupMenuButton<String>(
          tooltip: 'More for ${_reference(repository, memory.passage)}',
          onSelected: (chosen) {
            if (chosen == 'read') {
              Navigator.of(context).pop(memory.passage);
            } else {
              userData.forget(memory.passage);
            }
          },
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'read', child: Text('Open in the reader')),
            PopupMenuItem(value: 'stop', child: Text('Stop learning')),
          ],
        ),
        onTap: () => _practise(context, [memory]),
      ),
    );
  }
}

enum _Stage { read, gaps, recall }

/// Goes through verses one at a time: read it, fill the gaps, then say it from
/// memory. A verse already part known starts further on.
class PracticeScreen extends StatefulWidget {
  const PracticeScreen({
    super.key,
    required this.repository,
    required this.userData,
    required this.queue,
    this.now,
  });

  final BibleRepository repository;
  final UserData userData;
  final List<Memory> queue;
  final DateTime? now;

  @override
  State<PracticeScreen> createState() => _PracticeScreenState();
}

class _PracticeScreenState extends State<PracticeScreen> {
  var index = 0;
  var known = 0;

  late _Stage stage;
  late String text;
  late List<RegExpMatch> gaps;
  late List<int> offered;

  /// How many gaps have been filled, in order.
  var filled = 0;
  var wrong = false;
  var letters = false;
  var checked = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  bool get finished => index >= widget.queue.length;

  void _load() {
    if (finished) return;
    final memory = widget.queue[index];
    text = widget.repository.verseText(memory.passage);
    gaps = gapsIn(text);
    // The same order each time for the same verse.
    final passage = memory.passage;
    offered = [for (var i = 0; i < gaps.length; i++) i]
      ..shuffle(
        Random(
          passage.book * 1000000 + passage.chapter * 1000 + passage.verse!,
        ),
      );
    stage = switch (memory.box) {
      0 => _Stage.read,
      < 3 when gaps.isNotEmpty => _Stage.gaps,
      _ => _Stage.recall,
    };
    filled = 0;
    wrong = false;
    letters = false;
    checked = false;
  }

  void _choose(String word) => setState(() {
    wrong = word.toLowerCase() != gaps[filled][0]!.toLowerCase();
    if (!wrong) filled++;
  });

  void _grade(bool knew) {
    widget.userData.practised(widget.queue[index], knew: knew, now: widget.now);
    setState(() {
      if (knew) known++;
      index++;
      _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GalleryScaffold(
      title: finished
          ? 'Practice'
          : widget.queue.length == 1
          ? 'Practice'
          : 'Practice  ${index + 1} of ${widget.queue.length}',
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: finished
                ? _end(context)
                : [
                    Text(
                      _reference(
                        widget.repository,
                        widget.queue[index].passage,
                      ),
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontFamily: 'Spectral',
                        color: theme.colorScheme.primary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    ...switch (stage) {
                      _Stage.read => _read(),
                      _Stage.gaps => _gaps(context),
                      _Stage.recall => _recall(),
                    },
                  ],
          ),
        ),
      ),
    );
  }

  static const _verse = TextStyle(
    fontFamily: 'Spectral',
    fontSize: 22,
    height: 1.6,
  );

  List<Widget> _read() => [
    Text(text, style: _verse),
    const SizedBox(height: 20),
    const Text('Read it aloud a couple of times.'),
    const SizedBox(height: 12),
    FilledButton(
      onPressed: () =>
          setState(() => stage = gaps.isEmpty ? _Stage.recall : _Stage.gaps),
      child: const Text('Test me'),
    ),
  ];

  List<Widget> _gaps(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final spans = <InlineSpan>[];
    var at = 0;
    for (final (number, gap) in gaps.indexed) {
      spans.add(TextSpan(text: text.substring(at, gap.start)));
      spans.add(
        TextSpan(
          text: number < filled ? gap[0] : '_____',
          style: TextStyle(
            color: number <= filled ? scheme.primary : scheme.onSurfaceVariant,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
      at = gap.end;
    }
    spans.add(TextSpan(text: text.substring(at)));
    final done = filled == gaps.length;
    return [
      Text.rich(TextSpan(children: spans), style: _verse),
      const SizedBox(height: 20),
      Text(
        done
            ? 'All filled.'
            : wrong
            ? 'Not that one. Try another.'
            : 'Tap the word that comes next.',
      ),
      const SizedBox(height: 12),
      if (!done)
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final number in offered)
              if (number >= filled)
                ActionChip(
                  label: Text(gaps[number][0]!),
                  onPressed: () => _choose(gaps[number][0]!),
                ),
          ],
        )
      else
        FilledButton(
          onPressed: () => setState(() => stage = _Stage.recall),
          child: const Text('Say it from memory'),
        ),
    ];
  }

  List<Widget> _recall() => [
    if (checked)
      Text(text, style: _verse)
    else ...[
      const Text('Say the verse aloud, then check.'),
      if (letters) ...[
        const SizedBox(height: 12),
        Text(initials(text), style: _verse),
      ],
    ],
    const SizedBox(height: 20),
    if (!checked) ...[
      FilledButton(
        onPressed: () => setState(() => checked = true),
        child: const Text('Check'),
      ),
      const SizedBox(height: 8),
      TextButton(
        onPressed: () => setState(() => letters = !letters),
        child: Text(letters ? 'Hide first letters' : 'Show first letters'),
      ),
    ] else ...[
      FilledButton(onPressed: () => _grade(true), child: const Text('Got it')),
      const SizedBox(height: 8),
      OutlinedButton(
        onPressed: () => _grade(false),
        child: const Text('Not yet'),
      ),
    ],
  ];

  List<Widget> _end(BuildContext context) => [
    const SizedBox(height: 24),
    Text(
      'Done for now',
      textAlign: TextAlign.center,
      style: Theme.of(
        context,
      ).textTheme.headlineSmall?.copyWith(fontFamily: 'Spectral'),
    ),
    const SizedBox(height: 8),
    Text(
      'You knew $known of ${widget.queue.length}.',
      textAlign: TextAlign.center,
    ),
    const SizedBox(height: 20),
    FilledButton(
      onPressed: () => Navigator.of(context).pop(),
      child: const Text('Back'),
    ),
  ];
}
