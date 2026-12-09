import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/data/reading_plan.dart';
import 'package:gecko_bible/data/study_share.dart';
import 'package:gecko_bible/data/user_data.dart';
import 'package:gecko_bible/plans_screen.dart';
import 'package:gecko_bible/settings.dart';
import 'package:gecko_bible/ui/backdrop.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart';

import 'test_repository.dart';

void main() {
  late BibleRepository repository;
  setUpAll(() {
    Backdrop.animate = false;
    repository = openTestRepository();
  });
  tearDownAll(() => repository.close());

  Future<Settings> newSettings() async {
    SharedPreferences.setMockInitialValues({});
    return Settings(await SharedPreferences.getInstance());
  }

  ReadingPlan plan(String key) =>
      ReadingPlan.all.firstWhere((each) => each.key == key);

  test('Luke is a chapter a day, as the birth, death and resurrection', () {
    final luke = plan('luke');
    expect(luke.title, 'The Birth, Death and Resurrection of Jesus');
    expect(luke.days, 24);
    final days = luke.schedule(repository.books, repository.chapterLengths);
    expect(days, hasLength(24));
    for (final (index, day) in days.indexed) {
      expect(day, hasLength(1), reason: 'day ${index + 1}');
      expect(
        day.single.book,
        repository.books.firstWhere((b) => b.name == 'Luke').id,
      );
      expect(day.single.chapter, index + 1);
    }
  });

  test(
    'every plan is listed once, under a heading, and has a reading each day',
    () {
      final keys = [for (final each in ReadingPlan.all) each.key];
      expect(keys.toSet(), hasLength(keys.length));
      expect(keys.length, greaterThan(50));
      expect(ReadingPlan.all.first.key, 'john');
      for (final each in ReadingPlan.all) {
        expect(each.group, isNotEmpty, reason: each.key);
        final days = each.schedule(repository.books, repository.chapterLengths);
        expect(days, hasLength(each.days), reason: each.key);
        for (final day in days) {
          expect(day, isNotEmpty, reason: each.key);
          for (final p in day) {
            final book = repository.books
                .where((b) => b.id == p.book)
                .firstOrNull;
            expect(book, isNotNull, reason: '${each.key} ${p.book}');
            expect(
              p.chapter,
              inInclusiveRange(1, book!.chapters),
              reason: each.key,
            );
          }
        }
      }
    },
  );

  test('a plan is sent as a file, a code or words, and read back', () async {
    final luke = plan('luke');
    final chapters = luke
        .schedule(repository.books, repository.chapterLengths)
        .expand((day) => day)
        .toList();
    final study = Study.fromPlan(luke, chapters);
    for (final text in [
      studyFile(repository, study),
      'Try this: ${studyCode(repository, study)} thanks',
    ]) {
      final read = readStudy(repository, text).study;
      expect(read.kind, StudyKind.plan);
      expect(read.title, luke.title);
      expect(read.days, 24);
      expect(read.planKey, 'luke');
      expect(read.entries, hasLength(24));
    }
    final words = studyText(repository, study);
    expect(words, contains('Day 1: Luke 1'));
    expect(words, contains('Day 24: Luke 24'));
    expect(
      () => readStudy(
        repository,
        '{"geckoStudy":1,"kind":"plan","title":"x","entries":[]}',
      ),
      throwsFormatException,
    );
  });

  test(
    'opening a plan follows a ready-made one and keeps a reader’s own',
    () async {
      final settings = await newSettings();
      final study = Study.fromPlan(plan('luke'), [
        for (var c = 1; c <= 24; c++) Passage(57, c),
      ]);
      final first = addPlan(settings, study);
      expect(first.added, 1);
      expect(settings.follows('luke'), isTrue);
      expect(addPlan(settings, study).added, 0);
      expect(settings.ownPlans, isEmpty);

      // A plan the reader made, sent to someone else.
      final own = ReadingPlan.own('own.1', 'Gospel mornings', [
        const Passage(58, 1),
        const Passage(58, 2),
        const Passage(58, 3),
      ], 3);
      final sent = readStudy(
        repository,
        studyFile(repository, Study.fromPlan(own, own.chapters!)),
      ).study;
      expect(sent.planKey, isNull);
      final other = await newSettings();
      expect(addPlan(other, sent).added, 1);
      expect(other.ownPlans.single.title, 'Gospel mornings');
      expect(other.ownPlans.single.days, 3);
      expect(other.follows(other.ownPlans.single.key), isTrue);
      // Sent twice, it is not added twice.
      expect(addPlan(other, sent).added, 0);
      expect(other.ownPlans, hasLength(1));
    },
  );

  testWidgets(
    'the plans are listed under headings and a day has its book guide',
    (tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final settings = await newSettings();
      await tester.pumpWidget(
        MaterialApp(
          home: PlansScreen(
            repository: repository,
            settings: settings,
            userData: UserData(sqlite3.openInMemory()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Open a plan someone sent'), findsOneWidget);
      final list = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.text('The Birth, Death and Resurrection of Jesus'),
        200,
        scrollable: list,
      );
      expect(find.text('Start here'), findsOneWidget);
      await tester.tap(find.text('The Birth, Death and Resurrection of Jesus'));
      await tester.pumpAndSettle();
      expect(find.text('Luke 1'), findsOneWidget);
      expect(find.text('About Luke'), findsOneWidget);
      await tester.tap(find.byTooltip('Plan options'));
      await tester.pumpAndSettle();
      expect(find.text('Share plan'), findsOneWidget);
      await tester.tap(find.text('Share plan'));
      await tester.pumpAndSettle();
      expect(
        find.text('Share "The Birth, Death and Resurrection of Jesus"'),
        findsOneWidget,
      );
      expect(find.text('24 chapters over 24 days'), findsOneWidget);
      expect(find.text('Copy a study code'), findsOneWidget);
    },
  );
}
