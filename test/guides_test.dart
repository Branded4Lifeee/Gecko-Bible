import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/data/guides.dart';
import 'package:gecko_bible/study/book_guide_screen.dart';
import 'package:gecko_bible/study/book_guides_screen.dart';

import 'test_repository.dart';

void main() {
  late BibleRepository repository;
  late BookGuides guides;

  setUpAll(() {
    repository = openTestRepository();
    guides = BookGuides.parse(File('assets/guides.json.gz').readAsBytesSync());
  });
  tearDownAll(() => repository.close());

  test('every book has a guide with all its parts', () {
    expect(guides.length, repository.books.length);
    for (final book in repository.books) {
      final guide = guides.of(book.code);
      expect(guide, isNotNull, reason: '${book.name} has no guide');
      expect(guide!.who, isNotEmpty, reason: book.name);
      expect(guide.about, isNotEmpty, reason: book.name);
      expect(guide.watch, isNotEmpty, reason: book.name);
    }
  });

  test('every outline and key verse points at real text', () {
    for (final book in repository.books) {
      final guide = guides.of(book.code)!;
      var last = (0, 0);
      for (final part in guide.parts) {
        final at = Passage(book.id, part.chapter, part.verse);
        expect(
          repository.chapter(at),
          isNotEmpty,
          reason: '${book.name} part ${part.label}',
        );
        if (part.verse != null) {
          expect(
            repository.verseText(at),
            isNotEmpty,
            reason: '${book.name} ${part.chapter}:${part.verse}',
          );
        }
        final here = (part.chapter, part.verse ?? 0);
        expect(
          here.$1 > last.$1 || (here.$1 == last.$1 && here.$2 >= last.$2),
          isTrue,
          reason: '${book.name} outline is out of order at ${part.label}',
        );
        last = here;
      }
      for (final verse in guide.verses) {
        expect(
          repository.verseText(
            Passage(book.id, verse.chapter, verse.verse ?? 1),
          ),
          isNotEmpty,
          reason: '${book.name} ${verse.chapter}:${verse.verse}',
        );
      }
    }
  });

  test('the guides keep to plain words', () {
    final banned = RegExp(r'\b(kids?|adults?)\b', caseSensitive: false);
    for (final book in repository.books) {
      final guide = guides.of(book.code)!;
      final words = [
        guide.who,
        guide.about,
        guide.watch,
        for (final part in guide.parts) part.label,
      ].join(' ');
      expect(banned.hasMatch(words), isFalse, reason: book.name);
    }
  });

  Future<void> until(WidgetTester tester, Finder finder) async {
    for (var i = 0; i < 200 && finder.evaluate().isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
      await tester.pump();
    }
    expect(finder, findsWidgets);
  }

  testWidgets('a guide shows the outline and opens the chosen part', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final genesis = repository.books.firstWhere((b) => b.code == 'GEN');
    Passage? went;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async =>
                  went = await openGuide(context, repository, genesis),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pump();
    await until(tester, find.text('Who wrote it, and when'));
    expect(find.textContaining('Tradition names Moses'), findsOneWidget);
    final part = find.text('Abraham and Sarah');
    await tester.ensureVisible(part);
    await tester.pump();
    await tester.tap(part);
    await tester.pumpAndSettle();
    expect(went?.book, genesis.id);
    expect(went?.chapter, 12);
  });

  testWidgets('the list narrows as you type and opens a guide', (tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(home: BookGuidesScreen(repository: repository)),
    );
    await tester.pump();
    expect(find.text('Genesis'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Thomas');
    await tester.pumpAndSettle();
    expect(find.text('Genesis'), findsNothing);
    expect(find.text('Gospel of Thomas'), findsOneWidget);
    await tester.ensureVisible(find.text('Gospel of Thomas'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gospel of Thomas'));
    await tester.pump();
    await until(tester, find.text('Who wrote it, and when'));
    expect(find.textContaining('Didymos Judas Thomas'), findsOneWidget);
  });
}
