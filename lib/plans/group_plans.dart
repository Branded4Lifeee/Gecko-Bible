/// Group reading plans: a plan shared by link and followed by anyone who has
/// it, with no accounts. The plan is kept on the Branded 4 Life site under a
/// random address. Each phone ticks its days with a random code, so the plan
/// can show how many have read, never who. The same links work on the website.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../data/bible_repository.dart';
import '../data/reading_plan.dart';
import '../settings.dart';

const _host = 'branded4life.net';
const _base = '/StudyBible/api/groups';

/// A plan someone shared.
class GroupPlan {
  const GroupPlan(
    this.title,
    this.note,
    this.days,
    this.chapters, {
    this.start,
    this.made,
  });

  final String title;
  final String note;
  final int days;
  final List<Passage> chapters;

  /// The day the group starts (YYYY-MM-DD), when it has one.
  final String? start;

  /// When the plan was shared, in milliseconds.
  final int? made;

  /// The day the group starts: its start date, else the day it was shared.
  DateTime? get startDay {
    if (start case final s?) {
      final parts = s.split('-').map(int.tryParse).toList();
      if (parts case [final int y, final int m, final int d]) {
        return DateTime(y, m, d);
      }
    }
    if (made case final ms?) {
      final at = DateTime.fromMillisecondsSinceEpoch(ms);
      return DateTime(at.year, at.month, at.day);
    }
    return null;
  }

  /// The group's day today, counted from 0: -1 before it starts, and [days]
  /// once it is over. Null when the plan has no start. By the phone's clock,
  /// as the website counts it.
  int? dayOn(DateTime now) {
    final from = startDay;
    if (from == null) return null;
    final today = DateTime(now.year, now.month, now.day);
    final gone = (today.difference(from).inHours / 24).round();
    return gone < 0 ? -1 : min(gone, days);
  }
}

/// Days before the group's day that this reader has not ticked.
List<int> missedDays(Set<int> read, int today) => [
  for (var d = 0; d < today; d++)
    if (!read.contains(d)) d,
];

/// A date as YYYY-MM-DD.
String isoDay(DateTime d) =>
    '${d.year}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')}';

/// Who finished a day: the first names people chose to show, and how many more.
class Finished {
  const Finished(this.names, this.others);

  final List<String> names;
  final int others;
}

/// How many have read.
class GroupCounts {
  const GroupCounts(this.readers, this.days);

  final int readers;

  /// People who ticked each day, counting days from one.
  final Map<int, int> days;
}

/// What a link or a pasted code holds: the plan's address, or null.
String? groupIdFrom(String text) {
  final match = RegExp(r'([a-z0-9]{10,16})\s*/?\s*$').firstMatch(text.trim());
  return match?[1];
}

/// The key a joined plan is kept under, as the website keeps it.
String groupKey(String id) => 'own.g-$id';

/// The address of a plan's page, to send to others.
String groupLink(String id) => 'https://$_host/StudyBible/group/$id';

Future<Object?> _call(String method, String path, {Object? body}) async {
  final client = HttpClient()
    ..userAgent = 'Branded4Life'
    ..connectionTimeout = const Duration(seconds: 8);
  try {
    final request = await client.openUrl(
      method,
      Uri.https(_host, '$_base$path'),
    );
    if (body != null) {
      request.headers.contentType = ContentType.json;
      request.write(jsonEncode(body));
    }
    final response = await request.close().timeout(const Duration(seconds: 15));
    final text = await response.transform(utf8.decoder).join();
    final data = text.isEmpty ? null : jsonDecode(text);
    if (response.statusCode >= 400) {
      throw HttpException(
        data is Map && data['error'] is String
            ? data['error'] as String
            : 'The group could not be reached.',
      );
    }
    return data;
  } finally {
    client.close(force: true);
  }
}

/// Puts a plan of the reader's own up for a group, once; the address is the
/// same afterwards.
Future<String> shareGroup(
  Settings settings,
  ReadingPlan plan, {
  DateTime? start,
}) async {
  final made = settings.groupOf(plan.key);
  if (made != null) return made;
  final data = await _call(
    'POST',
    '',
    body: {
      'title': plan.title,
      if (start != null) 'start': isoDay(start),
      'days': plan.days,
      'chapters': [
        for (final each in plan.chapters ?? const <Passage>[])
          [each.book, each.chapter],
      ],
    },
  );
  if (data case {'id': final String id}) {
    settings.setGroupOf(plan.key, id);
    return id;
  }
  throw const HttpException('The group could not be made.');
}

Future<GroupPlan> fetchGroup(String id) async {
  final data = await _call('GET', '/$id');
  if (data is Map &&
      data['title'] is String &&
      data['days'] is int &&
      data['chapters'] is List) {
    final chapters = data['chapters'] as List;
    return GroupPlan(
      data['title'] as String,
      data['note'] is String ? data['note'] as String : '',
      data['days'] as int,
      [
        for (final each in chapters)
          if (each case [final int book, final int chapter])
            Passage(book, chapter),
      ],
      start: data['start'] is String ? data['start'] as String : null,
      made: data['made'] is int ? data['made'] as int : null,
    );
  }
  throw const HttpException('There is no plan at this link.');
}

Future<GroupCounts?> groupCounts(String id) async {
  try {
    final data = await _call('GET', '/$id/counts');
    if (data case {'readers': final int readers, 'days': final Map days}) {
      return GroupCounts(readers, {
        for (final MapEntry(:key, :value) in days.entries)
          if (int.tryParse('$key') case final day? when value is int)
            day: value,
      });
    }
  } on Object {
    // The plan works without the count.
  }
  return null;
}

/// Who has finished a day (counted from 0), or null when offline.
Future<Finished?> groupFinished(String id, int day) async {
  try {
    final data = await _call('GET', '/$id/today/${day + 1}');
    if (data case {'names': final List names, 'others': final int others}) {
      return Finished([
        for (final n in names)
          if (n is String) n,
      ], others);
    }
  } on Object {
    // Shown again when online.
  }
  return null;
}

/// Shows a first name to the group beside finished days, or none ('').
Future<void> setGroupName(Settings settings, String id, String name) async {
  final clean = name.trim();
  final client = HttpClient()
    ..userAgent = 'Branded4Life'
    ..connectionTimeout = const Duration(seconds: 8);
  try {
    final request = await client.openUrl(
      clean.isEmpty ? 'DELETE' : 'PUT',
      Uri.https(_host, '$_base/$id/name/${settings.groupToken}'),
    );
    if (clean.isNotEmpty) {
      request.headers.contentType = ContentType(
        'text',
        'plain',
        charset: 'utf-8',
      );
      request.write(clean.length > 30 ? clean.substring(0, 30) : clean);
    }
    final response = await request.close().timeout(const Duration(seconds: 15));
    await response.drain<void>();
    if (response.statusCode >= 400) {
      throw const HttpException('The name could not be saved.');
    }
    settings.setGroupName(id, clean);
  } finally {
    client.close(force: true);
  }
}

/// Takes up a shared plan: kept like the reader's own, and shown on Today.
String joinGroup(Settings settings, String id, GroupPlan plan) {
  final key = groupKey(id);
  settings.saveOwnPlan(
    ReadingPlan.own(key, plan.title, plan.chapters, plan.days),
  );
  settings.setGroupOf(key, id);
  settings.activePlan = key;
  return key;
}

/// Passes ticked days on to the group they belong to. Failing is no matter.
void connectGroups(Settings settings) {
  settings.onDayRead = (plan, day, read) async {
    final id = settings.groupOf(plan);
    if (id == null) return;
    try {
      await _call(
        read ? 'PUT' : 'DELETE',
        '/$id/day/${day + 1}/${settings.groupToken}',
      );
    } on Object {
      // Offline: the day is still ticked here.
    }
  };
}
