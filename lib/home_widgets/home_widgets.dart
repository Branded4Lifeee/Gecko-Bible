import 'dart:convert';

import 'package:flutter/services.dart';

import '../data/bible_repository.dart';
import '../plans_screen.dart';
import '../settings.dart';
import 'daily_verses.dart';

/// What a tap on a home screen widget asks the app to show.
enum WidgetOpen { passage, resume, today }

class WidgetTarget {
  const WidgetTarget(this.open, [this.passage]);

  final WidgetOpen open;

  /// Set when [open] is [WidgetOpen.passage].
  final Passage? passage;

  /// Reads what Android passes on, or null if it makes no sense.
  static WidgetTarget? read(Object? from, BibleRepository repository) {
    if (from is! Map) return null;
    final open = WidgetOpen.values.asNameMap()[from['open']];
    if (open == null) return null;
    if (open != WidgetOpen.passage) return WidgetTarget(open);
    final id = from['book'];
    final chapter = from['chapter'];
    final verse = from['verse'];
    final book = repository.books.where((book) => book.id == id).firstOrNull;
    if (book == null || chapter is! int) return null;
    if (chapter < 1 || chapter > book.chapters) return null;
    return WidgetTarget(
      open,
      Passage(book.id, chapter, verse is int && verse > 0 ? verse : null),
    );
  }
}

/// A verse as it reads on its own: marks for quotations that open or close in
/// a neighbouring verse are dropped, and a mid-sentence start is shown as one.
String standAlone(String text) {
  final letter = RegExp(r'\p{L}', unicode: true);
  bool inWord(int i) =>
      i > 0 &&
      i + 1 < text.length &&
      letter.hasMatch(text[i - 1]) &&
      letter.hasMatch(text[i + 1]);
  final unmatched = <int>{};
  for (final (open, close) in const [('“', '”'), ('‘', '’')]) {
    final waiting = <int>[];
    for (var i = 0; i < text.length; i++) {
      if (text[i] == open) {
        waiting.add(i);
      } else if (text[i] == close) {
        // An apostrophe, not the end of a quotation.
        if (close == '’' && inWord(i)) continue;
        waiting.isEmpty ? unmatched.add(i) : waiting.removeLast();
      }
    }
    unmatched.addAll(waiting);
  }
  final kept = [
    for (var i = 0; i < text.length; i++)
      if (!unmatched.contains(i)) text[i],
  ].join().trim();
  return kept.startsWith(RegExp('[a-z]')) ? '…$kept' : kept;
}

/// The verses of the day, in the order the days take them.
List<Map<String, Object>> verseCards(BibleRepository repository) {
  final cards = <Map<String, Object>>[];
  for (final reference in dailyVerses) {
    final range = reference.split('-');
    final first = repository.reference(range.first);
    final start = first?.verse;
    if (first == null || start == null) continue;
    final end = range.length > 1 ? int.parse(range[1]) : start;
    final text = [
      for (var verse = start; verse <= end; verse++)
        repository.verseText(Passage(first.book, first.chapter, verse)),
    ].join(' ').trim();
    if (text.isEmpty) continue;
    cards.add({
      'ref': reference.replaceAll('-', '–'),
      'text': standAlone(text),
      'book': first.book,
      'chapter': first.chapter,
      'verse': start,
    });
  }
  // Step through the list so that neighbouring days come from different books.
  var step = 89;
  while (step.gcd(cards.length) != 1) {
    step++;
  }
  return [
    for (var i = 0; i < cards.length; i++) cards[i * step % cards.length],
  ];
}

Map<String, Object> _resumeCard(BibleRepository repository, Settings settings) {
  final passage = settings.lastPassage;
  final book = repository.book(passage.book);
  final opening = repository
      .chapter(passage)
      .where((verse) => verse.label != '0')
      .firstOrNull;
  return {
    'title': book.name,
    'number': '${passage.chapter}',
    'detail': 'Chapter ${passage.chapter} of ${book.chapters}',
    'text': opening?.english ?? '',
    'percent': passage.chapter * 100 ~/ book.chapters,
  };
}

Map<String, Object>? _planCard(BibleRepository repository, Settings settings) {
  final plan = settings.currentPlan;
  if (plan == null) return null;
  final next = settings.nextDay(plan);
  final percent = settings.daysRead(plan.key).length * 100 ~/ plan.days;
  if (next == plan.days) {
    return {
      'title': plan.title,
      'detail': 'Every day is ticked',
      'readings': 'Finished',
      'percent': percent,
    };
  }
  final chapters = plan.schedule(
    repository.books,
    repository.chapterLengths,
  )[next];
  final runs = planRuns(repository, chapters);
  // A plan shorter than its books can leave a day with nothing on it.
  final first = runs.firstOrNull?.$2;
  return {
    'title': plan.title,
    'detail':
        'Day ${next + 1} of ${plan.days}  ·  '
        '${planMinutes(repository, chapters)} min',
    'readings': runs.map((run) => run.$1).join('  ·  '),
    'percent': percent,
    if (first != null) 'book': first.book,
    if (first != null) 'chapter': first.chapter,
  };
}

/// Hands the home screen widgets their words and hears taps on them. The
/// widgets never read the database; they show what was last handed over.
/// Talks to android_kotlin/MainActivity.kt and Widgets.kt.
class HomeWidgets {
  HomeWidgets(this.repository, this.settings);

  static const channel = MethodChannel('gecko/widgets');

  final BibleRepository repository;
  final Settings settings;

  late final _verses = verseCards(repository);
  String? _sent;

  Map<String, Object?> content() => {
    'theme': settings.appearance.name,
    'verses': _verses,
    'resume': _resumeCard(repository, settings),
    'plan': _planCard(repository, settings),
  };

  /// Cheap to call often: nothing is sent unless something changed.
  Future<void> sync() async {
    try {
      final next = jsonEncode(content());
      if (next == _sent) return;
      _sent = next;
      await channel.invokeMethod<void>('update', next);
    } catch (_) {
      // Widgets are an extra; the app carries on without them.
      _sent = null;
    }
  }

  /// Passes on the tap that started the app, if any, and every later one.
  Future<void> listen(void Function(WidgetTarget) onOpen) async {
    void pass(Object? from) {
      final target = WidgetTarget.read(from, repository);
      if (target != null) onOpen(target);
    }

    channel.setMethodCallHandler((call) async {
      if (call.method == 'open') pass(call.arguments);
    });
    try {
      pass(await channel.invokeMethod<Object>('launch'));
    } catch (_) {
      // As above.
    }
  }
}
