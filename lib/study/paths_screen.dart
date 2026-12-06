import 'package:flutter/material.dart';

import '../art/art_block.dart';
import '../art/art_places.dart';
import '../compare/compare_screen.dart';
import '../data/bible_repository.dart';
import '../data/study_repository.dart';
import '../data/user_data.dart';
import '../reader/book_picker.dart';
import '../settings.dart';
import '../ui/panels.dart';
import 'name_screen.dart';
import 'paths_content.dart';
import 'word_screen.dart';
import '../ui/gallery.dart';

/// How many steps of a path are done, and the first that isn't. [next] is the
/// number of steps once all are done.
({int done, int next}) pathProgress(UserData userData, StudyPath path) {
  final saved = userData.steps(path.id);
  var done = 0;
  int? next;
  for (var i = 0; i < path.steps.length; i++) {
    if (saved[i]?.done ?? false) {
      done++;
    } else {
      next ??= i;
    }
  }
  return (done: done, next: next ?? path.steps.length);
}

/// Opens a page, and closes the one that opened it if a [Passage] comes back,
/// so that the passage finds its way to the reader.
Future<void> _pass(BuildContext context, Widget screen) async {
  final navigator = Navigator.of(context);
  final picked = await navigator.push<Passage>(
    MaterialPageRoute(builder: (_) => screen),
  );
  if (picked != null && context.mounted) navigator.pop(picked);
}

/// Every study path, and any book taken a chapter at a time. Pops with a
/// [Passage] to open in the reader.
class PathsScreen extends StatelessWidget {
  const PathsScreen({
    super.key,
    required this.repository,
    required this.userData,
    required this.settings,
  });

  final BibleRepository repository;
  final UserData userData;
  final Settings settings;

  Widget _path(StudyPath path) => PathScreen(
    repository: repository,
    userData: userData,
    settings: settings,
    path: path,
  );

  Future<void> _chooseBook(BuildContext context) async {
    final navigator = Navigator.of(context);
    final chosen = await navigator.push<Passage>(
      MaterialPageRoute(builder: (_) => BookPicker(books: repository.books)),
    );
    if (chosen == null || !context.mounted) return;
    final path = bookPath(repository.book(chosen.book));
    settings.activePath = path.id;
    await _pass(
      context,
      StepScreen(
        repository: repository,
        userData: userData,
        settings: settings,
        path: path,
        index: chosen.chapter - 1,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => GalleryScaffold(
    title: 'Study paths',
    art: heroArt(92),
    body: ListenableBuilder(
      listenable: Listenable.merge([userData, settings]),
      builder: (context, _) {
        final books = [
          for (final id in {?settings.activePath, ...userData.startedPaths()})
            if (id.startsWith('book.')) ?findPath(repository, id),
        ];
        return ListView(
          padding: EdgeInsets.fromLTRB(
            16,
            0,
            16,
            MediaQuery.paddingOf(context).bottom + 20,
          ),
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                'Short readings in order, each with something to think about. '
                'Go at your own pace.',
              ),
            ),
            if (books.isNotEmpty) ...[
              const SectionLabel('Your books'),
              Panel(children: [for (final path in books) _tile(context, path)]),
            ],
            for (final group in {
              for (final path in studyPaths) path.group,
            }) ...[
              SectionLabel(group),
              Panel(
                children: [
                  for (final path in studyPaths)
                    if (path.group == group) _tile(context, path),
                ],
              ),
            ],
            const SectionLabel('Any book'),
            Panel(
              children: [
                ListTile(
                  leading: const Icon(Icons.menu_book_outlined),
                  title: const Text('Study a book chapter by chapter'),
                  subtitle: const Text('Choose a book and where to start'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _chooseBook(context),
                ),
              ],
            ),
          ],
        );
      },
    ),
  );

  Widget _tile(BuildContext context, StudyPath path) {
    final done = pathProgress(userData, path).done;
    final all = path.steps.length;
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      title: Text(path.title),
      subtitle: Text(
        done == 0
            ? '$all steps'
            : done == all
            ? 'Finished'
            : '$done of $all done',
        style: TextStyle(color: done == 0 ? null : scheme.primary),
      ),
      trailing: Icon(done == all ? Icons.check_circle : Icons.chevron_right),
      onTap: () => _pass(context, _path(path)),
    );
  }
}

/// One path: what it is about and its steps. Pops with a [Passage].
class PathScreen extends StatelessWidget {
  const PathScreen({
    super.key,
    required this.repository,
    required this.userData,
    required this.settings,
    required this.path,
  });

  final BibleRepository repository;
  final UserData userData;
  final Settings settings;
  final StudyPath path;

  Future<void> _step(BuildContext context, int index) {
    settings.activePath = path.id;
    return _pass(
      context,
      StepScreen(
        repository: repository,
        userData: userData,
        settings: settings,
        path: path,
        index: index,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GalleryScaffold(
      title: 'Study path',
      body: ListenableBuilder(
        listenable: userData,
        builder: (context, _) {
          final saved = userData.steps(path.id);
          final (:done, :next) = pathProgress(userData, path);
          final all = path.steps.length;
          return ListView(
            padding: EdgeInsets.fromLTRB(
              16,
              8,
              16,
              MediaQuery.paddingOf(context).bottom + 20,
            ),
            children: [
              Text(
                path.title,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontFamily: 'Spectral',
                ),
              ),
              if (path.opening.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(path.opening, style: const TextStyle(height: 1.5)),
              ],
              const SizedBox(height: 16),
              LinearProgressIndicator(
                value: done / all,
                minHeight: 3,
                borderRadius: BorderRadius.circular(2),
              ),
              const SizedBox(height: 6),
              Text('$done of $all done'),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => _step(context, next == all ? 0 : next),
                child: Text(
                  done == 0
                      ? 'Start'
                      : next == all
                      ? 'Go through it again'
                      : 'Continue',
                ),
              ),
              const SizedBox(height: 16),
              Panel(
                children: [
                  for (final (index, step) in path.steps.indexed)
                    ListTile(
                      leading: saved[index]?.done ?? false
                          ? Icon(
                              Icons.check_circle,
                              color: theme.colorScheme.primary,
                              semanticLabel: 'Done',
                            )
                          : CircleAvatar(
                              radius: 12,
                              child: Text(
                                '${index + 1}',
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                      title: Text(step.title),
                      subtitle: step.read.isEmpty
                          ? null
                          : Text(step.read.join(', ')),
                      onTap: () => _step(context, index),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

/// One step: the readings, a note, things to look into and a question. Moving
/// on stays on this page. Pops with a [Passage] to open in the reader.
class StepScreen extends StatefulWidget {
  const StepScreen({
    super.key,
    required this.repository,
    required this.userData,
    required this.settings,
    required this.path,
    required this.index,
  });

  final BibleRepository repository;
  final UserData userData;
  final Settings settings;
  final StudyPath path;
  final int index;

  @override
  State<StepScreen> createState() => _StepScreenState();
}

class _StepScreenState extends State<StepScreen> {
  late var index = widget.index;
  late final answer = TextEditingController(text: _written);

  String get _written =>
      widget.userData.steps(widget.path.id)[index]?.answer ?? '';

  @override
  void dispose() {
    answer.dispose();
    super.dispose();
  }

  void _done() {
    widget.userData.saveStep(widget.path.id, index, done: true);
    if (index + 1 == widget.path.steps.length) {
      Navigator.of(context).pop();
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      index++;
      answer.text = _written;
    });
  }

  void _open(Passage passage) => Navigator.of(context).pop(passage);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final path = widget.path;
    final step = path.steps[index];
    final last = index + 1 == path.steps.length;
    return GalleryScaffold(
      title: 'Step ${index + 1} of ${path.steps.length}',
      body: SafeArea(
        child: SingleChildScrollView(
          // A new step starts at the top.
          key: ValueKey(index),
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                path.title,
                style: TextStyle(color: theme.colorScheme.primary),
              ),
              Text(
                step.title,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontFamily: 'Spectral',
                ),
              ),
              if (step.note.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(step.note, style: const TextStyle(height: 1.5)),
              ],
              for (final reading in step.read) ..._reading(reading),
              if (step.looks.isNotEmpty) ...[
                const SectionLabel('Look closer'),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [for (final look in step.looks) _look(look)],
                ),
              ],
              if (step.question.isNotEmpty) ...[
                const SectionLabel('To think about'),
                Text(step.question, style: theme.textTheme.titleMedium),
                const SizedBox(height: 12),
                TextField(
                  controller: answer,
                  minLines: 2,
                  maxLines: 8,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    hintText: 'Write if you like',
                    helperText: 'Saved on your phone with your notes.',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  onChanged: (text) =>
                      widget.userData.saveStep(path.id, index, answer: text),
                ),
              ],
              const SizedBox(height: 24),
              FilledButton.icon(
                icon: const Icon(Icons.check),
                label: Text(last ? 'Done, finish' : 'Done, next step'),
                onPressed: _done,
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _reading(String reading) {
    final range = readingRange(widget.repository, reading);
    return [
      SectionLabel(
        reading,
        trailing: range == null
            ? null
            : TextButton(
                onPressed: () => _open(range.passage),
                child: const Text('Open in reader'),
              ),
      ),
      _Verses(readingVerses(widget.repository, reading)),
      if (range != null)
        for (final placed in artIn(
          widget.repository,
          range.passage.book,
          range.passage.chapter,
        ))
          // Art of any verse that is part of this reading.
          if (placed.from <= range.to && placed.to >= range.from)
            ArtBlock(
              repository: widget.repository,
              art: placed.art,
              onGo: _open,
            ),
    ];
  }

  Widget _look(Look look) {
    final repository = widget.repository;
    final (icon, label, onTap) = switch (look) {
      WordLook() => (
        Icons.translate,
        look.label,
        () => _pass(
          context,
          WordScreen(
            repository: repository,
            word: Word(
              text: look.label,
              translit: '',
              gloss: '',
              strong: look.strong,
              morph: '',
            ),
          ),
        ),
      ),
      PlaceLook() => (
        Icons.place_outlined,
        '${look.name} on the map',
        () {
          final name = findPlace(repository, look.name);
          if (name != null) {
            _pass(context, NameScreen(repository: repository, name: name));
          }
        },
      ),
      CompareLook() => (
        Icons.splitscreen,
        look.label,
        () => _pass(
          context,
          CompareScreen(
            repository: repository,
            first: repository.reference(look.first)!,
            second: repository.reference(look.second)!,
          ),
        ),
      ),
      VerseLook() => (Icons.link, look.reference, () => _peek(look.reference)),
    };
    return ActionChip(
      avatar: Icon(icon, size: 18),
      label: Text(label),
      onPressed: onTap,
    );
  }

  /// A related verse, shown without leaving the step.
  Future<void> _peek(String reference) async {
    final range = readingRange(widget.repository, reference);
    if (range == null) return;
    final open = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheet) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(reference, style: Theme.of(sheet).textTheme.titleMedium),
              const SizedBox(height: 8),
              _Verses(readingVerses(widget.repository, reference)),
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: () => Navigator.of(sheet).pop(true),
                child: const Text('Open in the reader'),
              ),
            ],
          ),
        ),
      ),
    );
    if (open == true && mounted) _open(range.passage);
  }
}

/// The place of that name on the map, if there is one.
Name? findPlace(BibleRepository repository, String name) => repository
    .namesLike(name)
    .map((found) => found.$1)
    .where(
      (found) =>
          found.kind == 'Place' && found.name == name && found.place != null,
    )
    .firstOrNull;

/// Verses run together as a paragraph, each with its number.
class _Verses extends StatelessWidget {
  const _Verses(this.verses);

  final List<Verse> verses;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Text.rich(
      TextSpan(
        children: [
          for (final verse in verses)
            // A psalm's heading has no number.
            if (verse.label == '0')
              TextSpan(
                text: '${verse.english}\n',
                style: const TextStyle(fontStyle: FontStyle.italic),
              )
            else ...[
              TextSpan(
                text: '${verse.label} ',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: scheme.primary,
                ),
              ),
              TextSpan(text: '${verse.english} '),
            ],
        ],
      ),
      style: const TextStyle(fontFamily: 'Spectral', fontSize: 18, height: 1.6),
    );
  }
}
