// Group plans, round two: the group's day by the phone's clock, and days missed.
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/plans/group_plans.dart';

void main() {
  const plan = GroupPlan('John', '', 10, [Passage(43, 1)], start: '2026-12-01');

  test('counts the group day from the start date', () {
    expect(plan.dayOn(DateTime(2026, 12, 1, 23)), 0);
    expect(plan.dayOn(DateTime(2026, 12, 5, 8)), 4);
    expect(plan.dayOn(DateTime(2026, 11, 30)), -1);
    expect(plan.dayOn(DateTime(2027, 3, 1)), 10);
  });

  test('falls back to the day it was shared, or none', () {
    final made = GroupPlan(
      'John',
      '',
      10,
      const [Passage(43, 1)],
      made: DateTime(2026, 12, 3, 9).millisecondsSinceEpoch,
    );
    expect(made.dayOn(DateTime(2026, 12, 4)), 1);
    expect(const GroupPlan('x', '', 3, []).dayOn(DateTime.now()), isNull);
  });

  test('lists the days missed', () {
    expect(missedDays({0, 2}, 4), [1, 3]);
    expect(missedDays({}, 0), isEmpty);
    expect(isoDay(DateTime(2026, 3, 7)), '2026-03-07');
  });
}
