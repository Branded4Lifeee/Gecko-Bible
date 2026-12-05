import '../settings.dart';
import 'bible_repository.dart';
import 'user_data.dart';

/// Notes that a chapter has been read, and ticks any day of a followed plan
/// that it completes.
void markChapterRead(
  BibleRepository repository,
  Settings settings,
  UserData userData,
  int book,
  int chapter, {
  DateTime? now,
}) {
  // Nothing was there to read.
  if (repository.isHeld(book)) return;
  userData.markRead(book, chapter, at: now);
  final read = userData.chaptersRead();
  for (final plan in settings.followed) {
    final since = settings.planStart(plan.key);
    final ticked = settings.daysRead(plan.key);
    final days = plan.schedule(repository.books, repository.chapterLengths);
    for (final (day, chapters) in days.indexed) {
      if (ticked.contains(day) ||
          !chapters.any((p) => p.book == book && p.chapter == chapter)) {
        continue;
      }
      // Every chapter of the day, read since the plan was taken up.
      if (chapters.every((p) => (read[(p.book, p.chapter)] ?? -1) >= since)) {
        settings.setDayRead(plan.key, day, true);
        settings.activePlan = plan.key;
      }
    }
  }
}

/// Every chapter read: those noted as they were read, and those in the ticked
/// days of any plan.
Set<(int, int)> chaptersSeen(
  BibleRepository repository,
  Settings settings,
  UserData userData,
) {
  final seen = userData.chaptersRead().keys.toSet();
  for (final plan in settings.plans) {
    final ticked = settings.daysRead(plan.key);
    if (ticked.isEmpty) continue;
    final days = plan.schedule(repository.books, repository.chapterLengths);
    for (final day in ticked) {
      if (day >= days.length) continue;
      seen.addAll([for (final p in days[day]) (p.book, p.chapter)]);
    }
  }
  return seen;
}
