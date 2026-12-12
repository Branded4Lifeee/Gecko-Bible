import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/settings.dart';
import 'package:gecko_bible/share/share_links.dart';
import 'package:gecko_bible/study/my_studies.dart';
import 'package:gecko_bible/study/studies_screen.dart';
import 'package:gecko_bible/sync/sync_merge.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_repository.dart';

Map<String, Object?> study(
  String id,
  int at, {
  String title = 'Grace',
  int step = 0,
}) => {
  'id': id,
  'title': title,
  'intro': '',
  'steps': [
    [43, 3, 16, 3, 16, 'Love'],
  ],
  'share': '',
  'from': '',
  'step': step,
  'at': at,
};

BackupData backup(List<Map<String, Object?>>? studies) =>
    readBackup(jsonEncode({'geckoBible': 1, 'marks': [], 'studies': ?studies}));

void main() {
  group('studies in sync', () {
    test('an older copy that knows no studies leaves them alone', () {
      final mine = backup([study('a', 1)]);
      final old = backup(null);
      expect(old.studies, isNull);
      final joined = mergeSync(mine, mine, old).data;
      expect(joined.studies, hasLength(1));
      // And the list is always written, so others know it was read.
      expect(jsonDecode(writeBackup(backup(null))), contains('studies'));
    });

    test('the copy changed last wins, and the furthest step is kept', () {
      final base = backup([study('a', 1)]);
      final here = backup([study('a', 2, title: 'Grace of God')]);
      final there = backup([study('a', 1, step: 4)]);
      final joined = mergeSync(base, here, there).data.studies!.single;
      expect(joined['title'], 'Grace of God');
      expect(joined['step'], 4);
    });

    test('a study deleted on one side goes', () {
      final base = backup([study('a', 1)]);
      final joined = mergeSync(base, backup([]), base).data;
      expect(joined.studies, isEmpty);
    });
  });

  group('your studies', () {
    test('keep, change and drop, newest first', () async {
      SharedPreferences.setMockInitialValues({});
      final settings = Settings(await SharedPreferences.getInstance());
      putStudy(settings, MyStudy(id: 'a', title: 'One', at: 1), touch: false);
      putStudy(settings, MyStudy(id: 'b', title: 'Two', at: 2), touch: false);
      expect(studiesOf(settings).first.id, 'b');
      putStudy(settings, studiesOf(settings).last.copyWith(title: 'One!'));
      expect(studiesOf(settings).first.title, 'One!');
      dropStudy(settings, 'a');
      expect(studiesOf(settings).map((s) => s.id), ['b']);
      mergeStudies(settings, [study('c', 3)]);
      expect(studiesOf(settings), hasLength(2));
    });

    test('a shared body uses book codes and reads back', () {
      final repository = openTestRepository();
      final john = repository.books.firstWhere((b) => b.code == 'JHN').id;
      final s = MyStudy(
        id: 'a',
        title: 'Grace',
        steps: [StudyStep(john, 3, 16, 3, 16, 'Love')],
        at: 1,
      );
      final body = studyBody(repository, s);
      expect((body['steps'] as List).single, ['JHN', 3, 16, 3, 16, 'Love']);
      final back = readStudyBody(repository, jsonDecode(jsonEncode(body)));
      expect(back.steps.single.book, john);
      expect(back.steps.single.note, 'Love');
    });

    test('typed passages are understood', () {
      final repository = openTestRepository();
      int id(String code) =>
          repository.books.firstWhere((b) => b.code == code).id;
      final a = typedStep(repository, 'John 3:16-18')!;
      expect(
        [a.book, a.chapter, a.verse, a.endChapter, a.endVerse],
        [id('JHN'), 3, 16, 3, 18],
      );
      final b = typedStep(repository, 'psalm 23')!;
      expect([b.book, b.chapter, b.verse], [id('PSA'), 23, 0]);
      expect(typedStep(repository, 'Nowhere 9'), isNull);
    });

    test('share links are found in shared text', () {
      expect(
        shareIdFrom('Look: https://branded4life.net/s/abcde12345'),
        'abcde12345',
      );
      expect(shareIdFrom('John 3:16'), isNull);
    });
  });

  testWidgets('a study is written and stepped through', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final settings = Settings(await SharedPreferences.getInstance());
    final repository = openTestRepository();
    final john = repository.books.firstWhere((b) => b.code == 'JHN').id;
    putStudy(
      settings,
      MyStudy(
        id: 'a',
        title: 'Grace',
        intro: 'Start here',
        steps: [
          StudyStep(john, 3, 16, 3, 17, 'Love'),
          StudyStep(john, 1, 1, 1, 1, ''),
        ],
        at: 1,
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: StudyEditScreen(
          repository: repository,
          settings: settings,
          id: 'a',
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('John 3:16-17'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Add a passage, such as John 3:16-18'),
      'Romans 8:28',
    );
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(studiesOf(settings).single.steps, hasLength(3));

    await tester.pumpWidget(
      MaterialApp(
        home: StudyReadScreen(
          repository: repository,
          settings: settings,
          id: 'a',
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Start here'), findsOneWidget);
    expect(find.text('Love'), findsOneWidget);
    await tester.tap(find.text('Next ›'));
    await tester.pumpAndSettle();
    expect(find.text('Passage 2 of 3'), findsOneWidget);
    expect(studiesOf(settings).single.step, 1);
  });
}
