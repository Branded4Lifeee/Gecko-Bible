/// Your studies: make a study from your notes or a theme, write a note on each
/// passage, share it by a branded4life.net link, and follow studies shared
/// with you one passage at a time. The same as the website's Your studies.
/// Every screen here pops with a [Passage] to read it in place.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/bible_repository.dart';
import '../data/topics.dart';
import '../data/user_data.dart';
import '../i18n/i18n.dart';
import '../reading_font.dart';
import '../settings.dart';
import '../share/share_links.dart';
import 'my_studies.dart';

class StudiesScreen extends StatelessWidget {
  const StudiesScreen({
    super.key,
    required this.repository,
    required this.settings,
    required this.userData,
  });

  final BibleRepository repository;
  final Settings settings;
  final UserData userData;

  Future<void> _open(BuildContext context, MyStudy study) async {
    final picked = await Navigator.of(context).push<Passage>(
      MaterialPageRoute(
        builder: (_) => study.followed
            ? StudyReadScreen(
                repository: repository,
                settings: settings,
                id: study.id,
              )
            : StudyEditScreen(
                repository: repository,
                settings: settings,
                id: study.id,
              ),
      ),
    );
    if (picked != null && context.mounted) Navigator.of(context).pop(picked);
  }

  Future<void> _fromNotes(BuildContext context) async {
    final notes = [
      for (final (p, m) in userData.all())
        if (m.note.trim().isNotEmpty)
          (
            book: p.book,
            chapter: p.chapter,
            verse: p.verse ?? 0,
            note: m.note,
            folder: m.folder,
          ),
    ];
    if (notes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            t('You have no notes yet. Tap a verse while reading to write one.'),
          ),
        ),
      );
      return;
    }
    final counts = <String, int>{};
    for (final n in notes) {
      counts[n.folder] = (counts[n.folder] ?? 0) + 1;
    }
    final folders = counts.keys.toList()..sort();
    // null is every note; otherwise the folder ('' is no folder).
    final picked = await showModalBottomSheet<(String?,)>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(title: Text(t('Which notes?'))),
            if (folders.length > 1)
              ListTile(
                leading: const Icon(Icons.notes),
                title: Text(t('All my notes')),
                trailing: Text('${notes.length}'),
                onTap: () => Navigator.of(context).pop((null,)),
              ),
            for (final f in folders)
              ListTile(
                leading: const Icon(Icons.folder_outlined),
                title: Text(f.isEmpty ? t('Notes without a folder') : f),
                trailing: Text('${counts[f]}'),
                onTap: () => Navigator.of(context).pop((f,)),
              ),
          ],
        ),
      ),
    );
    if (picked == null || !context.mounted) return;
    final folder = picked.$1;
    final study = putStudy(
      settings,
      MyStudy(
        id: MyStudy.newId(),
        title: folder == null || folder.isEmpty ? t('My notes') : folder,
        steps: stepsFromNotes(repository, notes, folder),
        at: DateTime.now().millisecondsSinceEpoch,
      ),
    );
    await _open(context, study);
  }

  Future<void> _empty(BuildContext context) async {
    final study = putStudy(
      settings,
      MyStudy(
        id: MyStudy.newId(),
        title: t('A new study'),
        at: DateTime.now().millisecondsSinceEpoch,
      ),
    );
    await _open(context, study);
  }

  Future<void> _openLink(BuildContext context) async {
    final field = TextEditingController();
    final text = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t('Open a shared link')),
        content: TextField(
          controller: field,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'https://branded4life.net/s/…',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(t('Cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(field.text),
            child: Text(t('Open')),
          ),
        ],
      ),
    );
    field.dispose();
    if (text == null || !context.mounted) return;
    final id = shareIdFrom(text);
    if (id == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(t('That is not a branded4life.net/s/ link.'))),
      );
      return;
    }
    final picked = await Navigator.of(context).push<Passage>(
      MaterialPageRoute(
        builder: (_) => SharedLinkScreen(
          repository: repository,
          settings: settings,
          id: id,
        ),
      ),
    );
    if (picked != null && context.mounted) Navigator.of(context).pop(picked);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(t('Your studies')),
        actions: [
          IconButton(
            tooltip: t('Open a shared link'),
            icon: const Icon(Icons.link),
            onPressed: () => _openLink(context),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: settings,
        builder: (context, _) {
          final all = studiesOf(settings);
          final mine = [
            for (final s in all)
              if (!s.followed) s,
          ];
          final followed = [
            for (final s in all)
              if (s.followed) s,
          ];
          return ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                child: Text(
                  t(
                    'Turn your notes or a theme into a study others can follow, passage by passage, with your notes beside each one.',
                  ),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.sticky_note_2_outlined),
                title: Text(t('From my notes')),
                subtitle: Text(t('Your notes in a folder, in Bible order')),
                onTap: () => _fromNotes(context),
              ),
              ListTile(
                leading: const Icon(Icons.add),
                title: Text(t('Start empty')),
                subtitle: Text(t('Add passages one by one')),
                onTap: () => _empty(context),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                child: Text(
                  t(
                    'To make a study of a theme, open Topics, pick a subject and choose Make it a study.',
                  ),
                  style: theme.textTheme.bodySmall,
                ),
              ),
              if (mine.isNotEmpty) _label(context, t('Made by you')),
              for (final s in mine)
                ListTile(
                  title: Text(s.title),
                  subtitle: Text(
                    '${fill(t('{n} passages'), {'n': s.steps.length})}'
                    '${s.share.isNotEmpty ? ' · ${t('shared')}' : ''}',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _open(context, s),
                ),
              if (followed.isNotEmpty) _label(context, t('Shared with you')),
              for (final s in followed)
                ListTile(
                  title: Text(s.title),
                  subtitle: Text(
                    fill(t('Passage {n} of {all}'), {
                      'n': s.steps.isEmpty ? 0 : s.step + 1,
                      'all': s.steps.length,
                    }),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _open(context, s),
                ),
              if (all.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(
                    t('Studies you make or follow will be listed here.'),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _label(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 20, 20, 4),
    child: Text(
      text,
      style: Theme.of(context).textTheme.titleMedium?.copyWith(
        color: Theme.of(context).colorScheme.primary,
      ),
    ),
  );
}

/// A study of a theme's passages, made from Topics and opened for notes.
Future<void> makeThemeStudy(
  BuildContext context, {
  required BibleRepository repository,
  required Settings settings,
  required String title,
  required List<TopicPassage> steps,
}) async {
  final study = putStudy(
    settings,
    MyStudy(
      id: MyStudy.newId(),
      title: title,
      steps: [
        for (final s in steps)
          StudyStep(s.book, s.chapter, s.verse, s.endChapter, s.endVerse),
      ],
      at: DateTime.now().millisecondsSinceEpoch,
    ),
  );
  final picked = await Navigator.of(context).push<Passage>(
    MaterialPageRoute(
      builder: (_) => StudyEditScreen(
        repository: repository,
        settings: settings,
        id: study.id,
      ),
    ),
  );
  if (picked != null && context.mounted) Navigator.of(context).pop(picked);
}

/// Making a study of one's own: title, intro, a note on each passage, share.
class StudyEditScreen extends StatefulWidget {
  const StudyEditScreen({
    super.key,
    required this.repository,
    required this.settings,
    required this.id,
  });

  final BibleRepository repository;
  final Settings settings;
  final String id;

  @override
  State<StudyEditScreen> createState() => _StudyEditScreenState();
}

class _StudyEditScreenState extends State<StudyEditScreen> {
  late MyStudy study = studiesOf(
    widget.settings,
  ).firstWhere((s) => s.id == widget.id);
  late final title = TextEditingController(text: study.title);
  late final intro = TextEditingController(text: study.intro);
  final add = TextEditingController();
  bool busy = false;

  @override
  void dispose() {
    putStudy(widget.settings, study);
    title.dispose();
    intro.dispose();
    add.dispose();
    super.dispose();
  }

  void _change(MyStudy next) {
    setState(() => study = next);
    putStudy(widget.settings, next);
  }

  void _addTyped() {
    final s = typedStep(widget.repository, add.text);
    if (s == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(t('That passage was not found.'))));
      return;
    }
    add.clear();
    _change(study.copyWith(steps: [...study.steps, s]));
  }

  Future<void> _share() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => busy = true);
    try {
      final body = studyBody(widget.repository, study);
      var id = study.share;
      if (id.isNotEmpty && widget.settings.shareKey(id) != null) {
        await updateShare(widget.settings, id, 'study', study.title, body);
      } else {
        id = await makeShare(widget.settings, 'study', study.title, body);
        _change(study.copyWith(share: id));
      }
      final link = shareLink(id);
      await Clipboard.setData(ClipboardData(text: link));
      messenger.showSnackBar(
        SnackBar(content: Text('${t('Link copied')}: $link')),
      );
    } on Object catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            e is HttpException
                ? e.message
                : t(
                    'Could not make the link. Check the connection and try again.',
                  ),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _delete() async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          fill(t('Delete “{title}”? Its link stops working too.'), {
            'title': study.title,
          }),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(t('Cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(t('Delete study')),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    if (study.share.isNotEmpty) {
      try {
        await deleteShare(widget.settings, study.share);
      } on Object {
        // Offline: the study goes; the link can be taken down later.
      }
    }
    dropStudy(widget.settings, study.id);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final repository = widget.repository;
    return PopScope(
      canPop: true,
      child: Scaffold(
        appBar: AppBar(
          title: Text(t('Your studies')),
          actions: [
            IconButton(
              tooltip: t('Read it step by step'),
              icon: const Icon(Icons.chrome_reader_mode_outlined),
              onPressed: study.steps.isEmpty
                  ? null
                  : () async {
                      putStudy(widget.settings, study);
                      final picked = await Navigator.of(context).push<Passage>(
                        MaterialPageRoute(
                          builder: (_) => StudyReadScreen(
                            repository: repository,
                            settings: widget.settings,
                            id: study.id,
                          ),
                        ),
                      );
                      if (picked != null && context.mounted) {
                        Navigator.of(context).pop(picked);
                      }
                    },
            ),
            IconButton(
              tooltip: t('Delete study'),
              icon: const Icon(Icons.delete_outline),
              onPressed: _delete,
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            TextField(
              controller: title,
              maxLength: 120,
              style: theme.textTheme.titleLarge,
              decoration: InputDecoration(labelText: t('Title')),
              onChanged: (v) => _change(study.copyWith(title: v)),
            ),
            TextField(
              controller: intro,
              minLines: 2,
              maxLines: 5,
              decoration: InputDecoration(
                labelText: t('A few words to start (optional)'),
              ),
              onChanged: (v) => _change(study.copyWith(intro: v)),
            ),
            const SizedBox(height: 16),
            Text(t('Passages'), style: theme.textTheme.titleMedium),
            if (study.steps.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  t(
                    'Add the passages of your study, then write a note on each.',
                  ),
                ),
              ),
            for (final (i, s) in study.steps.indexed)
              Padding(
                key: ValueKey('$i:${s.book}.${s.chapter}.${s.verse}'),
                padding: const EdgeInsets.only(top: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextButton(
                            style: TextButton.styleFrom(
                              alignment: Alignment.centerLeft,
                              padding: EdgeInsets.zero,
                            ),
                            onPressed: () => Navigator.of(context).pop(
                              Passage(
                                s.book,
                                s.chapter < 1 ? 1 : s.chapter,
                                s.verse == 0 ? null : s.verse,
                              ),
                            ),
                            child: Text(s.name(repository)),
                          ),
                        ),
                        IconButton(
                          tooltip: t('Move up'),
                          icon: const Icon(Icons.arrow_upward, size: 20),
                          onPressed: i == 0
                              ? null
                              : () {
                                  final steps = [...study.steps];
                                  steps.insert(i - 1, steps.removeAt(i));
                                  _change(study.copyWith(steps: steps));
                                },
                        ),
                        IconButton(
                          tooltip: t('Move down'),
                          icon: const Icon(Icons.arrow_downward, size: 20),
                          onPressed: i == study.steps.length - 1
                              ? null
                              : () {
                                  final steps = [...study.steps];
                                  steps.insert(i + 1, steps.removeAt(i));
                                  _change(study.copyWith(steps: steps));
                                },
                        ),
                        IconButton(
                          tooltip: t('Remove'),
                          icon: const Icon(Icons.close, size: 20),
                          onPressed: () => _change(
                            study.copyWith(
                              steps: [...study.steps]..removeAt(i),
                            ),
                          ),
                        ),
                      ],
                    ),
                    TextFormField(
                      initialValue: s.note,
                      minLines: 1,
                      maxLines: 6,
                      decoration: InputDecoration(
                        hintText: t('Your note on this passage'),
                        border: const OutlineInputBorder(),
                      ),
                      onChanged: (v) {
                        final steps = [...study.steps];
                        steps[i] = s.withNote(v);
                        _change(study.copyWith(steps: steps));
                      },
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: add,
                    decoration: InputDecoration(
                      hintText: t('Add a passage, such as John 3:16-18'),
                    ),
                    onSubmitted: (_) => _addTyped(),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(onPressed: _addTyped, child: Text(t('Add'))),
              ],
            ),
            const SizedBox(height: 24),
            Text(t('Share'), style: theme.textTheme.titleMedium),
            const SizedBox(height: 6),
            Text(
              study.share.isEmpty
                  ? t(
                      'Share this study by a branded4life.net link. Others can follow it step by step, with your notes. Your other notes stay private.',
                    )
                  : t(
                      'Anyone with the link can open this study and follow it. Changes you make here reach them when you update the link.',
                    ),
            ),
            if (study.share.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: SelectableText(
                  shareLink(study.share),
                  style: TextStyle(color: theme.colorScheme.primary),
                ),
              ),
            const SizedBox(height: 10),
            FilledButton.icon(
              icon: const Icon(Icons.link),
              onPressed:
                  busy || study.steps.isEmpty || study.title.trim().isEmpty
                  ? null
                  : _share,
              label: Text(
                busy
                    ? t('Making the link…')
                    : study.share.isEmpty
                    ? t('Make a link')
                    : t('Update the link'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A typed passage, such as "John 3:16-18", "rom 8 28" or "Psalm 23".
StudyStep? typedStep(BibleRepository repository, String text) {
  final m = RegExp(
    r'^\s*(.*?[A-Za-z])\.?\s*(\d+)(?:\s*[:. ]\s*(\d+))?(?:\s*[–—-]\s*(\d+)(?::(\d+))?)?\s*$',
  ).firstMatch(text);
  if (m == null) return null;
  final typed = m[1]!.toLowerCase().replaceAll(' ', '');
  Book? book;
  for (final b in repository.books) {
    final name = b.name.toLowerCase().replaceAll(' ', '');
    if (name == typed || b.code.toLowerCase() == typed) {
      book = b;
      break;
    }
  }
  book ??= [
    for (final b in repository.books)
      if (b.name.toLowerCase().replaceAll(' ', '').startsWith(typed)) b,
  ].firstOrNull;
  if (book == null && typed.endsWith('s')) {
    // "Psalm" and "Psalms".
    book = repository.books
        .where(
          (b) =>
              b.name.toLowerCase().replaceAll(' ', '') == '${typed}s' ||
              b.name.toLowerCase().replaceAll(' ', '') ==
                  typed.substring(0, typed.length - 1),
        )
        .firstOrNull;
  }
  if (book == null) return null;
  final chapter = int.parse(m[2]!);
  if (chapter < 1 || chapter > book.chapters) return null;
  final verse = m[3] == null ? 0 : int.parse(m[3]!);
  var endChapter = chapter, endVerse = verse;
  if (m[4] != null && m[5] != null) {
    endChapter = int.parse(m[4]!);
    endVerse = int.parse(m[5]!);
  } else if (m[4] != null) {
    if (verse > 0) {
      endVerse = int.parse(m[4]!);
    } else {
      endChapter = int.parse(m[4]!);
    }
  }
  if (endChapter < chapter ||
      (endChapter == chapter && verse > 0 && endVerse < verse)) {
    endChapter = chapter;
    endVerse = verse;
  }
  return StudyStep(
    book.id,
    chapter,
    verse,
    endChapter.clamp(chapter, book.chapters),
    endVerse,
  );
}

/// Steps through a study, one passage at a time, with its notes.
class StudyReadScreen extends StatefulWidget {
  const StudyReadScreen({
    super.key,
    required this.repository,
    required this.settings,
    required this.id,
  });

  final BibleRepository repository;
  final Settings settings;
  final String id;

  @override
  State<StudyReadScreen> createState() => _StudyReadScreenState();
}

class _StudyReadScreenState extends State<StudyReadScreen> {
  late MyStudy study = studiesOf(
    widget.settings,
  ).firstWhere((s) => s.id == widget.id);
  late int step = study.step.clamp(
    0,
    study.steps.isEmpty ? 0 : study.steps.length - 1,
  );

  void _move(int by) {
    setState(() => step = (step + by).clamp(0, study.steps.length - 1));
    // The step alone: the study's own time stays, so sync keeps newer words.
    study = putStudy(widget.settings, study.copyWith(step: step), touch: false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final repository = widget.repository;
    if (study.steps.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(study.title)),
        body: Center(child: Text(t('This study has no passages yet.'))),
      );
    }
    final s = study.steps[step];
    final verses = repository.chapter(
      Passage(s.book, s.chapter < 1 ? 1 : s.chapter),
    );
    final numbered = [
      for (final v in verses)
        if (v.label != '0') v,
    ];
    final last = numbered.isEmpty ? 1 : numbered.last.number;
    final from = s.verse == 0 ? 1 : s.verse;
    final to = s.verse == 0 || s.endChapter != s.chapter
        ? last
        : (s.endVerse < from ? from : s.endVerse);
    final shown = [
      for (final v in numbered)
        if (v.number >= from && v.number <= to) v,
    ].take(12).toList();
    final more = s.verse == 0 || s.endChapter != s.chapter || to - from >= 12;
    final size = widget.settings.textSize;
    return Scaffold(
      appBar: AppBar(
        title: Text(study.title),
        actions: [
          if (study.followed)
            IconButton(
              tooltip: t('Stop following this study'),
              icon: const Icon(Icons.bookmark_remove_outlined),
              onPressed: () {
                dropStudy(widget.settings, study.id);
                Navigator.of(context).pop();
              },
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        children: [
          if (step == 0 && study.intro.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                study.intro,
                style: theme.textTheme.bodyLarge?.copyWith(
                  fontStyle: FontStyle.italic,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          Text(
            fill(t('Passage {n} of {all}'), {
              'n': step + 1,
              'all': study.steps.length,
            }),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: (step + 1) / study.steps.length,
              minHeight: 3,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            s.name(repository).toUpperCase(),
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
          if (s.note.trim().isNotEmpty)
            Container(
              margin: const EdgeInsets.only(top: 16),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withValues(alpha: 0.08),
                border: Border(
                  left: BorderSide(color: theme.colorScheme.primary, width: 3),
                ),
                borderRadius: const BorderRadius.horizontal(
                  right: Radius.circular(12),
                ),
              ),
              child: Text(s.note),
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
                  child: Text('‹ ${t('Back')}'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 3,
                child: FilledButton.tonal(
                  onPressed: () => Navigator.of(context).pop(
                    Passage(
                      s.book,
                      s.chapter < 1 ? 1 : s.chapter,
                      s.verse == 0 ? null : s.verse,
                    ),
                  ),
                  child: Text(t('Read it in place')),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  onPressed: step == study.steps.length - 1
                      ? null
                      : () => _move(1),
                  child: Text('${t('Next')} ›'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A branded4life.net/s/ link opened in the app: a study to follow, or the
/// chapter a friend asked you to read with them.
class SharedLinkScreen extends StatefulWidget {
  const SharedLinkScreen({
    super.key,
    required this.repository,
    required this.settings,
    required this.id,
  });

  final BibleRepository repository;
  final Settings settings;
  final String id;

  @override
  State<SharedLinkScreen> createState() => _SharedLinkScreenState();
}

class _SharedLinkScreenState extends State<SharedLinkScreen> {
  Share? share;
  String? problem;

  @override
  void initState() {
    super.initState();
    fetchShare(widget.id).then(
      (s) {
        if (!mounted) return;
        if (s.kind == 'friend' &&
            s.body is Map &&
            (s.body as Map)['book'] is int &&
            (s.body as Map)['chapter'] is int) {
          final body = s.body as Map;
          Navigator.of(
            context,
          ).pop(Passage(body['book'] as int, body['chapter'] as int));
          return;
        }
        setState(() => share = s);
      },
      onError: (Object e) {
        if (mounted) {
          setState(
            () => problem = e is HttpException
                ? e.message
                : t(
                    'Could not open the link. Check the connection and try again.',
                  ),
          );
        }
      },
    );
  }

  void _follow(({String intro, List<StudyStep> steps}) got) {
    final s = share!;
    final id = 'f-${s.id}';
    final had = studiesOf(widget.settings).where((x) => x.id == id).firstOrNull;
    putStudy(
      widget.settings,
      MyStudy(
        id: id,
        title: s.title,
        intro: got.intro,
        steps: got.steps,
        from: s.id,
        step: had == null
            ? 0
            : had.step.clamp(0, got.steps.isEmpty ? 0 : got.steps.length - 1),
        at: DateTime.now().millisecondsSinceEpoch,
      ),
    );
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<Passage>(
        builder: (_) => StudyReadScreen(
          repository: widget.repository,
          settings: widget.settings,
          id: id,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = share;
    Widget body;
    if (problem != null) {
      body = Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(problem!),
        ),
      );
    } else if (s == null) {
      body = const Center(child: CircularProgressIndicator());
    } else if (s.kind != 'study') {
      body = Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          t(
            'This version of the app cannot open this kind of link yet. Open it in your browser instead.',
          ),
        ),
      );
    } else {
      ({String intro, List<StudyStep> steps})? got;
      try {
        got = readStudyBody(widget.repository, s.body);
      } on FormatException {
        got = null;
      }
      final following = studiesOf(
        widget.settings,
      ).any((x) => x.id == 'f-${s.id}');
      body = got == null
          ? Center(child: Text(t('This study could not be read.')))
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: [
                Text(s.title, style: theme.textTheme.headlineSmall),
                if (got.intro.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      got.intro,
                      style: const TextStyle(fontStyle: FontStyle.italic),
                    ),
                  ),
                const SizedBox(height: 12),
                Text(
                  fill(
                    t(
                      'A study of {n} passages, each with a note, to follow one at a time.',
                    ),
                    {'n': got.steps.length},
                  ),
                ),
                const SizedBox(height: 8),
                for (final x in got.steps.take(6))
                  Text('•  ${x.name(widget.repository)}'),
                if (got.steps.length > 6) const Text('…'),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: got.steps.isEmpty ? null : () => _follow(got!),
                  child: Text(
                    following ? t('Open the study') : t('Follow this study'),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  t(
                    'Following keeps a copy on this device, with your place in it. Nothing about you is sent to the person who shared it.',
                  ),
                  style: theme.textTheme.bodySmall,
                ),
              ],
            );
    }
    return Scaffold(
      appBar: AppBar(title: Text(t('Shared with you'))),
      body: body,
    );
  }
}
