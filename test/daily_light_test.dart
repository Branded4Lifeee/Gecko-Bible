import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/data/daily_light.dart';
import 'package:gecko_bible/today/daily_light_screen.dart';

import 'test_repository.dart';

void main() {
  late BibleRepository repository;
  late DailyLight light;
  setUpAll(() {
    repository = openTestRepository();
    light = DailyLight.parse(
      File('assets/daily_light.json.gz').readAsBytesSync(),
    );
  });
  tearDownAll(() => repository.close());

  group('the readings', () {
    test('has a morning and an evening for every day, 29 February too', () {
      expect(light.length, 732);
      var count = 0;
      for (var number = 0; number < 366; number++) {
        final day = DateTime(2024, 1, 1 + number);
        for (final evening in [false, true]) {
          final reading = light.of(day, evening: evening);
          expect(reading.month, day.month);
          expect(reading.day, day.day);
          expect(reading.evening, evening);
          count++;
        }
      }
      expect(count, 732);
    });

    test('begins with a text for the day and the quotations built on it', () {
      final first = light.of(DateTime(2025, 1, 1), evening: false);
      expect(first.key.text, startsWith('This one thing I do'));
      expect(first.key.place!.label, 'Philippians 3:13,14');
      expect(first.key.place!.target.book, 65);
      expect(first.matched, isTrue);
      expect(first.paragraphs, hasLength(2));
      expect(first.places, hasLength(6));
      expect(first.paragraphs.first.first.place!.label, 'John 17:24');
      final night = light.of(DateTime(2025, 1, 1), evening: true);
      expect(night.key.text, startsWith('The Lord, he it is that doth go'));
    });

    test('joins words the printed page had broken at the end of a line', () {
      final night = light.of(DateTime(2025, 1, 1), evening: true);
      final text = night.paragraphs
          .expand((p) => p)
          .map((q) => q.text)
          .join(' ');
      expect(text, contains('upholdeth'));
      expect(text, isNot(contains('uphold-eth')));
    });

    test('every place lies in a chapter that exists', () {
      var matched = 0;
      for (var month = 1; month <= 12; month++) {
        for (var day = 1; day <= DateTime(2024, month + 1, 0).day; day++) {
          for (final evening in [false, true]) {
            final reading = light.of(
              DateTime(2024, month, day),
              evening: evening,
            );
            if (reading.matched) matched++;
            expect(reading.places, isNotEmpty);
            for (final place in reading.places) {
              final book = repository.book(place.book);
              expect(
                place.chapter,
                inInclusiveRange(1, book.chapters),
                reason: place.label,
              );
              if (reading.matched) {
                final count =
                    1 + reading.paragraphs.fold(0, (sum, p) => sum + p.length);
                expect(reading.places, hasLength(count));
              }
            }
          }
        }
      }
      expect(matched, greaterThan(600));
    });

    test('offers the evening reading from four o’clock', () {
      expect(eveningAt(DateTime(2025, 1, 1, 9)), isFalse);
      expect(eveningAt(DateTime(2025, 1, 1, 15, 59)), isFalse);
      expect(eveningAt(DateTime(2025, 1, 1, 16)), isTrue);
    });
  });

  group('the page', () {
    Future<void> open(
      WidgetTester tester,
      DateTime now,
      List<Passage> picked,
    ) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                final passage = await Navigator.of(context).push<Passage>(
                  MaterialPageRoute(
                    builder: (_) =>
                        DailyLightScreen(now: now, light: Future.value(light)),
                  ),
                );
                if (passage != null) picked.add(passage);
              },
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    testWidgets('opens on the reading for the hour and turns the day', (
      tester,
    ) async {
      await open(tester, DateTime(2025, 1, 1, 8), []);
      expect(find.text('January 1'), findsOneWidget);
      expect(find.textContaining('This one thing I do'), findsOneWidget);
      await tester.tap(find.text('Evening'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('The Lord, he it is that doth go'),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('Day after'));
      await tester.pumpAndSettle();
      expect(find.text('January 2'), findsOneWidget);
      expect(find.text('Back to today'), findsOneWidget);
      await tester.tap(find.text('Back to today'));
      await tester.pumpAndSettle();
      expect(find.text('January 1'), findsOneWidget);
    });

    testWidgets('a place named in a reading opens that passage', (
      tester,
    ) async {
      final picked = <Passage>[];
      await open(tester, DateTime(2025, 1, 1, 8), picked);
      await tester.tap(find.text('Philippians 3:13,14'));
      await tester.pumpAndSettle();
      expect(picked.single.book, 65);
      expect(picked.single.chapter, 3);
      expect(picked.single.verse, 13);
    });
  });
}
