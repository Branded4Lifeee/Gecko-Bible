import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/compare/compare_screen.dart';
import 'package:gecko_bible/compare/retold_screen.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/data/calendar.dart';
import 'package:gecko_bible/data/kinds.dart';
import 'package:gecko_bible/data/refs.dart';
import 'package:gecko_bible/data/retold.dart';
import 'package:gecko_bible/study/calendar_screen.dart';
import 'package:gecko_bible/study/kinds_screen.dart';

import 'test_repository.dart';

/// Opens [screen] from a page that records what it pops with.
Future<ValueNotifier<Passage?>> open(WidgetTester tester, Widget screen) async {
  final popped = ValueNotifier<Passage?>(null);
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async => popped.value = await Navigator.of(
            context,
          ).push<Passage>(MaterialPageRoute(builder: (_) => screen)),
          child: const Text('open'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return popped;
}

void main() {
  late BibleRepository repository;
  setUpAll(() => repository = openTestRepository());
  tearDownAll(() => repository.close());

  DateTime day(String name, int year) =>
      feastsOfYear(year).firstWhere((each) => each.feast.id == name).date;

  group('calendar', () {
    test('church feasts fall on their known days', () {
      expect(day('easter', 2025), DateTime.utc(2025, 4, 20));
      expect(day('easter', 2026), DateTime.utc(2026, 4, 5));
      expect(day('ashwed', 2026), DateTime.utc(2026, 2, 18));
      expect(day('palm', 2026), DateTime.utc(2026, 3, 29));
      expect(day('goodfriday', 2026), DateTime.utc(2026, 4, 3));
      expect(day('ascension', 2026), DateTime.utc(2026, 5, 14));
      expect(day('pentecost', 2026), DateTime.utc(2026, 5, 24));
      expect(day('trinity', 2026), DateTime.utc(2026, 5, 31));
      expect(day('advent', 2025), DateTime.utc(2025, 11, 30));
      expect(day('advent', 2026), DateTime.utc(2026, 11, 29));
      expect(day('christmas', 2026), DateTime.utc(2026, 12, 25));
    });

    test('Jewish feasts fall on their known days', () {
      expect(day('purim', 2025), DateTime.utc(2025, 3, 14));
      expect(day('passover', 2025), DateTime.utc(2025, 4, 13));
      expect(day('shavuot', 2025), DateTime.utc(2025, 6, 2));
      expect(day('roshhashanah', 2025), DateTime.utc(2025, 9, 23));
      expect(day('yomkippur', 2025), DateTime.utc(2025, 10, 2));
      expect(day('sukkot', 2025), DateTime.utc(2025, 10, 7));
      expect(day('hanukkah', 2025), DateTime.utc(2025, 12, 15));
      expect(day('purim', 2026), DateTime.utc(2026, 3, 3));
      expect(day('passover', 2026), DateTime.utc(2026, 4, 2));
      expect(day('shavuot', 2026), DateTime.utc(2026, 5, 22));
      expect(day('roshhashanah', 2026), DateTime.utc(2026, 9, 12));
      expect(day('yomkippur', 2026), DateTime.utc(2026, 9, 21));
      expect(day('sukkot', 2026), DateTime.utc(2026, 9, 26));
      expect(day('hanukkah', 2026), DateTime.utc(2026, 12, 5));
      // A leap year of the Hebrew calendar, and the one after it.
      expect(day('passover', 2027), DateTime.utc(2027, 4, 22));
      expect(day('hanukkah', 2027), DateTime.utc(2027, 12, 25));
      expect(day('passover', 2024), DateTime.utc(2024, 4, 23));
    });

    test(
      'every feast is in every year, in order, and upcoming skips the past',
      () {
        for (final year in [2025, 2026, 2030]) {
          final found = feastsOfYear(year);
          expect(found.length, feasts.length);
          for (var i = 1; i < found.length; i++) {
            expect(found[i].date.isBefore(found[i - 1].date), isFalse);
          }
        }
        final coming = upcomingFeasts(DateTime(2026, 12, 8), count: 3);
        expect(
          [for (final each in coming) each.feast.id],
          ['christmas', 'epiphany', 'ashwed'],
        );
        expect(
          upcomingFeasts(DateTime(2026, 12, 25), count: 1).first.feast.id,
          'christmas',
        );
        expect(
          upcomingFeasts(
            DateTime(2026, 1, 1),
            count: 20,
            kinds: {FeastKind.jewish},
          ).every((each) => each.feast.kind == FeastKind.jewish),
          isTrue,
        );
      },
    );

    test('every reading can be found and opens a real chapter', () {
      for (final each in feasts) {
        expect(each.readings, isNotEmpty, reason: each.name);
        for (final reading in each.readings) {
          final passage = resolveRef(repository, reading.ref);
          expect(passage, isNotNull, reason: '${each.name}: ${reading.ref}');
          expect(repository.chapter(passage!), isNotEmpty, reason: reading.ref);
        }
      }
    });

    testWidgets('the screen lists the next feasts and opens a reading', (
      tester,
    ) async {
      final popped = await open(
        tester,
        CalendarScreen(repository: repository, now: DateTime(2026, 12, 8)),
      );
      expect(find.text('Christmas'), findsOneWidget);
      expect(find.textContaining('December 25, in 17 days'), findsOneWidget);
      await tester.tap(find.text('Jewish'));
      await tester.pumpAndSettle();
      expect(find.text('Christmas'), findsNothing);
      await tester.tap(find.text('Purim'));
      await tester.pumpAndSettle();
      expect(
        find.text('Begins at sundown the evening before.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Esther 9:20-32'));
      await tester.pumpAndSettle();
      final esther = repository.reference('Esther 9')!;
      expect(popped.value?.book, esther.book);
      expect(popped.value?.chapter, 9);
    });
  });

  group('told again', () {
    test('every account can be found', () {
      for (final story in retold) {
        expect(retoldGroups, contains(story.group));
        expect(story.others, isNotEmpty, reason: story.title);
        for (final ref in [story.first, ...story.others.map((e) => e.$2)]) {
          final passage = resolveRef(repository, ref);
          expect(passage, isNotNull, reason: '${story.title}: $ref');
          expect(
            repository.chapter(passage!),
            isNotEmpty,
            reason: '${story.title}: $ref',
          );
        }
      }
    });

    test('a reference to Josephus reads as he is cited', () {
      expect(spoken(repository, 'AJ12 7'), 'Antiquities 12:7');
      expect(spoken(repository, 'BJ06 4'), 'Jewish War 6:4');
      expect(spoken(repository, 'Luke 2:1-20'), 'Luke 2:1-20');
    });

    testWidgets('a story opens beside its other tellings', (tester) async {
      await open(tester, RetoldScreen(repository: repository));
      await tester.tap(find.text('David counts the people'));
      await tester.pumpAndSettle();
      expect(find.byType(CompareScreen), findsOneWidget);
      expect(find.text('1 Chronicles 21'), findsWidgets);
      await tester.tap(find.widgetWithText(ChoiceChip, 'Josephus'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Antiquities, Book 7 13'), findsOneWidget);
    });
  });

  group('browse by kind', () {
    test('every passage can be found and the verse is there', () {
      final seen = <String>{};
      for (final kind in kinds) {
        expect(seen.add(kind.id), isTrue);
        expect(kind.items.length, greaterThanOrEqualTo(9), reason: kind.id);
        for (final (title, ref) in kind.items) {
          final passage = resolveRef(repository, ref);
          expect(passage, isNotNull, reason: '$title: $ref');
          if (passage!.verse != null) {
            expect(
              repository.verseText(passage),
              isNotEmpty,
              reason: '${kind.id}: $title: $ref',
            );
          }
        }
      }
    });

    testWidgets('a kind opens and a passage is chosen', (tester) async {
      final popped = await open(tester, KindsScreen(repository: repository));
      await tester.tap(find.text('Parables of Jesus'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('The lost son'), 200);
      await tester.tap(find.text('The lost son'));
      await tester.pumpAndSettle();
      expect(popped.value?.book, repository.reference('Luke 1')!.book);
      expect(popped.value?.chapter, 15);
      expect(popped.value?.verse, 11);
    });
  });
}
