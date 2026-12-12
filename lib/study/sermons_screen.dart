/// Sermon and teaching notes: plain text kept on the device, with verses typed
/// as references (John 3:16, Romans 8:28-30) opened out in a second view.
library;

import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';

import '../device/note_lock.dart';
import '../data/bible_repository.dart';
import '../i18n/i18n.dart';
import '../prayer/prayer_journal_screen.dart';
import '../settings.dart';
import '../ui/gallery.dart';
import 'sermon_presenter.dart';

/// One set of notes.
class Sermon {
  const Sermon({
    required this.id,
    required this.title,
    required this.date,
    required this.text,
    required this.at,
  });

  final String id;
  final String title;
  final String date;
  final String text;

  /// When it was last changed, in milliseconds.
  final int at;

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'date': date,
    'text': text,
    'at': at,
  };

  /// Null where [json] is not a set of notes.
  static Sermon? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id'];
    final title = json['title'];
    final text = json['text'];
    final at = json['at'];
    if (id is! String || title is! String || text is! String || at is! int) {
      return null;
    }
    final date = json['date'];
    return Sermon(
      id: id,
      title: title,
      date: date is String ? date : '',
      text: text,
      at: at,
    );
  }
}

/// The notes kept in [settings], the latest date first.
List<Sermon> sermonsOf(Settings settings) {
  final saved = settings.sermons;
  if (saved.isEmpty) return const [];
  try {
    final list = jsonDecode(saved);
    if (list is! List) return const [];
    return [for (final entry in list) ?Sermon.fromJson(entry)]..sort((a, b) {
      final byDate = b.date.compareTo(a.date);
      return byDate != 0 ? byDate : b.at.compareTo(a.at);
    });
  } on FormatException {
    return const [];
  }
}

void saveSermons(Settings settings, List<Sermon> list) {
  settings.sermons = list.isEmpty
      ? ''
      : jsonEncode([for (final sermon in list) sermon.toJson()]);
}

/// Adds [theirs] to what is in [settings]: new notes are added, and notes with
/// the same id keep the one changed last.
void mergeSermons(Settings settings, Object? theirs) {
  if (theirs is! List) return;
  final mine = {for (final s in sermonsOf(settings)) s.id: s};
  for (final entry in theirs) {
    final sermon = Sermon.fromJson(entry);
    if (sermon == null) continue;
    final have = mine[sermon.id];
    if (have == null || sermon.at > have.at) mine[sermon.id] = sermon;
  }
  saveSermons(settings, mine.values.toList());
}

/// A reference typed in the notes, and where it points.
class FoundRef {
  const FoundRef(this.passage, this.last, this.label);

  /// Where it starts; the verse is null for a whole chapter.
  final Passage passage;

  /// The last verse of a range, or the first.
  final int last;
  final String label;
}

/// The references typed in [text]: "John 3:16", "1 Cor 13", "Rom 8:28-30".
List<FoundRef> findRefs(BibleRepository repository, String text) {
  final out = <FoundRef>[];
  final number = RegExp(
    r'(\d{1,3})(?:\s*:\s*(\d{1,3})(?:\s*[-–]\s*(\d{1,3}))?)?(?![\d:])',
  );
  final word = RegExp(r'[A-Za-z0-9]+\.?');
  for (final match in number.allMatches(text)) {
    final before = text.substring(0, match.start);
    final words = word.allMatches(before).toList();
    final tail = words.length > 4 ? words.sublist(words.length - 4) : words;
    for (var k = min(3, tail.length); k >= 1; k--) {
      final picked = tail.sublist(tail.length - k);
      if (before.substring(picked.last.end).trim().isNotEmpty) continue;
      final name = picked.map((m) => m[0]!).join(' ');
      if (!RegExp(r'[A-Za-z]').hasMatch(name)) continue;
      final verse = match[2];
      final passage = repository.reference(
        '$name ${match[1]}${verse == null ? '' : ':$verse'}',
      );
      if (passage == null) continue;
      final first = passage.verse;
      final last = match[3] == null ? first : int.parse(match[3]!);
      final book = repository.book(passage.book).name;
      out.add(
        FoundRef(
          passage,
          last == null || (first != null && last < first) ? (first ?? 0) : last,
          first == null
              ? '$book ${passage.chapter}'
              : '$book ${passage.chapter}:$first'
                    '${last != null && last > first ? '–$last' : ''}',
        ),
      );
      break;
    }
  }
  return out;
}

String newNoteId() {
  final random = Random.secure();
  return List.generate(8, (_) => random.nextInt(36).toRadixString(36)).join();
}

String todayText() {
  final now = DateTime.now();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${now.year}-${two(now.month)}-${two(now.day)}';
}

/// The list of notes. Pops with a [Passage] when a verse is opened in the reader.
class SermonsScreen extends StatefulWidget {
  const SermonsScreen({
    super.key,
    required this.repository,
    required this.settings,
  });

  final BibleRepository repository;
  final Settings settings;

  @override
  State<SermonsScreen> createState() => _SermonsScreenState();
}

class _SermonsScreenState extends State<SermonsScreen> {
  Future<void> _edit(Sermon? sermon) async {
    final picked = await Navigator.of(context).push<Passage>(
      MaterialPageRoute(
        builder: (_) => SermonEditor(
          repository: widget.repository,
          settings: widget.settings,
          sermon:
              sermon ??
              Sermon(
                id: newNoteId(),
                title: '',
                date: todayText(),
                text: '',
                at: 0,
              ),
        ),
      ),
    );
    if (!mounted) return;
    if (picked != null) {
      Navigator.of(context).pop(picked);
    } else {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final sermons = sermonsOf(widget.settings);
    final theme = Theme.of(context);
    return NoteGate(
      child: GalleryScaffold(
        plain: true,
        title: 'Sermon notes',
        body: ListView(
          padding: EdgeInsets.only(
            bottom: MediaQuery.paddingOf(context).bottom + 32,
          ),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
              child: Text(
                'Notes for a sermon, a Bible study or a class. Type a verse, '
                'such as John 3:16, and it opens out under its paragraph. They '
                'stay on this device and go into your backup.',
                style: theme.textTheme.bodyMedium,
              ),
            ),
            GalleryRow(title: 'New notes', onTap: () => _edit(null)),
            for (final sermon in sermons)
              GalleryRow(
                title: sermon.title.isEmpty ? 'Untitled' : sermon.title,
                under: sermon.date,
                onTap: () => _edit(sermon),
              ),
            if (sermons.isEmpty)
              const Padding(
                padding: EdgeInsets.all(20),
                child: Text('Nothing here yet.'),
              ),
          ],
        ),
      ),
    );
  }
}

/// Writing one set of notes, and reading them with their verses.
class SermonEditor extends StatefulWidget {
  const SermonEditor({
    super.key,
    required this.repository,
    required this.settings,
    required this.sermon,
  });

  final BibleRepository repository;
  final Settings settings;
  final Sermon sermon;

  @override
  State<SermonEditor> createState() => _SermonEditorState();
}

class _SermonEditorState extends State<SermonEditor> {
  late final _title = TextEditingController(text: widget.sermon.title);
  late final _date = TextEditingController(text: widget.sermon.date);
  late final _text = TextEditingController(text: widget.sermon.text);
  bool _reading = false;

  /// Lines turned into prayers while the page is open.
  final _prayed = <String>{};

  void _pray(String paragraph) {
    if (_prayed.contains(paragraph)) return;
    final title = _title.text.trim().isEmpty
        ? t('Untitled')
        : _title.text.trim();
    prayFor(
      widget.settings,
      paragraph,
      fill(t('From sermon notes: {title}, {date}'), {
        'title': title,
        'date': _date.text.trim(),
      }),
    );
    setState(() => _prayed.add(paragraph));
  }

  void _present() {
    _save();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SermonPresenterScreen(
          slides: sermonSlides(widget.repository, _title.text, _text.text),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _save();
    _title.dispose();
    _date.dispose();
    _text.dispose();
    super.dispose();
  }

  void _save() {
    if (_title.text.trim().isEmpty && _text.text.trim().isEmpty) return;
    final all = sermonsOf(
      widget.settings,
    ).where((sermon) => sermon.id != widget.sermon.id).toList();
    all.add(
      Sermon(
        id: widget.sermon.id,
        title: _title.text.trim().isEmpty ? 'Untitled' : _title.text.trim(),
        date: _date.text.trim(),
        text: _text.text,
        at: DateTime.now().millisecondsSinceEpoch,
      ),
    );
    saveSermons(widget.settings, all);
  }

  Future<void> _delete() async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete these notes?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    saveSermons(widget.settings, [
      for (final sermon in sermonsOf(widget.settings))
        if (sermon.id != widget.sermon.id) sermon,
    ]);
    // Nothing left to save when the page closes.
    _title.clear();
    _text.clear();
    Navigator.of(context).pop();
  }

  Widget _writing(BuildContext context) => ListView(
    padding: EdgeInsets.fromLTRB(
      20,
      8,
      20,
      MediaQuery.paddingOf(context).bottom + 32,
    ),
    children: [
      TextField(
        controller: _title,
        decoration: const InputDecoration(labelText: 'Title'),
        textCapitalization: TextCapitalization.sentences,
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _date,
        decoration: const InputDecoration(labelText: 'Date (year-month-day)'),
        keyboardType: TextInputType.datetime,
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _text,
        decoration: const InputDecoration(
          labelText: 'Notes',
          alignLabelWithHint: true,
          hintText:
              'Type your notes. A verse such as John 3:16 opens out '
              'in Read with verses.',
        ),
        minLines: 12,
        maxLines: null,
        textCapitalization: TextCapitalization.sentences,
      ),
      const SizedBox(height: 16),
      OutlinedButton(onPressed: _delete, child: const Text('Delete')),
    ],
  );

  Widget _readingView(BuildContext context) {
    final theme = Theme.of(context);
    final paragraphs = sermonParagraphs(_text.text);
    return SelectionArea(
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          20,
          8,
          20,
          MediaQuery.paddingOf(context).bottom + 32,
        ),
        children: [
          Text(
            _title.text.trim().isEmpty ? 'Untitled' : _title.text.trim(),
            style: theme.textTheme.headlineSmall,
          ),
          Text(_date.text, style: theme.textTheme.bodySmall),
          for (final paragraph in paragraphs) ...[
            Padding(
              padding: const EdgeInsets.only(top: 16, bottom: 6),
              child: Text(
                paragraph,
                style: const TextStyle(
                  fontFamily: 'Spectral',
                  fontSize: 17,
                  height: 1.55,
                ),
              ),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: _prayed.contains(paragraph)
                    ? null
                    : () => _pray(paragraph),
                child: Text(
                  _prayed.contains(paragraph)
                      ? '✓ ${t('In your prayer journal')}'
                      : t('Pray for this'),
                ),
              ),
            ),
            for (final ref in findRefs(widget.repository, paragraph))
              VerseQuote(repository: widget.repository, ref: ref),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GalleryScaffold(
      plain: true,
      title: 'Sermon notes',
      actions: [
        IconButton(
          tooltip: t('Present on a screen'),
          icon: const Icon(Icons.cast),
          onPressed: _present,
        ),
      ],
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
            child: SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: false, label: Text('Write')),
                ButtonSegment(value: true, label: Text('Read with verses')),
              ],
              selected: {_reading},
              onSelectionChanged: (chosen) =>
                  setState(() => _reading = chosen.first),
            ),
          ),
          Expanded(child: _reading ? _readingView(context) : _writing(context)),
        ],
      ),
    );
  }
}

/// A verse or two shown under the paragraph that names them. Pops the page
/// with the passage when it is opened in the reader.
class VerseQuote extends StatelessWidget {
  const VerseQuote({required this.repository, required this.ref});

  final BibleRepository repository;
  final FoundRef ref;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final book = ref.passage.book;
    final chapter = ref.passage.chapter;
    final first = ref.passage.verse ?? 1;
    // A chapter alone shows its first twelve verses.
    final last = ref.passage.verse == null ? 12 : ref.last;
    final verses = <String>[];
    for (var v = first; v <= last; v++) {
      final text = repository.verseText(Passage(book, chapter, v)).trim();
      if (text.isEmpty) {
        if (ref.passage.verse == null) break;
        continue;
      }
      verses.add('$v $text');
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      decoration: BoxDecoration(
        border: Border(
          left: BorderSide(color: theme.colorScheme.primary, width: 2),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            ref.label,
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.primary,
            ),
          ),
          for (final verse in verses)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                verse,
                style: const TextStyle(
                  fontFamily: 'Spectral',
                  fontSize: 16,
                  height: 1.5,
                ),
              ),
            ),
          if (verses.isEmpty) const Text('The text could not be found.'),
          TextButton(
            onPressed: () => Navigator.of(context).pop(ref.passage),
            child: const Text('Open in the reader'),
          ),
        ],
      ),
    );
  }
}
