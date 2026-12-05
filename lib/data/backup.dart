import 'dart:convert';

import '../settings.dart';
import 'reading_plan.dart';
import 'user_data.dart';

/// Every mark and how far each reading plan has got. The marks keep the shape
/// that older versions read.
String makeBackup(UserData userData, Settings settings) {
  final data = jsonDecode(userData.backup()) as Map<String, dynamic>;
  data['plans'] = {
    for (final plan in ReadingPlan.all)
      if (settings.daysRead(plan.key) case final read when read.isNotEmpty)
        plan.key: read.toList()..sort(),
  };
  data['activePlan'] = settings.activePlan;
  return jsonEncode(data);
}

/// Adds what a backup holds to what is here: marks replace those on the same
/// verses, and ticked days are added. Returns how many marks and plans were
/// read; throws [FormatException] without changing anything if the text is not
/// a backup.
(int, int) restoreBackup(String text, UserData userData, Settings settings) {
  final data = jsonDecode(text);
  if (data is! Map) throw const FormatException('Not a Gecko Bible backup');
  // The plans are checked before anything is changed.
  final plans = <ReadingPlan, List<int>>{};
  final saved = data['plans'] ?? const <String, Object>{};
  if (saved is! Map) throw const FormatException('Damaged backup');
  for (final MapEntry(:key, value: days) in saved.entries) {
    if (days is! List || days.any((day) => day is! int)) {
      throw const FormatException('Damaged backup');
    }
    // A plan this version does not have is left out.
    final plan = ReadingPlan.all.where((plan) => plan.key == key).firstOrNull;
    if (plan == null) continue;
    plans[plan] = [
      for (final day in days.cast<int>())
        if (day >= 0 && day < plan.days) day,
    ];
  }

  // Checks every mark before saving the first.
  final marks = userData.restore(text);
  for (final MapEntry(key: plan, value: days) in plans.entries) {
    settings.addDaysRead(plan.key, days);
  }
  final active = data['activePlan'];
  if (settings.activePlan == null &&
      ReadingPlan.all.any((plan) => plan.key == active)) {
    settings.activePlan = active as String;
  }
  return (marks, plans.length);
}
