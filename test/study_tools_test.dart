import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/data/study_share.dart';
import 'package:gecko_bible/data/user_data.dart';
import 'package:gecko_bible/data/word_diff.dart';
import 'package:gecko_bible/library/timeline_screen.dart';
import 'package:gecko_bible/reader/display_sheet.dart';
import 'package:gecko_bible/reading_font.dart';
import 'package:gecko_bible/settings.dart';
import 'package:gecko_bible/settings_scope.dart';
import 'package:gecko_bible/study/living_panel.dart';
import 'package:gecko_bible/study/mark_bar.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart';

import 'test_repository.dart';

void main() {
  late BibleRepository repository;
  setUpAll(() => repository = openTestRepository());
  tearDownAll(() => repository.close());

  Future<Settings> newSettings([Map<String, Object> stored = const {}]) async {
    SharedPreferences.setMockInitialValues(stored);
    return Settings(await SharedPreferences.getInstance());
  }

  group('where translations differ', () {
    test('the same words differ nowhere, whatever the capitals and commas', () {
      final found = differences(
        'For God so loved the world',
        'for God, so LOVED the world;',
      );
      expect(found.map((word) => word.$2), everyElement(isFalse));
      expect(found.map((word) => word.$1).first, 'for');
    });

    test('only the words that are not in the other wording are marked', () {
      final found = differences(
        'For God so loved the world, that he gave his only Son',
        'For God so loved the world, that he gave his only begotten Son',
      );
      expect(
        [
          for (final (word, differs) in found)
            if (differs) word,
        ],
        ['begotten'],
      );
    });

    test('a changed word, a moved word and a shorter text', () {
      expect([
        for (final (word, differs) in differences(
          'in the beginning God created',
          'in the beginning created God',
        ))
          if (differs) word,
      ], hasLength(1));
      expect(differences('a b c', ''), isNotEmpty);
      expect(differences('', 'one two').every((word) => word.$2), isTrue);
    });
  });

  group('studies on the website', () {
    test('every code on the page opens as a study with nothing skipped', () {
      final page = File('archive/website/studies.html').readAsStringSync();
      final codes = RegExp(r'gecko-study:[A-Za-z0-9_=-]+').allMatches(page);
      expect(codes.length, greaterThanOrEqualTo(8));
      for (final code in codes) {
        final found = readStudy(repository, code[0]!);
        expect(found.skipped, 0, reason: found.study.title);
        expect(found.study.entries, isNotEmpty);
        expect(found.study.kind, StudyKind.list);
        for (final entry in found.study.entries) {
          expect(
            repository.chapter(entry.start),
            isNotEmpty,
            reason:
                '${found.study.title}: ${studyEntryName(repository, entry)}',
          );
        }
      }
    });
  });

  group('reading comfort', () {
    test('the typeface and the spacing are kept', () async {
      final settings = await newSettings();
      expect(settings.readingFont, ReadingFont.classic);
      expect(settings.lineSpacing, 1);
      settings.readingFont = ReadingFont.clear;
      settings.lineSpacing = 1.3;
      expect(settings.readingFont, ReadingFont.clear);
      expect(settings.lineSpacing, 1.3);
      // A value from some other version is brought back into range.
      final odd = await newSettings({'lineSpacing': 9.0});
      expect(odd.lineSpacing, 1.3);
    });

    testWidgets('the reader asks for the typeface that was chosen', (
      tester,
    ) async {
      final settings = await newSettings({'readingFont': 'clear'});
      late String family;
      late double spacing;
      await tester.pumpWidget(
        SettingsScope(
          settings: settings,
          child: Builder(
            builder: (context) {
              family = readingFamily(context);
              spacing = readingSpacing(context);
              return const SizedBox();
            },
          ),
        ),
      );
      expect(family, 'AtkinsonHyperlegible');
      expect(spacing, 1);
      await tester.pumpWidget(
        Builder(
          builder: (context) {
            family = readingFamily(context);
            return const SizedBox();
          },
        ),
      );
      expect(family, 'Spectral');
    });

    testWidgets('the display sheet offers both and applies the choice', (
      tester,
    ) async {
      final settings = await newSettings();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: DisplaySheet(settings: settings)),
        ),
      );
      await tester.scrollUntilVisible(find.text('Easy to read'), 200);
      await tester.tap(find.text('Easy to read'));
      await tester.pump();
      expect(settings.readingFont, ReadingFont.clear);
      await tester.scrollUntilVisible(find.text('Roomy'), 200);
      await tester.tap(find.text('Roomy'));
      await tester.pump();
      expect(settings.lineSpacing, 1.15);
      await tester.scrollUntilVisible(find.text('Classic'), -200);
      await tester.tap(find.text('Classic'));
      await tester.pump();
      expect(settings.readingFont, ReadingFont.classic);
    });

    test('the font files are in the app and credited', () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      for (final file in [
        'AtkinsonHyperlegible-Regular.ttf',
        'AtkinsonHyperlegible-Italic.ttf',
        'AtkinsonHyperlegible-Bold.ttf',
        'AtkinsonHyperlegible-BoldItalic.ttf',
        'AtkinsonHyperlegible-OFL.txt',
      ]) {
        expect(pubspec, contains(file));
        expect(File('assets/fonts/$file').existsSync(), isTrue, reason: file);
      }
    });
  });

  testWidgets('words you have learned are marked and counted', (tester) async {
    final words = repository.wordsAt(const Passage(58, 3, 16));
    final strongs = [
      for (final word in words)
        if (word.strong.isNotEmpty) word.strong,
    ].toSet().toList();
    expect(strongs.length, greaterThan(3));
    final settings = await newSettings({
      // Two words in the top box, one only just met.
      'vocabCards':
          '${strongs[0]},5,9000;${strongs[1]},4,9000;${strongs[2]},1,9000',
    });
    await tester.pumpWidget(
      SettingsScope(
        settings: settings,
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: LivingPanel(
                repository: repository,
                passage: const Passage(58, 3, 16),
                userData: UserData(sqlite3.openInMemory()),
                onGo: (_) {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.widgetWithText(ChoiceChip, 'Words'));
    await tester.pumpAndSettle();
    expect(
      find.text('You know 2 of ${strongs.length} words here.'),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.check_circle), findsAtLeastNWidgets(2));
  });

  testWidgets('a verse can be reflected on and the answers join the note', (
    tester,
  ) async {
    final data = UserData(sqlite3.openInMemory());
    const passage = Passage(58, 3, 16);
    data.save(passage, const Mark(note: 'My first thought'));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MarkBar(
            userData: data,
            passage: passage,
            quote: 'For God so loved the world\n— John 3:16',
          ),
        ),
      ),
    );
    await tester.tap(find.byTooltip('Reflect on this verse'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'What does this say about God?'),
      'He gives',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'What will I do about it?'),
      'Give too',
    );
    await tester.tap(find.text('Add to my note'));
    await tester.pumpAndSettle();
    final note = data.mark(passage).note;
    expect(note, startsWith('My first thought\n\nReflection, '));
    expect(note, contains('What does this say about God? He gives'));
    expect(note, contains('What will I do about it? Give too'));
    expect(note, isNot(contains('about people')));
    // Saying nothing adds nothing.
    await tester.tap(find.byTooltip('Reflect on this verse'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add to my note'));
    await tester.pumpAndSettle();
    expect(data.mark(passage).note, note);
  });

  testWidgets('the timeline can keep its books as a list, oldest first', (
    tester,
  ) async {
    final data = UserData(sqlite3.openInMemory());
    await tester.pumpWidget(
      MaterialApp(
        home: TimelineScreen(repository: repository, userData: data),
      ),
    );
    await tester.tap(find.byTooltip('Make a reading list in this order'));
    await tester.pump();
    final list = data.lists().single;
    expect(list.name, 'In the order written');
    final dated = repository.books.where((book) => book.from != null).toList()
      ..sort((a, b) => (a.from! + a.to!).compareTo(b.from! + b.to!));
    expect(list.count, dated.length);
    final items = data.items(list.id);
    expect(items.every((item) => item.chapter == 0), isTrue);
    expect(items.first.book, dated.first.id);
    // Doing it again adds nothing.
    await tester.tap(find.byTooltip('Make a reading list in this order'));
    await tester.pump();
    expect(data.lists().single.count, dated.length);
    // Without somewhere to keep it the button is not there.
    await tester.pumpWidget(
      MaterialApp(home: TimelineScreen(repository: repository)),
    );
    expect(find.byTooltip('Make a reading list in this order'), findsNothing);
  });
}
