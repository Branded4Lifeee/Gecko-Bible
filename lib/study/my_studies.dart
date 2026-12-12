/// Studies of the reader's own: passages in order, each with a note, made from
/// their notes or a theme, shared by a branded4life.net/s/ link, or followed
/// from someone else's link. The same shape as the website's (web/src/lib/
/// studies.ts), so they go along with backups and sync.
library;

import 'dart:convert';
import 'dart:math';

import '../data/bible_repository.dart';
import '../settings.dart';

/// One passage: [book, chapter, verse, end chapter, end verse, note]. Verse 0
/// is a whole chapter.
class StudyStep {
  const StudyStep(
    this.book,
    this.chapter,
    this.verse,
    this.endChapter,
    this.endVerse, [
    this.note = '',
  ]);

  final int book, chapter, verse, endChapter, endVerse;
  final String note;

  StudyStep withNote(String value) =>
      StudyStep(book, chapter, verse, endChapter, endVerse, value);

  List<Object> toJson() => [book, chapter, verse, endChapter, endVerse, note];

  static StudyStep? fromJson(Object? raw) {
    if (raw case [
      final int b,
      final int c,
      final int v,
      final int ec,
      final int ev,
      final String note,
    ]) {
      return StudyStep(b, c, v, ec, ev, note);
    }
    return null;
  }

  /// Such as "John 3:16-18" or "Psalms 23".
  String name(BibleRepository repository) {
    final book = repository.book(this.book).name;
    if (verse == 0) {
      return endChapter == chapter
          ? '$book $chapter'
          : '$book $chapter-$endChapter';
    }
    if (endChapter != chapter) {
      return endVerse == 0
          ? '$book $chapter:$verse-$endChapter'
          : '$book $chapter:$verse-$endChapter:$endVerse';
    }
    return endVerse == verse || endVerse == 0
        ? '$book $chapter:$verse'
        : '$book $chapter:$verse-$endVerse';
  }
}

class MyStudy {
  const MyStudy({
    required this.id,
    required this.title,
    this.intro = '',
    this.steps = const [],
    this.share = '',
    this.from = '',
    this.step = 0,
    required this.at,
  });

  final String id;
  final String title;
  final String intro;
  final List<StudyStep> steps;

  /// The share link this phone made for it, or ''.
  final String share;

  /// The share link it was followed from, or '' for the reader's own.
  final String from;

  /// The step the reader is on.
  final int step;
  final int at;

  bool get followed => from.isNotEmpty;

  MyStudy copyWith({
    String? title,
    String? intro,
    List<StudyStep>? steps,
    String? share,
    int? step,
    int? at,
  }) => MyStudy(
    id: id,
    title: title ?? this.title,
    intro: intro ?? this.intro,
    steps: steps ?? this.steps,
    share: share ?? this.share,
    from: from,
    step: step ?? this.step,
    at: at ?? this.at,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'intro': intro,
    'steps': [for (final s in steps) s.toJson()],
    'share': share,
    'from': from,
    'step': step,
    'at': at,
  };

  static MyStudy? fromJson(Object? raw) {
    if (raw case {
      'id': final String id,
      'title': final String title,
      'steps': final List<Object?> steps,
      'at': final int at,
    }) {
      return MyStudy(
        id: id,
        title: title,
        intro: raw['intro'] is String ? raw['intro'] as String : '',
        steps: [for (final s in steps) ?StudyStep.fromJson(s)],
        share: raw['share'] is String ? raw['share'] as String : '',
        from: raw['from'] is String ? raw['from'] as String : '',
        step: raw['step'] is int ? raw['step'] as int : 0,
        at: at,
      );
    }
    return null;
  }

  static String newId() {
    final r = Random.secure();
    return 's${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}'
        '${r.nextInt(1296).toRadixString(36)}';
  }
}

/// The studies kept in [settings], newest first.
List<MyStudy> studiesOf(Settings settings) {
  final saved = settings.studies;
  if (saved.isEmpty) return const [];
  try {
    final list = jsonDecode(saved);
    if (list is! List) return const [];
    return [for (final e in list) ?MyStudy.fromJson(e)]
      ..sort((a, b) => b.at.compareTo(a.at));
  } on FormatException {
    return const [];
  }
}

/// The studies as the backup and the website keep them.
List<Map<String, Object?>> studiesData(Settings settings) => [
  for (final s in studiesOf(settings)) s.toJson(),
];

void saveStudies(Settings settings, List<MyStudy> list) =>
    settings.studies = jsonEncode([for (final s in list) s.toJson()]);

/// Keeps [study], changed now.
MyStudy putStudy(Settings settings, MyStudy study, {bool touch = true}) {
  final next = touch
      ? study.copyWith(at: DateTime.now().millisecondsSinceEpoch)
      : study;
  saveStudies(settings, [
    for (final s in studiesOf(settings))
      if (s.id != study.id) s,
    next,
  ]);
  return next;
}

void dropStudy(Settings settings, String id) => saveStudies(settings, [
  for (final s in studiesOf(settings))
    if (s.id != id) s,
]);

/// Adds [theirs] (from a backup) to what is kept: new studies are added, and
/// the same study keeps the copy changed last.
void mergeStudies(Settings settings, Object? theirs) {
  if (theirs is! List) return;
  final mine = {for (final s in studiesOf(settings)) s.id: s};
  for (final e in theirs) {
    final s = MyStudy.fromJson(e);
    if (s == null) continue;
    final have = mine[s.id];
    if (have == null || s.at > have.at) mine[s.id] = s;
  }
  saveStudies(settings, mine.values.toList());
}

/// The reader's notes (in one folder, or all when null), in Bible order.
List<StudyStep> stepsFromNotes(
  BibleRepository repository,
  Iterable<({int book, int chapter, int verse, String note, String folder})>
  notes,
  String? folder,
) {
  final rank = {for (final (i, b) in repository.books.indexed) b.id: i};
  final out = [
    for (final n in notes)
      if (n.note.trim().isNotEmpty && (folder == null || n.folder == folder))
        StudyStep(n.book, n.chapter, n.verse, n.chapter, n.verse, n.note),
  ];
  out.sort((a, b) {
    final x = (rank[a.book] ?? 1 << 20).compareTo(rank[b.book] ?? 1 << 20);
    if (x != 0) return x;
    final c = a.chapter.compareTo(b.chapter);
    return c != 0 ? c : a.verse.compareTo(b.verse);
  });
  return out;
}

// Sharing ----------------------------------------------------------------------

/// The body of a "study" share: books go by their codes, as on the website.
Map<String, Object?> studyBody(BibleRepository repository, MyStudy s) => {
  'v': 1,
  'intro': s.intro,
  'steps': [
    for (final x in s.steps)
      [
        repository.book(x.book).code,
        x.chapter,
        x.verse,
        x.endChapter,
        x.endVerse,
        x.note,
      ],
  ],
};

/// The intro and steps of a shared study, leaving out books this version lacks.
({String intro, List<StudyStep> steps}) readStudyBody(
  BibleRepository repository,
  Object? body,
) {
  if (body case {'v': 1, 'steps': final List<Object?> steps}) {
    final byCode = {for (final b in repository.books) b.code: b};
    final out = <StudyStep>[];
    for (final x in steps.take(2000)) {
      if (x case [
        final String code,
        final int c,
        final int v,
        final int ec,
        final int ev,
        final String note,
      ]) {
        final book = byCode[code];
        if (book == null || c < 1 || c > book.chapters || v < 0 || ev < 0) {
          continue;
        }
        out.add(
          StudyStep(book.id, c, v, max(c, min(ec, book.chapters)), ev, note),
        );
      }
    }
    return (
      intro: body['intro'] is String ? body['intro'] as String : '',
      steps: out,
    );
  }
  throw const FormatException('This study could not be read.');
}
