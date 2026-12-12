import 'dart:async';

import 'package:flutter/material.dart';

import 'compare/compare_screen.dart';
import 'compare/parallels.dart';
import 'data/bible_repository.dart';
import 'data/meaning.dart';
import 'data/study_repository.dart';
import 'data/user_data.dart';
import 'guide/guide_content.dart';
import 'study/dictionary_screen.dart';
import 'study/name_screen.dart';
import 'ui/panels.dart';
import 'ui/urgent_help.dart';

/// One search for everything: references, books, people and places, feelings,
/// stories told twice, dictionary entries, the reader's notes and verses.
/// Pops with the chosen [Passage]. Nothing typed here is saved or sent.
class SearchScreen extends StatefulWidget {
  const SearchScreen({
    super.key,
    required this.repository,
    this.userData,
    this.meaning = MeaningIndex.shared,
    this.initial,
  });

  final BibleRepository repository;
  final UserData? userData;

  /// Words to search for straight away, as when shared from another app.
  final String? initial;

  /// How the verses closest in meaning are found. Null where they cannot be.
  final Future<MeaningIndex?> Function() meaning;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  static const _limit = 200;
  static const _suggestions = [
    'John 3:16',
    'Bethlehem',
    'anxious',
    'living water',
    'Enoch',
    'baptism',
  ];
  static const _main = ['Old Testament', 'New Testament', 'Apocrypha'];
  static const _scopes = ['All', ..._main, 'Later writings'];

  final field = TextEditingController();
  Timer? pause;
  var query = '';
  var scope = 'All';

  /// Groups the reader asked to see in full.
  final expanded = <String>{};

  Passage? goTo;
  var urgent = false;
  var books = <Book>[];
  var names = <(Name, int)>[];
  var moods = <Feeling>[];
  var stories = <(String, List<String>)>[];
  var entries = <DictionaryEntry>[];
  var notes = <(Passage, Mark)>[];

  /// Verses whose meaning is close to what was typed.
  var nearby = <MeaningHit>[];

  /// Books whose introductions are close in meaning to what was typed.
  var nearbyBooks = <Book>[];
  MeaningDocs? _bookDocs;

  /// People, places and dictionary entries worked out by meaning, the first
  /// time they are needed. The list holds each [Name] or [DictionaryEntry] in
  /// the same order as the paragraphs.
  Future<(MeaningDocs, List<Object>)>? _entryDocs;
  var nearbyEntries = <Object>[];

  /// Null until the verses have been searched for this query.
  List<SearchResult>? verses;
  var total = 0;

  BibleRepository get repository => widget.repository;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial?.trim();
    if (initial != null && initial.isNotEmpty) {
      field.text = initial;
      _look(initial);
      if (query.length >= 3 && goTo == null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          _findVerses();
          _findMeaning();
        });
      }
    }
  }

  @override
  void dispose() {
    pause?.cancel();
    field.dispose();
    super.dispose();
  }

  /// Everything that is quick enough to find while the reader types.
  void _look(String text) {
    query = text.trim();
    final lower = query.toLowerCase();
    final long = query.length >= 3;
    expanded.clear();
    verses = null;
    nearby = [];
    nearbyEntries = [];
    goTo = repository.reference(query);
    urgent = needsUrgentHelp(query);
    moods = matchFeelings(query);
    if (urgent && moods.isEmpty) {
      moods = [feelings.firstWhere((f) => f.name == 'Hopeless')];
    }
    books = query.length < 2
        ? []
        : [
            for (final book in repository.books)
              if (book.name.toLowerCase().contains(lower)) book,
          ];
    names = long ? repository.namesLike(query) : [];
    stories = long
        ? [
            for (final story in parallels)
              if (story.$1.toLowerCase().contains(lower)) story,
          ]
        : [];
    entries = long ? repository.study.dictionary(query, limit: 12) : [];
    notes = query.length < 2
        ? []
        : [
            for (final each in widget.userData?.all() ?? <(Passage, Mark)>[])
              if (each.$2.note.toLowerCase().contains(lower)) each,
          ];
  }

  void _findVerses() {
    if (!mounted) return;
    setState(() {
      final found = repository.find(
        query,
        limit: _limit,
        where: switch (scope) {
          'All' => null,
          'Later writings' => (book) => !_main.contains(book.section),
          _ => (book) => book.section == scope,
        },
      );
      verses = found.results;
      total = found.total;
    });
  }

  /// Finds the verses closest in meaning, which takes a moment the first time
  /// while the file is read. A phrase in quotes is looked for as it is, so is
  /// not looked for by meaning.
  Future<void> _findMeaning() async {
    final asked = query;
    if (asked.length < 3 || goTo != null || asked.contains('"')) return;
    final index = await widget.meaning();
    if (index == null || !mounted || asked != query) return;
    final docs = _bookDocs ??= index.embedAll([
      for (final book in repository.books) '${book.name}. ${book.intro}',
    ]);
    setState(() {
      nearbyBooks = scope != 'All'
          ? const []
          : [
              for (final (row, _) in index.rankDocs(asked, docs, limit: 4))
                if (!books.contains(repository.books[row]))
                  repository.books[row],
            ];
      nearby = index.find(
        asked,
        limit: 12,
        allow: switch (scope) {
          'All' => null,
          _ => {
            for (final book in repository.books)
              if (switch (scope) {
                'Later writings' => !_main.contains(book.section),
                _ => book.section == scope,
              })
                book.id,
          }.contains,
        },
      );
    });
    await _findEntries(index);
  }

  Future<(MeaningDocs, List<Object>)> _embedEntries(MeaningIndex index) async {
    final items = <Object>[
      ...repository.allNames(),
      ...repository.study.dictionary('', limit: 100000),
    ];
    final texts = [
      for (final item in items)
        switch (item) {
          Name(:final name, :final summary) =>
            '${name.replaceAll('_', ' ')}. $summary',
          DictionaryEntry(:final term, :final body) =>
            '$term. ${body.length > 260 ? body.substring(0, 260) : body}',
          _ => '',
        },
    ];
    return (await index.embedAllInSteps(texts), items);
  }

  /// Adds the people, places and dictionary entries closest in meaning to the
  /// words typed, once they have been worked out.
  Future<void> _findEntries(MeaningIndex index) async {
    final asked = query;
    final (docs, items) = await (_entryDocs ??= _embedEntries(index));
    if (!mounted || asked != query || scope != 'All') return;
    setState(() {
      nearbyEntries = [
        for (final (row, _) in index.rankDocs(
          asked,
          docs,
          limit: 6,
          least: 0.5,
        ))
          if (!switch (items[row]) {
            final Name name => names.any((each) => each.$1.id == name.id),
            final DictionaryEntry entry => entries.any(
              (each) => each.term == entry.term && each.source == entry.source,
            ),
            _ => false,
          })
            items[row],
      ].take(4).toList();
    });
  }

  void _typed(String text) {
    pause?.cancel();
    setState(() => _look(text));
    // Searching every verse waits until the typing stops.
    if (query.length >= 3 && goTo == null) {
      pause = Timer(const Duration(milliseconds: 400), () {
        _findVerses();
        _findMeaning();
      });
    }
  }

  void _submitted(String text) {
    pause?.cancel();
    final passage = repository.reference(text);
    if (passage != null) {
      _go(passage);
      return;
    }
    setState(() => _look(text));
    if (query.isNotEmpty) {
      _findVerses();
      _findMeaning();
    }
  }

  void _go(Passage passage) => Navigator.of(context).pop(passage);

  /// Opens a page that may itself return a passage.
  Future<void> _visit(Widget screen) async {
    final picked = await Navigator.of(
      context,
    ).push<Passage>(MaterialPageRoute(builder: (_) => screen));
    if (picked != null && mounted) _go(picked);
  }

  String _reference(Passage passage) =>
      '${repository.book(passage.book).name} ${passage.chapter}'
      '${passage.verse == null ? '' : ':${passage.verse}'}';

  /// A heading and its rows, short until asked for the rest.
  List<Widget> _group(String title, List<Widget> rows, {int shown = 3}) {
    if (rows.isEmpty) return const [];
    final all = expanded.contains(title) || rows.length <= shown + 1;
    return [
      SectionLabel(title),
      Panel(
        children: [
          ...all ? rows : rows.take(shown),
          if (!all)
            TextButton(
              onPressed: () => setState(() => expanded.add(title)),
              child: Text('Show ${rows.length - shown} more'),
            ),
        ],
      ),
    ];
  }

  Widget _row(
    String title,
    String subtitle,
    IconData icon,
    VoidCallback onTap,
  ) => ListTile(
    leading: Icon(icon),
    title: Text(title),
    subtitle: Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis),
    onTap: onTap,
  );

  List<Widget> _quick() => [
    if (urgent) const UrgentHelpCard(),
    if (goTo case final passage?) ...[
      const SizedBox(height: 16),
      Panel(
        children: [
          _row(
            'Go to ${_reference(passage)}',
            repository.verseText(
              Passage(passage.book, passage.chapter, passage.verse ?? 1),
            ),
            Icons.arrow_forward,
            () => _go(passage),
          ),
        ],
      ),
    ],
    if (books.isNotEmpty) ...[
      const SectionLabel('Books'),
      Wrap(
        spacing: 8,
        children: [
          for (final book in books.take(12))
            ActionChip(
              label: Text(book.name),
              onPressed: () => _go(Passage(book.id, 1)),
            ),
        ],
      ),
    ],
    for (final mood in moods)
      ..._group('If you feel ${mood.name.toLowerCase()}', [
        for (final reference in mood.references)
          _row(
            reference,
            repository.verseText(repository.reference(reference)!),
            Icons.favorite_border,
            () => _go(repository.reference(reference)!),
          ),
      ]),
    ..._group('Close in meaning', [
      // A verse that has the words is already listed with the verses.
      for (final hit in nearby.where(
        (hit) => !(verses ?? const <SearchResult>[]).any(
          (found) =>
              found.target.book == hit.passage.book &&
              found.target.chapter == hit.passage.chapter &&
              found.target.verse == hit.passage.verse,
        ),
      ))
        _row(
          _reference(hit.passage),
          repository.verseText(hit.passage),
          Icons.psychology_alt_outlined,
          () => _go(hit.passage),
        ),
    ]),
    if (nearbyBooks.isNotEmpty) ...[
      const SectionLabel('Books close in meaning'),
      Wrap(
        spacing: 8,
        children: [
          for (final book in nearbyBooks)
            ActionChip(
              avatar: const Icon(Icons.menu_book_outlined, size: 18),
              label: Text(book.name),
              onPressed: () => _go(Passage(book.id, 1)),
            ),
        ],
      ),
    ],
    ..._group('Names and entries close in meaning', [
      for (final item in nearbyEntries)
        switch (item) {
          final Name name => _row(
            name.name.replaceAll('_', ' '),
            name.summary,
            switch (name.kind) {
              'Person' => Icons.person_outline,
              'Place' => Icons.place_outlined,
              _ => Icons.label_outline,
            },
            () => _visit(NameScreen(repository: repository, name: name)),
          ),
          final DictionaryEntry entry => _row(
            '${entry.term}  ·  ${entry.source}',
            entry.body,
            Icons.menu_book_outlined,
            () => _visit(DictionaryEntryScreen(entry: entry)),
          ),
          _ => const SizedBox.shrink(),
        },
    ]),
    ..._group('People and places', [
      for (final (name, uses) in names)
        _row(
          name.name,
          '$uses ${uses == 1 ? 'verse' : 'verses'}  ·  ${name.summary}',
          switch (name.kind) {
            'Person' => Icons.person_outline,
            'Place' => Icons.place_outlined,
            _ => Icons.label_outline,
          },
          () => _visit(NameScreen(repository: repository, name: name)),
        ),
    ]),
    ..._group('Told side by side', [
      for (final (title, references) in stories)
        _row(
          title,
          references.join('  ·  '),
          Icons.splitscreen,
          () => _visit(
            CompareScreen(
              repository: repository,
              first: repository.reference(references[0])!,
              second: repository.reference(references[1])!,
              versions: references,
            ),
          ),
        ),
    ]),
    ..._group('Your notes', [
      for (final (passage, mark) in notes)
        _row(
          _reference(passage),
          mark.note,
          Icons.sticky_note_2_outlined,
          () => _go(passage),
        ),
    ]),
    ..._group('Dictionary', shown: 2, [
      for (final entry in entries)
        _row(
          '${entry.term}  ·  ${entry.source}',
          // Some entries repeat their heading as a first line.
          entry.body.replaceFirst(
            RegExp('^${RegExp.escape(entry.term)}\\s*', caseSensitive: false),
            '',
          ),
          Icons.menu_book_outlined,
          () => _visit(DictionaryEntryScreen(entry: entry)),
        ),
    ]),
  ];

  /// The verse text with the searched words picked out, starting close enough
  /// to the first of them to be seen.
  Widget _snippet(String text) {
    final words = [
      for (final match in RegExp(r'[^\s"]+').allMatches(query))
        RegExp.escape(match[0]!),
    ];
    final pattern = RegExp(
      '(?<![A-Za-z])(${words.join('|')})',
      caseSensitive: false,
    );
    final first = pattern.firstMatch(text)?.start ?? 0;
    if (first > 90) {
      text = '…${text.substring(text.indexOf(' ', first - 50) + 1)}';
    }
    final style = TextStyle(
      color: Theme.of(context).colorScheme.primary,
      fontWeight: FontWeight.w700,
    );
    final spans = <TextSpan>[];
    var end = 0;
    for (final match in pattern.allMatches(text)) {
      spans.add(TextSpan(text: text.substring(end, match.start)));
      spans.add(TextSpan(text: match[0], style: style));
      end = match.end;
    }
    spans.add(TextSpan(text: text.substring(end)));
    return Text.rich(
      TextSpan(children: spans),
      maxLines: 3,
      overflow: TextOverflow.ellipsis,
    );
  }

  Widget _verseHeader() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SectionLabel(
        verses == null
            ? 'Verses'
            : total > verses!.length
            ? 'Best ${verses!.length} of $total verses'
            : '$total ${total == 1 ? 'verse' : 'verses'}',
      ),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final each in _scopes)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(each),
                  selected: each == scope,
                  showCheckmark: false,
                  onSelected: (_) {
                    scope = each;
                    _findVerses();
                    _findMeaning();
                  },
                ),
              ),
          ],
        ),
      ),
      if (verses == null)
        Padding(
          padding: const EdgeInsets.all(8),
          child: TextButton(
            onPressed: _findVerses,
            child: const Text('Search the verses'),
          ),
        ),
    ],
  );

  Widget _start() => ListView(
    padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
    children: [
      const SectionLabel('Try'),
      Wrap(
        spacing: 8,
        children: [
          for (final suggestion in _suggestions)
            ActionChip(
              label: Text(suggestion),
              onPressed: () {
                field.text = suggestion;
                _typed(suggestion);
              },
            ),
        ],
      ),
      const SizedBox(height: 20),
      const Text(
        'Type a reference, a name, a word or how you feel. Or say what is on '
        'your mind in your own words, and the verses closest in meaning come '
        'up. Put a phrase in "quotes" to keep it together.',
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final quick = query.isEmpty ? const <Widget>[] : _quick();
    final found = verses ?? const <SearchResult>[];
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: field,
          autofocus: true,
          textInputAction: TextInputAction.search,
          decoration: const InputDecoration(
            hintText: 'Verse, name, word or feeling',
            border: InputBorder.none,
          ),
          onChanged: _typed,
          onSubmitted: _submitted,
        ),
        actions: [
          if (query.isNotEmpty)
            IconButton(
              tooltip: 'Clear',
              icon: const Icon(Icons.close),
              onPressed: () {
                field.clear();
                _typed('');
              },
            ),
        ],
      ),
      body: query.isEmpty
          ? _start()
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
              itemCount: quick.length + 1 + found.length,
              itemBuilder: (context, index) {
                if (index < quick.length) return quick[index];
                if (index == quick.length) return _verseHeader();
                final result = found[index - quick.length - 1];
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  title: Text(result.label),
                  subtitle: _snippet(result.text),
                  onTap: () => _go(result.target),
                );
              },
            ),
    );
  }
}
