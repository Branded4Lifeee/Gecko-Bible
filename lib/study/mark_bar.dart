import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/bible_repository.dart';
import '../data/user_data.dart';
import '../device/device.dart';
import '../lists/lists_screen.dart';
import 'verse_picture.dart';

/// Highlight colours, translucent so text stays readable in every theme.
const highlightColors = [
  Color(0x66FFD600),
  Color(0x6666BB6A),
  Color(0x6642A5F5),
  Color(0x66EC407A),
];
const _colorNames = ['Yellow', 'Green', 'Blue', 'Pink'];

/// Highlight, bookmark and note controls for one verse.
class MarkBar extends StatelessWidget {
  const MarkBar({
    super.key,
    required this.userData,
    required this.passage,
    required this.quote,
    this.original,
    this.language,
  });

  final UserData userData;
  final Passage passage;

  /// The verse in Hebrew, Aramaic or Greek, drawn on its picture.
  final String? original;
  final OriginalLanguage? language;

  /// The verse with its reference, as copied or shared.
  final String quote;

  @override
  Widget build(BuildContext context) {
    final device = DeviceScope.of(context);
    return ListenableBuilder(
      listenable: userData,
      builder: (context, _) {
        final mark = userData.mark(passage);
        void save({
          int? highlight,
          bool? bookmarked,
          String? note,
          String? folder,
        }) => userData.save(
          passage,
          Mark(
            highlight: highlight == null
                ? mark.highlight
                // Choosing the current colour again removes it.
                : (highlight == mark.highlight ? null : highlight),
            bookmarked: bookmarked ?? mark.bookmarked,
            note: note ?? mark.note,
            folder: folder ?? mark.folder,
          ),
        );
        // Scales down rather than overflowing on narrow phones.
        Widget row(List<Widget> buttons) => FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(mainAxisSize: MainAxisSize.min, children: buttons),
        );
        return Column(
          children: [
            row([
              for (var index = 0; index < highlightColors.length; index++)
                IconButton(
                  tooltip: '${_colorNames[index]} highlight',
                  icon: Icon(
                    mark.highlight == index ? Icons.check_circle : Icons.circle,
                    color: highlightColors[index].withAlpha(255),
                  ),
                  onPressed: () => save(highlight: index),
                ),
              IconButton(
                tooltip: mark.bookmarked ? 'Remove bookmark' : 'Bookmark',
                icon: Icon(
                  mark.bookmarked ? Icons.bookmark : Icons.bookmark_border,
                ),
                onPressed: () => save(bookmarked: !mark.bookmarked),
              ),
              IconButton(
                tooltip: 'Note',
                icon: Icon(
                  mark.note.isEmpty ? Icons.note_add_outlined : Icons.note,
                ),
                onPressed: () async {
                  final written = await showDialog<(String, String)>(
                    context: context,
                    builder: (_) => _NoteDialog(
                      note: mark.note,
                      folder: mark.folder,
                      folders: userData.folders(),
                    ),
                  );
                  if (written case (final note, final folder)) {
                    save(note: note.trim(), folder: folder.trim());
                  }
                },
              ),
            ]),
            row([
              IconButton(
                tooltip: 'Add to a list',
                icon: const Icon(Icons.playlist_add),
                onPressed: () => showAddToList(
                  context,
                  userData,
                  ListItem(passage.book, passage.chapter, passage.verse!),
                  quote.split('\n— ').last,
                ),
              ),
              IconButton(
                tooltip: userData.isLearning(passage)
                    ? 'Stop learning this verse'
                    : 'Learn by heart',
                icon: Icon(
                  userData.isLearning(passage)
                      ? Icons.psychology
                      : Icons.psychology_outlined,
                ),
                onPressed: () => userData.isLearning(passage)
                    ? userData.forget(passage)
                    : userData.learn(passage),
              ),
              IconButton(
                tooltip: 'Reflect on this verse',
                icon: const Icon(Icons.lightbulb_outline),
                onPressed: () async {
                  final written = await showDialog<String>(
                    context: context,
                    builder: (_) => const _ReflectDialog(),
                  );
                  if (written != null && written.isNotEmpty) {
                    final kept = mark.note.trim();
                    save(note: kept.isEmpty ? written : '$kept\n\n$written');
                  }
                },
              ),
              IconButton(
                tooltip: 'Copy verse',
                icon: const Icon(Icons.copy),
                onPressed: () => Clipboard.setData(ClipboardData(text: quote)),
              ),
              if (device != null) ...[
                IconButton(
                  tooltip: 'Share verse',
                  icon: const Icon(Icons.share),
                  onPressed: () => device.share(quote),
                ),
                IconButton(
                  tooltip: 'Share as a picture',
                  icon: const Icon(Icons.image_outlined),
                  onPressed: () {
                    final [verse, reference] = quote.split('\n— ');
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => VersePictureScreen(
                          verse: verse,
                          reference: reference,
                          original: original,
                          language: language,
                          device: device,
                        ),
                      ),
                    );
                  },
                ),
              ],
            ]),
          ],
        );
      },
    );
  }
}

/// Three questions to think a verse through. What is written is returned as
/// text to add to the verse's note, headed by the date.
class _ReflectDialog extends StatefulWidget {
  const _ReflectDialog();

  @override
  State<_ReflectDialog> createState() => _ReflectDialogState();
}

class _ReflectDialogState extends State<_ReflectDialog> {
  static const questions = [
    'What does this say about God?',
    'What does it say about people?',
    'What will I do about it?',
  ];
  final answers = [for (final _ in questions) TextEditingController()];

  @override
  void dispose() {
    for (final answer in answers) {
      answer.dispose();
    }
    super.dispose();
  }

  String get _text {
    final now = DateTime.now();
    final date =
        '${now.year}-${'${now.month}'.padLeft(2, '0')}-'
        '${'${now.day}'.padLeft(2, '0')}';
    final lines = [
      for (final (index, question) in questions.indexed)
        if (answers[index].text.trim().isNotEmpty)
          '$question ${answers[index].text.trim()}',
    ];
    return lines.isEmpty ? '' : 'Reflection, $date\n${lines.join('\n')}';
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Reflect'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (index, question) in questions.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: TextField(
                  controller: answers[index],
                  minLines: 1,
                  maxLines: 4,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(labelText: question),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _text),
          child: const Text('Add to my note'),
        ),
      ],
    );
  }
}

class _NoteDialog extends StatefulWidget {
  const _NoteDialog({
    required this.note,
    required this.folder,
    required this.folders,
  });

  final String note;
  final String folder;

  /// The folders already in use, offered to choose from.
  final List<String> folders;

  @override
  State<_NoteDialog> createState() => _NoteDialogState();
}

class _NoteDialogState extends State<_NoteDialog> {
  late final note = TextEditingController(text: widget.note);
  late final folder = TextEditingController(text: widget.folder);

  @override
  void dispose() {
    note.dispose();
    folder.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Note'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: note,
              autofocus: true,
              minLines: 3,
              maxLines: 8,
            ),
            const SizedBox(height: 8),
            TextField(
              controller: folder,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Folder (optional)'),
              onChanged: (_) => setState(() {}),
            ),
            if (widget.folders.isNotEmpty)
              Wrap(
                spacing: 6,
                children: [
                  for (final each in widget.folders)
                    ChoiceChip(
                      label: Text(each),
                      selected: folder.text == each,
                      onSelected: (chosen) =>
                          setState(() => folder.text = chosen ? each : ''),
                    ),
                ],
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop((note.text, folder.text)),
          child: const Text('Save'),
        ),
      ],
    );
  }
}
