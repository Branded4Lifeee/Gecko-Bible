import 'dart:convert';

import 'package:flutter/services.dart';

import '../data/bible_repository.dart';
import '../data/reading_plan.dart';
import '../data/user_data.dart';
import '../plans_screen.dart';
import '../settings.dart';
import 'daily_verses.dart';
import 'widget_look.dart';

/// What a tap on a home screen widget, a long-press shortcut or the quick
/// settings tile asks the app to show, or words shared from another app.
enum WidgetOpen { passage, resume, today, memory, search, shared }

class WidgetTarget {
  const WidgetTarget(this.open, [this.passage, this.text]);

  final WidgetOpen open;

  /// Set when [open] is [WidgetOpen.passage].
  final Passage? passage;

  /// The shared words, when [open] is [WidgetOpen.shared].
  final String? text;

  /// Reads what Android passes on, or null if it makes no sense.
  static WidgetTarget? read(Object? from, BibleRepository repository) {
    if (from is! Map) return null;
    final open = WidgetOpen.values.asNameMap()[from['open']];
    if (open == null) return null;
    if (open == WidgetOpen.shared) {
      final text = from['text'];
      return text is String && text.trim().isNotEmpty
          ? WidgetTarget(open, null, text)
          : null;
    }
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

/// A verse split for a decorated first letter. [initial] is empty where the
/// verse does not open with a capital, as when it starts mid-sentence.
({String initial, String rest}) illuminate(String text) {
  var at = 0;
  while (at < text.length && '“‘"\''.contains(text[at])) {
    at++;
  }
  if (at >= text.length ||
      !RegExp(r'\p{Lu}', unicode: true).hasMatch(text[at])) {
    return (initial: '', rest: text);
  }
  return (initial: text[at], rest: text.substring(at + 1).trimLeft());
}

/// The Hebrew, Aramaic or Greek of verses [start] to [end], where it is held.
String _original(
  BibleRepository repository,
  Passage chapter,
  int start,
  int end,
) => [
  for (final verse in repository.chapter(chapter))
    if (verse.label != '0' && verse.number >= start && verse.number <= end)
      ?verse.original,
].join(' ').trim();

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
    final shown = standAlone(text);
    final (:initial, :rest) = illuminate(shown);
    cards.add({
      'ref': reference.replaceAll('-', '–'),
      'text': shown,
      'initial': initial,
      'rest': rest,
      'original': _original(repository, first, start, end),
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

/// How many verses being learned are handed over, the soonest due first.
const _memoryVerses = 12;

/// The verses being learned by heart, each as the verse widget draws a verse.
/// [due] is the day each comes round, as a [dayNumber].
List<Map<String, Object>> memoryCards(
  BibleRepository repository,
  UserData userData,
) {
  final cards = <Map<String, Object>>[];
  for (final memory in userData.memories()) {
    final passage = memory.passage;
    final verse = passage.verse;
    if (verse == null) continue;
    final text = repository.verseText(passage).trim();
    if (text.isEmpty) continue;
    final shown = standAlone(text);
    final (:initial, :rest) = illuminate(shown);
    cards.add({
      'ref':
          '${repository.book(passage.book).name} '
          '${passage.chapter}:$verse',
      'text': shown,
      'initial': initial,
      'rest': rest,
      'original': _original(
        repository,
        Passage(passage.book, passage.chapter),
        verse,
        verse,
      ),
      'book': passage.book,
      'chapter': passage.chapter,
      'verse': verse,
      'due': memory.due,
    });
    if (cards.length == _memoryVerses) break;
  }
  return cards;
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
    'short': '${book.name} ${passage.chapter}',
    'of': book.chapters == 1 ? '1 chapter' : 'of ${book.chapters} chapters',
    'text': opening?.english ?? '',
    // The first few words, large.
    'original':
        opening?.original?.split(RegExp(r'\s+')).take(3).join(' ') ?? '',
    'percent': passage.chapter * 100 ~/ book.chapters,
  };
}

/// How many unread days are handed over, so that a widget can move on by
/// itself as days are ticked there.
const _daysAhead = 30;

/// The week holding [day], one letter for each day: read (d), this one (t),
/// still to come (o) or past the end of the plan (x).
String _week(int day, int days, Set<int> read) => [
  for (var i = day - day % 7; i < day - day % 7 + 7; i++)
    if (i >= days)
      'x'
    else if (i == day)
      't'
    // Days before this one are all ticked by the time the widget shows it.
    else if (i < day || read.contains(i))
      'd'
    else
      'o',
].join();

Map<String, Object>? _planCard(BibleRepository repository, Settings settings) {
  final plan = settings.currentPlan;
  if (plan == null) return null;
  final read = {
    for (final day in settings.daysRead(plan.key))
      if (day >= 0 && day < plan.days) day,
  };
  final schedule = plan.schedule(repository.books, repository.chapterLengths);
  final unread = [
    for (var day = settings.nextDay(plan); day < plan.days; day++)
      if (!read.contains(day)) day,
  ];
  return {
    'key': plan.key,
    'title': plan.title,
    'done': read.length,
    'total': plan.days,
    'upcoming': [
      for (final day in unread.take(_daysAhead))
        _dayCard(repository, plan, day, schedule[day], read),
    ],
  };
}

Map<String, Object> _dayCard(
  BibleRepository repository,
  ReadingPlan plan,
  int day,
  List<Passage> chapters,
  Set<int> read,
) {
  final runs = planRuns(repository, chapters);
  // A plan shorter than its books can leave a day with nothing on it.
  final first = runs.firstOrNull?.$2;
  final minutes = planMinutes(repository, chapters);
  return {
    'day': day,
    'detail':
        'Day ${day + 1} of ${plan.days}'
        '${minutes == 0 ? '' : ', about $minutes '
                  '${minutes == 1 ? 'minute' : 'minutes'}'}',
    'readings': runs.isEmpty
        ? 'Nothing new today'
        : runs.map((run) => run.$1).join(', '),
    'seals': _week(day, plan.days, read),
    if (first != null) 'book': first.book,
    if (first != null) 'chapter': first.chapter,
  };
}

/// Hands the home screen widgets their words and hears taps on them. The
/// widgets never read the database; they show what was last handed over.
/// Talks to android_kotlin/MainActivity.kt and Widgets.kt.
class HomeWidgets {
  HomeWidgets(this.repository, this.settings, {this.userData});

  static const channel = MethodChannel('gecko/widgets');

  final BibleRepository repository;
  final Settings settings;

  /// Where the verses being learned are kept; without it none are shown.
  final UserData? userData;

  late final _verses = verseCards(repository);
  String? _sent;

  Map<String, Object?> content() => {
    'theme': settings.appearance.name,
    'looks': {
      for (final kind in WidgetKind.values)
        kind.id: settings.widgetLook(kind).name,
    },
    'verses': _verses,
    'resume': _resumeCard(repository, settings),
    'plan': _planCard(repository, settings),
    'memory': userData == null ? const [] : memoryCards(repository, userData!),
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

  /// Records the days ticked on the plan widget since the last time.
  Future<void> collectTicks() async {
    try {
      final ticks = await channel.invokeMethod<List<Object?>>('ticks');
      for (final tick in ticks ?? const <Object?>[]) {
        if (tick is! Map) continue;
        final key = tick['plan'];
        final plan = key is String ? settings.plan(key) : null;
        final day = tick['day'];
        if (plan == null || day is! int || day < 0 || day >= plan.days) {
          continue;
        }
        if (settings.activePlan == null) settings.activePlan = plan.key;
        settings.setDayRead(plan.key, day, true);
      }
    } catch (_) {
      // As above.
    }
  }

  /// Asks Android to add a widget to the home screen; false where the home
  /// screen cannot be asked.
  Future<bool> pin(WidgetKind kind) async {
    try {
      return await channel.invokeMethod<bool>('pin', kind.id) ?? false;
    } catch (_) {
      return false;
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
