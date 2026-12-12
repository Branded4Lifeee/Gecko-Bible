/// A prayer journal, as the website keeps it: what was asked and when, the
/// verses prayed with (typed as references and opened out below), and the day
/// it was answered. Kept in the settings, in backups and in sync.
library;

import 'dart:convert';

import 'package:flutter/material.dart';

import '../device/note_lock.dart';
import '../data/backup.dart';
import '../data/bible_repository.dart';
import '../settings.dart';
import '../study/sermons_screen.dart';
import '../ui/gallery.dart';

/// One prayer.
class Prayer {
  const Prayer({
    required this.id,
    required this.text,
    required this.date,
    this.answered = '',
    this.note = '',
    required this.at,
  });

  final String id;
  final String text;

  /// The day it was written, as 2026-12-12.
  final String date;

  /// The day it was answered; empty while waiting.
  final String answered;

  /// How it was answered.
  final String note;

  /// When it was last changed, in milliseconds.
  final int at;

  Map<String, Object?> toJson() => {
    'id': id,
    'text': text,
    'date': date,
    'answered': answered,
    'note': note,
    'at': at,
  };

  static Prayer fromJson(Map<String, Object?> json) => Prayer(
    id: json['id'] as String,
    text: json['text'] as String,
    date: json['date'] is String ? json['date'] as String : '',
    answered: json['answered'] is String ? json['answered'] as String : '',
    note: json['note'] is String ? json['note'] as String : '',
    at: json['at'] as int,
  );

  Prayer changed({String? answered, String? note}) => Prayer(
    id: id,
    text: text,
    date: date,
    answered: answered ?? this.answered,
    note: note ?? this.note,
    at: DateTime.now().millisecondsSinceEpoch,
  );
}

/// The prayers kept in [settings], the latest first.
List<Prayer> prayersIn(Settings settings) =>
    [for (final each in prayersOf(settings)) Prayer.fromJson(each)]
      ..sort((a, b) {
        final byDate = b.date.compareTo(a.date);
        return byDate != 0 ? byDate : b.at.compareTo(a.at);
      });

void savePrayers(Settings settings, List<Prayer> prayers) => settings.prayers =
    prayers.isEmpty ? '' : jsonEncode([for (final p in prayers) p.toJson()]);

/// Turns a line of sermon notes into a prayer in the journal, waiting to be
/// answered, with [note] saying where it came from. Gives back its id.
String prayFor(Settings settings, String text, String note, {DateTime? now}) {
  final when = now ?? DateTime.now();
  String two(int n) => n.toString().padLeft(2, '0');
  final id = newNoteId();
  savePrayers(settings, [
    ...prayersIn(settings),
    Prayer(
      id: id,
      text: text.replaceFirst(RegExp(r'^(#+|-)\s*'), '').trim(),
      date: '${when.year}-${two(when.month)}-${two(when.day)}',
      note: note,
      at: when.millisecondsSinceEpoch,
    ),
  ]);
  return id;
}

/// The journal. Pops with a [Passage] when a verse is opened in the reader.
class PrayerJournalScreen extends StatefulWidget {
  const PrayerJournalScreen({
    super.key,
    required this.repository,
    required this.settings,
  });

  final BibleRepository repository;
  final Settings settings;

  @override
  State<PrayerJournalScreen> createState() => _PrayerJournalScreenState();
}

class _PrayerJournalScreenState extends State<PrayerJournalScreen> {
  final _text = TextEditingController();
  var _answered = false;

  Settings get settings => widget.settings;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _add() {
    final text = _text.text.trim();
    if (text.isEmpty) return;
    savePrayers(settings, [
      ...prayersIn(settings),
      Prayer(
        id: newNoteId(),
        text: text,
        date: todayText(),
        at: DateTime.now().millisecondsSinceEpoch,
      ),
    ]);
    _text.clear();
    FocusScope.of(context).unfocus();
  }

  void _replace(Prayer prayer) => savePrayers(settings, [
    for (final p in prayersIn(settings)) p.id == prayer.id ? prayer : p,
  ]);

  Future<void> _markAnswered(Prayer prayer) async {
    final note = await showDialog<String>(
      context: context,
      builder: (_) => _AnsweredDialog(note: prayer.note),
    );
    if (note != null) {
      _replace(prayer.changed(answered: todayText(), note: note));
    }
  }

  Future<void> _delete(Prayer prayer) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Delete this prayer?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (sure != true) return;
    savePrayers(settings, [
      for (final p in prayersIn(settings))
        if (p.id != prayer.id) p,
    ]);
  }

  Widget _prayer(Prayer prayer) {
    final theme = Theme.of(context);
    final refs = {
      for (final ref in [
        ...findRefs(widget.repository, prayer.text),
        ...findRefs(widget.repository, prayer.note),
      ])
        ref.label: ref,
    }.values;
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              prayer.answered.isEmpty
                  ? prayer.date
                  : '${prayer.date} · answered ${prayer.answered}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              prayer.text,
              style: const TextStyle(
                fontFamily: 'Spectral',
                fontSize: 17,
                height: 1.4,
              ),
            ),
            if (prayer.note.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  prayer.note,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
              ),
            const SizedBox(height: 6),
            for (final ref in refs)
              VerseQuote(repository: widget.repository, ref: ref),
            Wrap(
              spacing: 4,
              children: [
                if (prayer.answered.isEmpty)
                  TextButton(
                    onPressed: () => _markAnswered(prayer),
                    child: const Text('Answered'),
                  )
                else
                  TextButton(
                    onPressed: () => _replace(prayer.changed(answered: '')),
                    child: const Text('Back to waiting'),
                  ),
                TextButton(
                  onPressed: () => _delete(prayer),
                  child: const Text('Delete'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => NoteGate(
    child: GalleryScaffold(
      title: 'Prayer journal',
      plain: true,
      body: ListenableBuilder(
        listenable: settings,
        builder: (context, _) {
          final theme = Theme.of(context);
          final all = prayersIn(settings);
          final waiting = all.where((p) => p.answered.isEmpty).length;
          final shown = [
            for (final p in all)
              if (p.answered.isNotEmpty == _answered) p,
          ];
          return ListView(
            padding: EdgeInsets.only(
              bottom: MediaQuery.paddingOf(context).bottom + 32,
            ),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: Text(
                  'Write down what you are praying for. Type a verse, such as '
                  'Philippians 4:6, and it opens out under the prayer. When a '
                  'prayer is answered, mark the day. Your prayers stay on this '
                  'phone, go into your backup and sync with your other devices '
                  'when sync is on.',
                  style: theme.textTheme.bodyMedium,
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: TextField(
                  controller: _text,
                  minLines: 2,
                  maxLines: 6,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'A prayer',
                    hintText: 'Lord, I ask…',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: ListenableBuilder(
                    listenable: _text,
                    builder: (context, _) => FilledButton(
                      onPressed: _text.text.trim().isEmpty ? null : _add,
                      child: const Text('Add to the journal'),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: Text('Waiting ($waiting)'),
                      selected: !_answered,
                      onSelected: (_) => setState(() => _answered = false),
                    ),
                    ChoiceChip(
                      label: Text('Answered (${all.length - waiting})'),
                      selected: _answered,
                      onSelected: (_) => setState(() => _answered = true),
                    ),
                  ],
                ),
              ),
              for (final prayer in shown) _prayer(prayer),
              if (shown.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(
                    _answered
                        ? 'No answered prayers yet.'
                        : 'Nothing waiting. Add a prayer above.',
                  ),
                ),
            ],
          );
        },
      ),
    ),
  );
}

/// Asks how a prayer was answered; pops with the words, or null.
class _AnsweredDialog extends StatefulWidget {
  const _AnsweredDialog({required this.note});

  final String note;

  @override
  State<_AnsweredDialog> createState() => _AnsweredDialogState();
}

class _AnsweredDialogState extends State<_AnsweredDialog> {
  late final _note = TextEditingController(text: widget.note);

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Answered'),
    content: TextField(
      controller: _note,
      minLines: 2,
      maxLines: 5,
      decoration: const InputDecoration(
        labelText: 'How it was answered',
        border: OutlineInputBorder(),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Cancel'),
      ),
      TextButton(
        onPressed: () => Navigator.of(context).pop(_note.text.trim()),
        child: const Text('Mark answered'),
      ),
    ],
  );
}
