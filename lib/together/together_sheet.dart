/// Reading with a friend: start a room or join one by code, see who is in it.
/// The same as the website's TogetherSheet.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/bible_repository.dart';
import '../i18n/i18n.dart';
import '../settings.dart';
import '../share/share_links.dart';
import 'together.dart';

/// Links made for each room and chapter, so a second send is instant.
final _links = <String, String>{};

/// A branded4life.net/s/ link that holds only the chapter; the code rides
/// after the #, so it never reaches the server.
Future<String> togetherLink(Settings settings, Passage at) async {
  final key = '${together.code}|${at.book}|${at.chapter}';
  var made = _links[key];
  if (made == null) {
    try {
      made = shareLink(
        await makeShare(settings, 'friend', t('Read with me'), {
          'book': at.book,
          'chapter': at.chapter,
        }),
      );
      _links[key] = made;
    } on Object {
      return 'https://branded4life.net/StudyBible/#with=${together.code}';
    }
  }
  return '$made#with=${together.code}';
}

Future<void> showTogether(
  BuildContext context, {
  required BibleRepository repository,
  required Settings settings,
  required Passage at,
  required ValueChanged<Passage> onGo,
}) {
  if (together.name.isEmpty) together.name = settings.togetherName;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => TogetherSheet(
      repository: repository,
      settings: settings,
      at: at,
      onGo: onGo,
    ),
  );
}

class TogetherSheet extends StatefulWidget {
  const TogetherSheet({
    super.key,
    required this.repository,
    required this.settings,
    required this.at,
    required this.onGo,
  });

  final BibleRepository repository;
  final Settings settings;
  final Passage at;
  final ValueChanged<Passage> onGo;

  @override
  State<TogetherSheet> createState() => _TogetherSheetState();
}

class _TogetherSheetState extends State<TogetherSheet> {
  late final name = TextEditingController(text: together.name);
  final typed = TextEditingController();
  String problem = '';

  @override
  void dispose() {
    name.dispose();
    typed.dispose();
    super.dispose();
  }

  void _keepName() {
    together.setName(name.text);
    widget.settings.togetherName = together.name;
  }

  Future<void> _start() async {
    setState(() => problem = '');
    _keepName();
    await together.start();
    // Made ahead, so Send the link is quick.
    if (mounted) await togetherLink(widget.settings, widget.at);
  }

  Future<void> _join() async {
    setState(() => problem = '');
    _keepName();
    try {
      await together.join(typed.text);
      typed.clear();
    } on RoomCodeException catch (e) {
      setState(() => problem = e.message);
    } on Object {
      setState(
        () =>
            problem = t('Could not join. Check the connection and try again.'),
      );
    }
  }

  Future<void> _copy(String text, String said) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(said)));
    }
  }

  String _where(int book, int chapter) =>
      '${widget.repository.book(book).name} $chapter';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final quiet = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return ListenableBuilder(
      listenable: together,
      builder: (context, _) {
        final status = switch (together.status) {
          RoomStatus.joining => t('Joining…'),
          RoomStatus.lost => t('Connection lost. Trying again…'),
          RoomStatus.full => t('This room is full (8 people).'),
          RoomStatus.missing => t(
            'Could not join. Check the connection and try again.',
          ),
          _ =>
            together.friends.isEmpty
                ? t(
                    'Waiting for your friend. Send them the link, or read out the code.',
                  )
                : '',
        };
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              0,
              20,
              16 + MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    t('Read with a friend'),
                    style: theme.textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  if (!together.inRoom) ...[
                    Text(
                      t(
                        'Open the same chapter together and see each other’s highlights as you make them. No accounts. What you send is locked with the code, so only those with it can read it, and nothing is kept once you leave.',
                      ),
                      style: quiet,
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: name,
                      maxLength: 30,
                      decoration: InputDecoration(
                        labelText: t('Your name (shown to your friend)'),
                        hintText: t('Optional'),
                      ),
                    ),
                    FilledButton(
                      onPressed: _start,
                      child: Text(t('Start reading together')),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      t('Or join with a code'),
                      style: theme.textTheme.titleSmall,
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: typed,
                            textCapitalization: TextCapitalization.characters,
                            decoration: InputDecoration(
                              hintText: t('Reading code'),
                            ),
                            onSubmitted: (_) => _join(),
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton(
                          onPressed: _join,
                          child: Text(t('Join')),
                        ),
                      ],
                    ),
                  ] else ...[
                    Text(t('Reading code'), style: quiet),
                    SelectableText(
                      together.code,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        letterSpacing: 2,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: [
                        FilledButton.icon(
                          icon: const Icon(Icons.link),
                          onPressed: () async {
                            final link = await togetherLink(
                              widget.settings,
                              widget.at,
                            );
                            await _copy(link, t('Link copied'));
                          },
                          label: Text(t('Send the link')),
                        ),
                        OutlinedButton(
                          onPressed: () => _copy(together.code, t('Copied')),
                          child: Text(t('Copy the code')),
                        ),
                      ],
                    ),
                    if (status.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(status, style: quiet),
                      ),
                    for (final (i, f) in together.friends.indexed)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(child: Text(f.initial)),
                        title: Text(
                          f.name.isEmpty
                              ? fill(t('Friend {n}'), {'n': i + 1})
                              : f.name,
                        ),
                        subtitle: Text(
                          _where(f.presence.book, f.presence.chapter),
                        ),
                        trailing:
                            f.presence.book == widget.at.book &&
                                f.presence.chapter == widget.at.chapter
                            ? Text(t('Same chapter'))
                            : TextButton(
                                onPressed: () {
                                  Navigator.of(context).pop();
                                  widget.onGo(
                                    Passage(
                                      f.presence.book,
                                      f.presence.chapter,
                                      f.presence.verse == 0
                                          ? null
                                          : f.presence.verse,
                                    ),
                                  );
                                },
                                child: Text(t('Go there')),
                              ),
                      ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(t('Turn the page when a friend does')),
                      value: together.follow,
                      onChanged: (v) => setState(() => together.follow = v),
                    ),
                    Text(
                      t(
                        'Only highlights in the chapter you are on are shared, with your name and where you are reading. Notes stay on your device.',
                      ),
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: () {
                        together.leave();
                        Navigator.of(context).pop();
                      },
                      child: Text(t('Stop reading together')),
                    ),
                  ],
                  if (problem.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        problem,
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
