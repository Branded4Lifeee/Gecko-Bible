import 'dart:convert';

import '../settings.dart';
import '../study/my_studies.dart';
import '../study/sermons_screen.dart';
import 'bible_repository.dart';
import 'flashcards.dart';
import 'reading_plan.dart';
import 'user_data.dart';

/// Everything the reader has made: marks, lists, progress and plans. The marks
/// keep the shape that older versions read.
String makeBackup(UserData userData, Settings settings) {
  final data = userData.export();
  data['plans'] = {
    for (final plan in settings.plans)
      if (settings.daysRead(plan.key) case final read when read.isNotEmpty)
        plan.key: read.toList()..sort(),
  };
  data['ownPlans'] = [
    for (final plan in settings.ownPlans) Settings.planData(plan),
  ];
  data['following'] = [for (final plan in settings.followed) plan.key];
  data['activePlan'] = settings.activePlan;
  if (settings.vocabCards.isNotEmpty) data['vocab'] = settings.vocabCards;
  if (settings.sermons.isNotEmpty) {
    data['sermons'] = [for (final s in sermonsOf(settings)) s.toJson()];
  }
  if (prayersOf(settings) case final prayers when prayers.isNotEmpty) {
    data['prayers'] = prayers;
  }
  data['studies'] = studiesData(settings);
  return jsonEncode(data);
}

/// The prayer journal kept in [settings] (the website's shape).
List<Map<String, Object?>> prayersOf(Settings settings) {
  if (settings.prayers.isEmpty) return const [];
  try {
    return [
      if (jsonDecode(settings.prayers) case final List<Object?> all)
        for (final each in all)
          if (each case {'id': String _, 'text': String _, 'at': int _})
            each.cast<String, Object?>(),
    ];
  } on FormatException {
    return const [];
  }
}

/// Adds prayers from a backup: new ones are added, and the same prayer keeps
/// the one changed last.
void mergePrayers(Settings settings, Object? theirs) {
  if (theirs is! List || theirs.isEmpty) return;
  final mine = {for (final p in prayersOf(settings)) p['id'] as String: p};
  for (final each in theirs) {
    if (each case {
      'id': final String id,
      'text': String _,
      'at': final int at,
    }) {
      final have = mine[id];
      if (have == null || at > (have['at'] as int)) {
        mine[id] = each.cast<String, Object?>();
      }
    }
  }
  settings.prayers = jsonEncode(mine.values.toList());
}

/// How much a backup brought back.
typedef Restored = ({int marks, int plans, int lists});

/// Adds what a backup holds to what is here: marks replace those on the same
/// verses, and ticked days are added. Throws [FormatException] without
/// changing anything if the text is not a backup.
Restored restoreBackup(String text, UserData userData, Settings settings) {
  final data = jsonDecode(text);
  if (data is! Map) throw const FormatException('Not a Branded 4 Life backup');
  // The plans are checked before anything is changed.
  Never damaged() => throw const FormatException('Damaged backup');
  final own = <ReadingPlan>[];
  for (final entry in switch (data['ownPlans']) {
    null => const <Object?>[],
    final List<Object?> list => list,
    _ => damaged(),
  }) {
    if (entry case {
      'key': String key,
      'title': String title,
      'days': int days,
      'chapters': List<Object?> chapters,
    } when key.startsWith('own.') && days > 0) {
      own.add(
        ReadingPlan.own(key, title, [
          for (final each in chapters)
            if (each case [int book, int chapter])
              Passage(book, chapter)
            else
              damaged(),
        ], days),
      );
    } else {
      damaged();
    }
  }
  final saved = data['plans'] ?? const <String, Object>{};
  if (saved is! Map) damaged();
  final known = {
    for (final plan in [...settings.plans, ...own]) plan.key: plan,
  };
  final plans = <String, List<int>>{};
  for (final MapEntry(:key, value: days) in saved.entries) {
    if (days is! List || days.any((day) => day is! int)) damaged();
    // A plan this version does not have is left out.
    final plan = known[key];
    if (plan == null) continue;
    plans[plan.key] = [
      for (final day in days.cast<int>())
        if (day >= 0 && day < plan.days) day,
    ];
  }

  // Checks everything else before saving any of it.
  final restored = userData.restore(text);
  for (final plan in own) {
    settings.saveOwnPlan(plan);
  }
  for (final MapEntry(key: key, value: days) in plans.entries) {
    settings.addDaysRead(key, days);
  }
  if (data['following'] case final List<Object?> keys) {
    for (final key in keys) {
      if (key is String && settings.plan(key) != null) settings.follow(key);
    }
  }
  final active = data['activePlan'];
  if (settings.activePlan == null &&
      active is String &&
      settings.plan(active) != null) {
    settings.activePlan = active;
  }
  if (data['vocab'] case final String vocab when vocab.isNotEmpty) {
    settings.vocabCards = Flashcards.parse(
      settings.vocabCards,
    ).merged(Flashcards.parse(vocab)).save();
  }
  mergeSermons(settings, data['sermons']);
  mergePrayers(settings, data['prayers']);
  mergeStudies(settings, data['studies']);
  return (marks: restored.marks, plans: plans.length, lists: restored.lists);
}
