import 'dart:convert';
import 'dart:io';

import '../settings.dart';
import 'bible_repository.dart';
import 'reading_plan.dart';
import 'user_data.dart';

/// What a shared study holds: a reading list, a folder of notes or a reading
/// plan.
enum StudyKind { list, notes, plan }

/// One place in a study, with the reader's note and highlight if it has any.
/// A [chapter] of 0 is a whole book and a [verse] of 0 a whole chapter.
class StudyEntry {
  const StudyEntry(
    this.book,
    this.chapter,
    this.verse, {
    this.note = '',
    this.highlight,
  });

  final int book;
  final int chapter;
  final int verse;
  final String note;

  /// Index into the highlight colours, or null.
  final int? highlight;

  Passage get start =>
      Passage(book, chapter == 0 ? 1 : chapter, verse == 0 ? null : verse);
}

/// Something one reader sends to another.
class Study {
  const Study(
    this.kind,
    this.title,
    this.entries, {
    this.days = 0,
    this.planKey,
  });

  final StudyKind kind;
  final String title;
  final List<StudyEntry> entries;

  /// For a plan, how many days it takes, and the key of the ready-made plan it
  /// was shared from, if any.
  final int days;
  final String? planKey;

  /// A reading plan: its chapters in order, and how many days they take.
  factory Study.fromPlan(ReadingPlan plan, List<Passage> chapters) => Study(
    StudyKind.plan,
    plan.title,
    [for (final each in chapters) StudyEntry(each.book, each.chapter, 0)],
    days: plan.days,
    planKey: plan.isOwn ? null : plan.key,
  );

  /// A study of a reading list.
  factory Study.fromList(String title, List<ListItem> items) => Study(
    StudyKind.list,
    title,
    [for (final item in items) StudyEntry(item.book, item.chapter, item.verse)],
  );

  /// A study of notes and highlights. Verses with neither are left out.
  factory Study.fromMarks(String title, List<(Passage, Mark)> marks) =>
      Study(StudyKind.notes, title, [
        for (final (passage, mark) in marks)
          if (mark.note.isNotEmpty || mark.highlight != null)
            StudyEntry(
              passage.book,
              passage.chapter,
              passage.verse ?? 0,
              note: mark.note,
              highlight: mark.highlight,
            ),
      ]);
}

/// What opening a study brought in.
typedef StudyAdded = ({int added, int kept, String where});

/// The words that start a study code.
const studyCodeStart = 'gecko-study:';

const _mostEntries = 5000;
const _longestTitle = 120;
const _longestNote = 20000;

/// The study as a small readable file.
String studyFile(BibleRepository repository, Study study) {
  return jsonEncode({
    'geckoStudy': 1,
    'kind': study.kind.name,
    'title': study.title,
    if (study.kind == StudyKind.plan)
      'plan': {
        'days': study.days,
        if (study.planKey != null) 'key': study.planKey,
      },
    'entries': [
      for (final entry in study.entries)
        [
          repository.book(entry.book).code,
          entry.chapter,
          entry.verse,
          if (entry.note.isNotEmpty || entry.highlight != null) entry.note,
          if (entry.highlight != null) entry.highlight,
        ],
    ],
  });
}

/// The study as one line of letters that survives being sent in a message.
String studyCode(BibleRepository repository, Study study) =>
    studyCodeStart +
    base64Url.encode(gzip.encode(utf8.encode(studyFile(repository, study))));

/// A name that is safe to use for a file.
String studyFileName(String title) {
  final slug = title
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
  return 'gecko-study-${slug.isEmpty ? 'notes' : slug}';
}

/// The study as plain words to send to anyone, with verses written out.
String studyText(BibleRepository repository, Study study) {
  final parts = <String>[study.title];
  if (study.kind == StudyKind.plan) {
    final days = ReadingPlan.own('share', study.title, [
      for (final each in study.entries) Passage(each.book, each.chapter),
    ], study.days).schedule(repository.books, repository.chapterLengths);
    return [
      study.title,
      for (final (index, day) in days.indexed)
        'Day ${index + 1}: ${day.map((each) => '${repository.book(each.book).name} ${each.chapter}').join(', ')}',
      'Open it in the Branded 4 Life Study Bible: Plans, Open a plan someone sent.',
    ].join('\n');
  }
  for (final entry in study.entries) {
    final name = studyEntryName(repository, entry);
    final words = entry.verse != 0 ? repository.verseText(entry.start) : '';
    parts.add(
      [
        name,
        if (words.isNotEmpty) words,
        if (entry.note.isNotEmpty) 'Note: ${entry.note}',
      ].join('\n'),
    );
  }
  return parts.join('\n\n');
}

/// What a place in a study is called.
String studyEntryName(BibleRepository repository, StudyEntry entry) {
  final book = repository.book(entry.book).name;
  if (entry.chapter == 0) return book;
  if (entry.verse == 0) return '$book ${entry.chapter}';
  return '$book ${entry.chapter}:${entry.verse}';
}

/// Reads a study from a file or a code, even one pasted in the middle of a
/// message. Places in books this version does not have are counted in
/// [skipped]. Throws [FormatException] if the text holds no study.
({Study study, int skipped}) readStudy(
  BibleRepository repository,
  String text,
) {
  Never notStudy() => throw const FormatException('Not a study');
  var json = text.trim();
  final start = json.indexOf(studyCodeStart);
  if (start >= 0) {
    final code = RegExp(
      '[A-Za-z0-9_=-]+',
    ).firstMatch(json.substring(start + studyCodeStart.length));
    if (code == null) notStudy();
    try {
      json = utf8.decode(gzip.decode(base64Url.decode(code.group(0)!)));
    } on FormatException {
      notStudy();
    } on ArgumentError {
      notStudy();
    } on FileSystemException {
      notStudy();
    }
  } else if (!json.startsWith('{')) {
    // A file sent inside other words.
    final open = json.indexOf('{"geckoStudy"');
    final close = json.lastIndexOf('}');
    if (open < 0 || close < open) notStudy();
    json = json.substring(open, close + 1);
  }
  final Object? data;
  try {
    data = jsonDecode(json);
  } on FormatException {
    notStudy();
  }
  if (data is! Map || data['geckoStudy'] != 1) notStudy();
  final kind = StudyKind.values.asNameMap()[data['kind']];
  final title = data['title'];
  final raw = data['entries'];
  if (kind == null || title is! String || raw is! List) notStudy();
  if (raw.length > _mostEntries) {
    throw const FormatException('Too large to be a study');
  }
  final ids = {for (final book in repository.books) book.code: book};
  final entries = <StudyEntry>[];
  var skipped = 0;
  for (final each in raw) {
    if (each case [
      String code,
      int chapter,
      int verse,
      ...final rest,
    ] when chapter >= 0 && verse >= 0 && rest.length <= 2) {
      final note = rest.isNotEmpty ? rest[0] : '';
      final highlight = rest.length == 2 ? rest[1] : null;
      if (note is! String ||
          note.length > _longestNote ||
          (highlight != null &&
              (highlight is! int || highlight < 0 || highlight > 3))) {
        notStudy();
      }
      final book = ids[code];
      // A newer version may have books this one lacks, or a longer book.
      if (book == null ||
          chapter > book.chapters ||
          (kind != StudyKind.list && chapter == 0)) {
        skipped++;
        continue;
      }
      entries.add(
        StudyEntry(
          book.id,
          chapter,
          chapter == 0 ? 0 : verse,
          note: note,
          highlight: highlight as int?,
        ),
      );
    } else {
      notStudy();
    }
  }
  var days = 0;
  String? planKey;
  if (kind == StudyKind.plan) {
    final plan = data['plan'];
    if (plan is! Map || plan['days'] is! int || entries.isEmpty) notStudy();
    days = (plan['days'] as int).clamp(1, entries.length);
    final key = plan['key'];
    if (key is String && key.length <= 40) planKey = key;
  }
  final name = title.trim();
  return (
    study: Study(
      kind,
      name.isEmpty
          ? 'A shared study'
          : name.length > _longestTitle
          ? name.substring(0, _longestTitle)
          : name,
      entries,
      days: days,
      planKey: planKey,
    ),
    skipped: skipped,
  );
}

/// Adds a plan to the reader's plans and starts following it. A ready-made plan
/// this version has is followed as it is; any other becomes one of the reader's
/// own, unless they already have one just like it.
StudyAdded addPlan(Settings settings, Study study) {
  final known = settings.plans
      .where((each) => !each.isOwn && each.key == study.planKey)
      .firstOrNull;
  if (known != null) {
    final had = settings.follows(known.key);
    settings.activePlan = known.key;
    return (added: had ? 0 : 1, kept: had ? 1 : 0, where: known.title);
  }
  final chapters = [
    for (final each in study.entries) Passage(each.book, each.chapter),
  ];
  bool same(ReadingPlan plan) =>
      plan.title == study.title &&
      plan.days == study.days &&
      plan.chapters!.length == chapters.length &&
      [
        for (final (i, each) in plan.chapters!.indexed)
          each.book == chapters[i].book && each.chapter == chapters[i].chapter,
      ].every((match) => match);
  final copy = settings.ownPlans.where(same).firstOrNull;
  if (copy != null) {
    settings.activePlan = copy.key;
    return (added: 0, kept: 1, where: copy.title);
  }
  final key = 'own.${DateTime.now().microsecondsSinceEpoch}';
  settings.saveOwnPlan(ReadingPlan.own(key, study.title, chapters, study.days));
  settings.activePlan = key;
  return (added: 1, kept: 0, where: study.title);
}

/// Adds a study to what the reader has. A list joins the list of the same name
/// or becomes a new one. Notes go in a folder of the study's name; verses where
/// the reader already wrote something are left alone and counted as kept.
StudyAdded addStudy(UserData userData, Study study) {
  switch (study.kind) {
    case StudyKind.list:
      final existing = userData
          .lists()
          .where((each) => each.name == study.title)
          .firstOrNull;
      final id = existing?.id ?? userData.createList(study.title);
      final before = userData.items(id).length;
      for (final entry in study.entries) {
        userData.addItem(id, ListItem(entry.book, entry.chapter, entry.verse));
      }
      final added = userData.items(id).length - before;
      return (
        added: added,
        kept: study.entries.length - added,
        where: study.title,
      );
    case StudyKind.notes:
      var added = 0;
      var kept = 0;
      for (final entry in study.entries) {
        final passage = Passage(entry.book, entry.chapter, entry.verse);
        final mark = userData.mark(passage);
        // What the reader wrote is theirs; only an empty verse takes a note.
        if (mark.note.isNotEmpty && mark.note != entry.note) {
          kept++;
          continue;
        }
        userData.save(
          passage,
          Mark(
            highlight: mark.highlight ?? entry.highlight,
            bookmarked: mark.bookmarked,
            note: entry.note.isEmpty ? mark.note : entry.note,
            folder: mark.folder.isEmpty ? study.title : mark.folder,
          ),
        );
        added++;
      }
      return (added: added, kept: kept, where: study.title);
    case StudyKind.plan:
      throw ArgumentError('A plan is added with addPlan');
  }
}
