import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/bible_repository.dart';
import '../data/user_data.dart';
import '../device/device.dart';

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
  });

  final UserData userData;
  final Passage passage;

  /// The verse with its reference, as copied or shared.
  final String quote;

  @override
  Widget build(BuildContext context) {
    final device = DeviceScope.of(context);
    return ListenableBuilder(
      listenable: userData,
      builder: (context, _) {
        final mark = userData.mark(passage);
        void save({int? highlight, bool? bookmarked, String? note}) =>
            userData.save(
              passage,
              Mark(
                highlight: highlight == null
                    ? mark.highlight
                    // Choosing the current colour again removes it.
                    : (highlight == mark.highlight ? null : highlight),
                bookmarked: bookmarked ?? mark.bookmarked,
                note: note ?? mark.note,
              ),
            );
        // Scales down rather than overflowing on narrow phones.
        return FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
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
                  final note = await showDialog<String>(
                    context: context,
                    builder: (_) => _NoteDialog(initial: mark.note),
                  );
                  if (note != null) save(note: note.trim());
                },
              ),
              IconButton(
                tooltip: 'Copy verse',
                icon: const Icon(Icons.copy),
                onPressed: () => Clipboard.setData(ClipboardData(text: quote)),
              ),
              if (device != null)
                IconButton(
                  tooltip: 'Share verse',
                  icon: const Icon(Icons.share),
                  onPressed: () => device.share(quote),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _NoteDialog extends StatefulWidget {
  const _NoteDialog({required this.initial});

  final String initial;

  @override
  State<_NoteDialog> createState() => _NoteDialogState();
}

class _NoteDialogState extends State<_NoteDialog> {
  late final controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Note'),
      content: TextField(
        controller: controller,
        autofocus: true,
        minLines: 3,
        maxLines: 8,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(controller.text),
          child: const Text('Save'),
        ),
      ],
    );
  }
}
