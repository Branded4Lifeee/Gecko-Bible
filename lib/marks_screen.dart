import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'data/bible_repository.dart';
import 'data/user_data.dart';
import 'study/mark_bar.dart';

/// Every highlight, bookmark and note. Pops with the chosen [Passage].
class MarksScreen extends StatelessWidget {
  const MarksScreen({
    super.key,
    required this.repository,
    required this.userData,
  });

  final BibleRepository repository;
  final UserData userData;

  Future<void> _backUp(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: userData.backup()));
    messenger.showSnackBar(
      const SnackBar(
        content: Text('Backup copied. Paste it somewhere safe, such as email.'),
      ),
    );
  }

  Future<void> _restore(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final copied = await Clipboard.getData(Clipboard.kTextPlain);
    String message;
    try {
      message = 'Restored ${userData.restore(copied?.text ?? '')} marks.';
    } on FormatException {
      message = 'Copy a Gecko Bible backup first, then restore.';
    }
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: userData, builder: _page);

  Widget _page(BuildContext context, Widget? _) {
    final marks = userData.all();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Bookmarks and notes'),
        actions: [
          IconButton(
            tooltip: 'Copy a backup',
            icon: const Icon(Icons.upload),
            onPressed: () => _backUp(context),
          ),
          IconButton(
            tooltip: 'Restore from copied backup',
            icon: const Icon(Icons.download),
            onPressed: () => _restore(context),
          ),
        ],
      ),
      body: marks.isEmpty
          ? const Center(child: Text('Tap a verse to mark it.'))
          : ListView.builder(
              itemCount: marks.length,
              itemBuilder: (context, index) {
                final (passage, mark) = marks[index];
                final name = repository.book(passage.book).name;
                final color = mark.highlight;
                return ListTile(
                  leading: Icon(
                    mark.bookmarked
                        ? Icons.bookmark
                        : mark.note.isNotEmpty
                        ? Icons.note
                        : Icons.circle,
                    color: color == null
                        ? null
                        : highlightColors[color].withAlpha(255),
                  ),
                  title: Text('$name ${passage.chapter}:${passage.verse}'),
                  subtitle: Text(
                    mark.note.isEmpty
                        ? repository.verseText(passage)
                        : mark.note,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onTap: () => Navigator.of(context).pop(passage),
                );
              },
            ),
    );
  }
}
