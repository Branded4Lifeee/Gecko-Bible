import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/data/reading_plan.dart';
import 'package:gecko_bible/data/user_data.dart';
import 'package:gecko_bible/settings.dart';
import 'package:gecko_bible/study/study_packs.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart';

import 'test_repository.dart';

void main() {
  late BibleRepository repository;
  setUpAll(() => repository = openTestRepository());
  tearDownAll(() => repository.close());

  test('every chapter, verse and theme of a pack is there', () {
    expect({for (final p in studyPacks) p.id}, hasLength(studyPacks.length));
    for (final pack in studyPacks) {
      for (final c in pack.chapters) {
        expect(
          repository.chapter(c).where((v) => v.label != '0'),
          isNotEmpty,
          reason: '${pack.id} ${c.book}.${c.chapter}',
        );
      }
      for (final v in pack.verses) {
        expect(
          repository
              .chapter(Passage(v.book, v.chapter))
              .any((each) => each.label == '${v.verse}'),
          isTrue,
          reason: '${pack.id} ${v.book}.${v.chapter}.${v.verse}',
        );
      }
      final topic = repository.topics.all.firstWhere((t) => t.id == pack.topic);
      expect(topic.term, pack.topicName);
      expect(repository.topics.parts(topic), isNotEmpty);
    }
  });

  test('the packs are the same as on the website', () {
    final web = File('web/src/lib/packs.ts').readAsStringSync();
    final ids = [
      for (final m in RegExp(r"id: '([\w-]+)'").allMatches(web)) m[1],
    ];
    expect(ids, [for (final p in studyPacks) p.id]);
    final topics = [
      for (final m in RegExp(r'topic: (\d+)').allMatches(web)) int.parse(m[1]!),
    ];
    expect(topics, [for (final p in studyPacks) p.topic]);
    final verses = [
      for (final m in RegExp(r'verses: \[(.*)\],').allMatches(web))
        m[1]!.replaceAll(' ', ''),
    ];
    expect(verses, [
      for (final p in studyPacks)
        [
          for (final v in p.verses) '[${v.book},${v.chapter},${v.verse}]',
        ].join(','),
    ]);
  });

  test('a pack reads one chapter a day and starts in one go', () async {
    SharedPreferences.setMockInitialValues({});
    final settings = Settings(await SharedPreferences.getInstance());
    final userData = UserData(sqlite3.openInMemory());
    final pack = studyPacks.first;
    userData.learn(pack.verses.first);
    userData.practised(userData.memories().first, knew: true);
    expect(packStarted(settings, pack), isFalse);

    startPack(settings, userData, pack);
    expect(packStarted(settings, pack), isTrue);
    expect(settings.activePlan, pack.planKey);
    expect(settings.follows(pack.planKey), isTrue);
    final plan = settings.plan(pack.planKey)!;
    expect(plan.days, pack.chapters.length);
    final days = plan.schedule(repository.books);
    expect(
      [for (final day in days) day.map((p) => '${p.book}.${p.chapter}').join()],
      [for (final c in pack.chapters) '${c.book}.${c.chapter}'],
    );
    expect(userData.memories(), hasLength(pack.verses.length));
    expect(
      userData
          .memories()
          .firstWhere((m) => m.passage.chapter == 3 && m.passage.verse == 23)
          .box,
      1,
    );
    expect(packNext(settings, pack), 0);
    settings.setDayRead(pack.planKey, 0, true);
    expect(packNext(settings, pack), 1);

    // Starting again changes nothing.
    startPack(settings, userData, pack);
    expect(userData.memories(), hasLength(pack.verses.length));
    expect(settings.followed.where((p) => p.key == pack.planKey), hasLength(1));
    expect(settings.ownPlans.single, isA<ReadingPlan>());
  });
}
