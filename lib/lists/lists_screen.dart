import 'package:flutter/material.dart';

import '../data/bible_repository.dart';
import '../data/study_share.dart';
import '../data/user_data.dart';
import '../settings.dart';
import '../study/share_study.dart';
import '../ui/panels.dart';
import '../plans/plan_builder.dart';
import '../ui/gallery.dart';

/// What an entry of a list is called.
String itemName(BibleRepository repository, ListItem item) {
  final book = repository.book(item.book).name;
  if (item.chapter == 0) return book;
  if (item.verse == 0) return '$book ${item.chapter}';
  return '$book ${item.chapter}:${item.verse}';
}

/// The chapters and verses of a list in order, as they are read aloud. A whole
/// book becomes its chapters.
List<Passage> listPassages(BibleRepository repository, List<ListItem> items) =>
    [
      for (final item in items)
        if (item.chapter == 0)
          for (var c = 1; c <= repository.book(item.book).chapters; c++)
            Passage(item.book, c)
        else
          Passage(item.book, item.chapter, item.verse == 0 ? null : item.verse),
    ];

/// The chapters a plan made from a list reads, each once, in the list's order.
List<Passage> listChapters(BibleRepository repository, List<ListItem> items) {
  final seen = <(int, int)>{};
  return [
    for (final each in listPassages(repository, items))
      if (seen.add((each.book, each.chapter))) Passage(each.book, each.chapter),
  ];
}

/// A list as plain words to send to someone, with verses written out.
String listText(
  BibleRepository repository,
  String name,
  List<ListItem> items,
) => [
  name,
  for (final item in items)
    if (item.verse != 0 && repository.verseText(item.start).isNotEmpty)
      '${itemName(repository, item)}\n${repository.verseText(item.start)}'
    else
      itemName(repository, item),
].join('\n\n');

/// Asks for a name. Null when left empty or put away.
Future<String?> askName(
  BuildContext context,
  String title, {
  String name = '',
}) async {
  final typed = await showDialog<String>(
    context: context,
    builder: (_) => _NameDialog(title: title, name: name),
  );
  final trimmed = typed?.trim() ?? '';
  return trimmed.isEmpty ? null : trimmed;
}

class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.title, required this.name});

  final String title;
  final String name;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final name = TextEditingController(text: widget.name);

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    void save() => Navigator.of(context).pop(name.text);
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: name,
        autofocus: true,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(labelText: 'Name'),
        onSubmitted: (_) => save(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(onPressed: save, child: const Text('Save')),
      ],
    );
  }
}

/// Puts [item] in, or takes it out of, any of the reader's lists.
Future<void> showAddToList(
  BuildContext context,
  UserData userData,
  ListItem item,
  String what,
) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (context) => ListenableBuilder(
    listenable: userData,
    builder: (context, _) {
      final lists = userData.lists();
      return SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text(
                'Add $what to a list',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            for (final list in lists)
              CheckboxListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                title: Text(list.name),
                value: userData.items(list.id).contains(item),
                onChanged: (on) => on!
                    ? userData.addItem(list.id, item)
                    : userData.removeItem(list.id, item),
              ),
            if (lists.isEmpty)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                leading: const Icon(Icons.schedule),
                title: const Text('Read later'),
                onTap: () =>
                    userData.addItem(userData.createList('Read later'), item),
              ),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 24),
              leading: const Icon(Icons.add),
              title: const Text('New list'),
              onTap: () async {
                final name = await askName(context, 'New list');
                if (name != null) {
                  userData.addItem(userData.createList(name), item);
                }
              },
            ),
          ],
        ),
      );
    },
  ),
);

/// The reader's own lists. Pops with a [Passage] to read.
class ListsScreen extends StatelessWidget {
  const ListsScreen({
    super.key,
    required this.repository,
    required this.userData,
    required this.settings,
    this.onListen,
  });

  final BibleRepository repository;
  final UserData userData;
  final Settings settings;

  /// Reads a list aloud; null where nothing can be played.
  final void Function(List<Passage> entries)? onListen;

  Future<void> _show(BuildContext context, int list) async {
    final picked = await Navigator.of(context).push<Passage>(
      MaterialPageRoute(
        builder: (_) => ListScreen(
          repository: repository,
          userData: userData,
          settings: settings,
          list: list,
          onListen: onListen,
        ),
      ),
    );
    if (picked != null && context.mounted) Navigator.of(context).pop(picked);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GalleryScaffold(
      title: 'Reading lists',
      art: heroArt(38),
      body: ListenableBuilder(
        listenable: userData,
        builder: (context, _) {
          final lists = userData.lists();
          return ListView(
            padding: EdgeInsets.fromLTRB(
              16,
              0,
              16,
              MediaQuery.paddingOf(context).bottom + 24,
            ),
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Text(
                  'Keep verses, chapters or whole books together. Add to a '
                  "list from any verse, the reader's menu or the Library.",
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              ),
              if (lists.isNotEmpty) ...[
                Panel(
                  children: [
                    for (final list in lists)
                      ListTile(
                        leading: const Icon(Icons.playlist_play),
                        title: Text(list.name),
                        subtitle: Text(switch (list.count) {
                          0 => 'Empty',
                          1 => '1 passage',
                          final count => '$count passages',
                        }),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _show(context, list.id),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
              ],
              FilledButton.icon(
                icon: const Icon(Icons.add),
                label: const Text('New list'),
                onPressed: () async {
                  final name = await askName(context, 'New list');
                  if (name != null) userData.createList(name);
                },
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                icon: const Icon(Icons.download),
                label: const Text('Open a study someone sent'),
                onPressed: () => showOpenStudy(
                  context,
                  repository: repository,
                  userData: userData,
                  settings: settings,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// One list: reorder it, open or remove an entry, hear it, send it or make a
/// plan of it. Pops with a [Passage] to read.
class ListScreen extends StatelessWidget {
  const ListScreen({
    super.key,
    required this.repository,
    required this.userData,
    required this.settings,
    required this.list,
    this.onListen,
  });

  final BibleRepository repository;
  final UserData userData;
  final Settings settings;
  final int list;
  final void Function(List<Passage> entries)? onListen;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: userData,
      builder: (context, _) {
        final about = userData
            .lists()
            .where((each) => each.id == list)
            .firstOrNull;
        // Just deleted, and on the way out.
        if (about == null) return const SizedBox.shrink();
        final items = userData.items(list);
        return GalleryScaffold(
          plain: true,
          title: about.name,
          actions: [_menu(context, about.name, items)],
          body: items.isEmpty ? _empty(context) : _items(context, items),
        );
      },
    );
  }

  Widget _empty(BuildContext context) => Padding(
    padding: const EdgeInsets.all(32),
    child: Center(
      child: Text(
        'Nothing here yet. Tap a verse and choose Add to a list, or add a '
        "chapter from the reader's menu.",
        textAlign: TextAlign.center,
        style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
    ),
  );

  Widget _menu(BuildContext context, String name, List<ListItem> items) {
    final chapters = listChapters(repository, items);
    final choices = <String, Future<void> Function()>{
      'Rename': () async {
        final next = await askName(context, 'Rename list', name: name);
        if (next != null) userData.renameList(list, next);
      },
      if (items.isNotEmpty)
        'Share': () => showShareStudy(
          context,
          repository: repository,
          study: Study.fromList(name, items),
        ),
      if (chapters.isNotEmpty)
        'Make a plan': () async {
          await Navigator.of(context).push<void>(
            MaterialPageRoute(
              builder: (_) => PlanBuilderScreen(
                repository: repository,
                settings: settings,
                userData: userData,
                list: list,
              ),
            ),
          );
        },
      'Delete list': () async {
        final sure = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text('Delete "$name"?'),
            content: const Text('The verses themselves stay in your Bible.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Keep it'),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('Delete'),
              ),
            ],
          ),
        );
        if (sure != true || !context.mounted) return;
        Navigator.of(context).pop();
        userData.deleteList(list);
      },
    };
    return PopupMenuButton<String>(
      tooltip: 'List options',
      onSelected: (choice) => choices[choice]!(),
      itemBuilder: (_) => [
        for (final choice in choices.keys)
          PopupMenuItem(value: choice, child: Text(choice)),
      ],
    );
  }

  Widget _items(BuildContext context, List<ListItem> items) {
    final scheme = Theme.of(context).colorScheme;
    final listen = onListen;
    return Column(
      children: [
        if (listen != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                icon: const Icon(Icons.play_arrow),
                label: const Text('Listen to the list'),
                onPressed: () => listen(listPassages(repository, items)),
              ),
            ),
          ),
        Expanded(
          child: ReorderableListView.builder(
            buildDefaultDragHandles: false,
            padding: EdgeInsets.fromLTRB(
              16,
              0,
              16,
              MediaQuery.paddingOf(context).bottom + 24,
            ),
            itemCount: items.length,
            onReorderItem: (from, to) {
              final next = List.of(items);
              next.insert(to, next.removeAt(from));
              userData.reorder(list, next);
            },
            itemBuilder: (context, index) {
              final item = items[index];
              final words = item.verse == 0
                  ? (item.chapter == 0 ? 'The whole book' : null)
                  : repository.verseText(item.start);
              return DecoratedBox(
                key: ValueKey('${item.book}.${item.chapter}.${item.verse}'),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: scheme.outlineVariant,
                      width: 0.8,
                    ),
                  ),
                ),
                child: Material(
                  type: MaterialType.transparency,
                  child: ListTile(
                    contentPadding: const EdgeInsets.only(left: 4),
                    title: Text(
                      itemName(repository, item),
                      style: const TextStyle(fontFamily: 'Spectral'),
                    ),
                    subtitle: words == null || words.isEmpty
                        ? null
                        : Text(
                            words,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                    onTap: () => Navigator.of(context).pop(item.start),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Remove ${itemName(repository, item)}',
                          icon: const Icon(Icons.close),
                          onPressed: () => userData.removeItem(list, item),
                        ),
                        ReorderableDragStartListener(
                          index: index,
                          child: const Padding(
                            padding: EdgeInsets.all(12),
                            child: Icon(
                              Icons.drag_handle,
                              semanticLabel: 'Drag to move',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
