import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/data/backup.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/data/flashcards.dart';
import 'package:gecko_bible/data/user_data.dart';
import 'package:gecko_bible/data/vocab.dart';
import 'package:gecko_bible/settings.dart';
import 'package:gecko_bible/study/learn_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart';

import 'test_repository.dart';

void main() {
  late BibleRepository repository;
  late Vocab vocab;

  setUpAll(() {
    repository = openTestRepository();
    vocab = Vocab.parse(File('assets/vocab.json.gz').readAsBytesSync());
  });
  tearDownAll(() => repository.close());

  group('the schedule', () {
    test('a right answer moves a word up and out, a wrong one back to one', () {
      final cards = Flashcards();
      expect(cards.isNew('G1'), isTrue);
      cards.answer('G1', knew: true, today: 100);
      expect(cards.of('G1')!.box, 1);
      expect(cards.of('G1')!.due, 101);
      cards.answer('G1', knew: true, today: 101);
      expect(cards.of('G1')!.box, 2);
      expect(cards.of('G1')!.due, 104);
      cards.answer('G1', knew: true, today: 104);
      cards.answer('G1', knew: true, today: 111);
      expect(cards.of('G1')!.box, 4);
      expect(cards.learned(['G1']), 1);
      cards.answer('G1', knew: true, today: 127);
      cards.answer('G1', knew: true, today: 162);
      expect(
        cards.of('G1')!.box,
        Flashcards.top,
        reason: 'it stops at the top',
      );
      cards.answer('G1', knew: false, today: 200);
      expect(cards.of('G1')!.box, 1);
      expect(cards.of('G1')!.due, 201);
      expect(cards.learned(['G1']), 0);
    });

    test('what is due comes longest overdue first, and new words in order', () {
      final cards = Flashcards()
        ..answer('A', knew: true, today: 10)
        ..answer('B', knew: true, today: 5)
        ..answer('C', knew: true, today: 20);
      const all = ['A', 'B', 'C', 'D', 'E', 'F'];
      expect(cards.due(all, 11), ['B', 'A']);
      expect(cards.due(all, 4), isEmpty);
      expect(cards.due(all, 100), ['B', 'A', 'C']);
      expect(cards.fresh(all, 2), ['D', 'E']);
      expect(cards.fresh(all, 10), ['D', 'E', 'F']);
      expect(cards.met(all), 3);
    });

    test('it saves and reads back, skipping anything damaged', () {
      final cards = Flashcards()
        ..answer('G0026', knew: true, today: 9000)
        ..answer('H0559', knew: false, today: 9000);
      final again = Flashcards.parse(cards.save());
      expect(again.of('G0026')!.box, 1);
      expect(again.of('G0026')!.due, 9001);
      expect(again.of('H0559')!.due, 9001);
      final odd = Flashcards.parse('x;,1,2;A,0,5;B,9,5;C,2,zz;D,2,40;;');
      expect(odd.met(['x', 'A', 'B', 'C', 'D']), 1);
      expect(odd.of('D')!.box, 2);
      expect(Flashcards.parse('').save(), isEmpty);
    });

    test('joining two schedules keeps the one that has come further', () {
      final mine = Flashcards.parse('A,3,50;B,1,10');
      final theirs = Flashcards.parse('A,2,70;B,4,90;C,1,5');
      final joined = mine.merged(theirs);
      expect(joined.of('A')!.box, 3);
      expect(joined.of('B')!.box, 4);
      expect(joined.of('C')!.box, 1);
    });

    test('a day changes at midnight where the reader is', () {
      final late = Flashcards.dayOf(DateTime(2026, 12, 8, 23, 59));
      final early = Flashcards.dayOf(DateTime(2026, 12, 9, 0, 1));
      expect(early, late + 1);
      expect(
        Flashcards.dayOf(DateTime(2026, 12, 8, 3)),
        Flashcards.dayOf(DateTime(2026, 12, 8, 21)),
      );
    });
  });

  group('the word lists', () {
    test('there are the letters and 120 words of each language', () {
      expect(vocab.greek.letters.length, 24);
      expect(vocab.hebrew.letters.length, 22);
      expect(vocab.greek.words.length, 120);
      expect(vocab.hebrew.words.length, 120);
      expect(vocab.greek.letters.first.name, 'alpha');
      expect(vocab.greek.letters.last.name, 'omega');
      expect(vocab.hebrew.letters.first.name, 'alef');
      expect(vocab.hebrew.letters.last.name, 'tav');
    });

    test('every word is in the dictionary, with a real count', () {
      for (final (language, hebrew) in [
        (vocab.greek, false),
        (vocab.hebrew, true),
      ]) {
        final seen = <String>{};
        var last = 1 << 30;
        for (final word in language.words) {
          expect(seen.add(word.strong), isTrue, reason: word.strong);
          expect(word.strong.startsWith(hebrew ? 'H' : 'G'), isTrue);
          expect(
            repository.study.lexicon(word.strong),
            isNotNull,
            reason: word.strong,
          );
          expect(word.gloss, isNotEmpty, reason: word.strong);
          expect(word.lemma, isNotEmpty, reason: word.strong);
          expect(word.uses, lessThanOrEqualTo(last), reason: 'most used first');
          expect(word.uses, greaterThan(90), reason: word.strong);
          last = word.uses;
        }
        for (final letter in language.letters) {
          expect(
            repository.study.lexicon(letter.strong),
            isNotNull,
            reason: letter.name,
          );
          expect(letter.sound, isNotEmpty, reason: letter.name);
        }
      }
    });

    test('each example word begins with its letter', () {
      String plain(String text) => String.fromCharCodes(
        text.runes.where(
          (r) => (r >= 0x5D0 && r <= 0x5EA) || r > 0x370 && r < 0x400,
        ),
      );
      for (final letter in vocab.hebrew.letters) {
        final first = plain(letter.word)[0];
        expect(
          first == letter.mark || first == letter.alternate,
          isTrue,
          reason: '${letter.name}: ${letter.word}',
        );
      }
      for (final letter in vocab.greek.letters) {
        // The word may start with a rough or smooth breathing on the letter.
        final first = letter.word.toLowerCase().runes.first;
        expect(first, isNot(0), reason: letter.name);
      }
    });

    test('the words keep to plain words', () {
      final banned = RegExp(
        r'\b(kids?|adults?|children)\b',
        caseSensitive: false,
      );
      for (final language in [vocab.greek, vocab.hebrew]) {
        final text = [
          for (final w in language.words) w.gloss,
          for (final l in language.letters) ...[l.sound, l.gloss, l.name],
        ].join(' ');
        expect(banned.hasMatch(text), isFalse);
      }
    });
  });

  Future<Settings> newSettings([String cards = '']) async {
    SharedPreferences.setMockInitialValues({
      if (cards.isNotEmpty) 'vocabCards': cards,
    });
    return Settings(await SharedPreferences.getInstance());
  }

  void smallPhone(WidgetTester tester) {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  testWidgets('a round: new words, a miss that comes back, then the end', (
    tester,
  ) async {
    smallPhone(tester);
    final settings = await newSettings();
    await tester.pumpWidget(
      MaterialApp(
        home: PracticeScreen(
          repository: repository,
          settings: settings,
          language: vocab.greek,
          hebrew: false,
          today: 9000,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Word 1 of 6'), findsOneWidget);
    expect(find.text('New'), findsOneWidget);
    expect(find.text('Knew it'), findsNothing);
    expect(find.text('Show the meaning'), findsOneWidget);

    // Miss the first word, then know the rest.
    final first = vocab.greek.words.first;
    await tester.tap(find.text('Show the meaning'));
    await tester.pumpAndSettle();
    expect(find.text(first.gloss), findsOneWidget);
    expect(
      find.text('Used ${first.uses} times in the Bible text'),
      findsOneWidget,
    );
    await tester.tap(find.text('Missed it'));
    await tester.pumpAndSettle();
    expect(
      find.text('Word 2 of 7'),
      findsOneWidget,
      reason: 'the miss comes back',
    );
    expect(Flashcards.parse(settings.vocabCards).of(first.strong)!.box, 1);

    for (var i = 0; i < 6; i++) {
      await tester.tap(find.text('Show the meaning'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Knew it'));
      await tester.pumpAndSettle();
    }
    expect(find.text('Round finished'), findsOneWidget);
    expect(find.textContaining('You knew 6 of 7 answers'), findsOneWidget);
    expect(find.textContaining('1 will come back soon'), findsOneWidget);
    final saved = Flashcards.parse(settings.vocabCards);
    expect(saved.met([for (final w in vocab.greek.words) w.strong]), 6);
    expect(saved.of(vocab.greek.words[1].strong)!.due, 9001);
    expect(find.text('Practice more'), findsOneWidget);

    // Another round brings six more new words, not the ones just met.
    await tester.tap(find.text('Practice more'));
    await tester.pumpAndSettle();
    expect(find.text('Word 1 of 6'), findsOneWidget);
    expect(find.text('New'), findsOneWidget);
    expect(find.text(vocab.greek.words[6].lemma), findsWidgets);
  });

  testWidgets('words that are due come before new ones', (tester) async {
    smallPhone(tester);
    final keys = [for (final w in vocab.hebrew.words.take(3)) w.strong];
    final settings = await newSettings(
      '${keys[0]},2,8990;${keys[1]},1,8999;${keys[2]},3,9500',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: PracticeScreen(
          repository: repository,
          settings: settings,
          language: vocab.hebrew,
          hebrew: true,
          today: 9000,
        ),
      ),
    );
    await tester.pumpAndSettle();
    // Two are due and six are new; the one resting until day 9500 is left out.
    expect(find.text('Word 1 of 8'), findsOneWidget);
    expect(find.text('New'), findsNothing);
    expect(find.text(vocab.hebrew.words[0].lemma), findsWidgets);
  });

  testWidgets('when everything is resting the round says so', (tester) async {
    smallPhone(tester);
    final settings = await newSettings(
      [for (final w in vocab.greek.words) '${w.strong},3,9005'].join(';'),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: PracticeScreen(
          repository: repository,
          settings: settings,
          language: vocab.greek,
          hebrew: false,
          today: 9000,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Nothing is due today'), findsOneWidget);
    expect(find.textContaining('due in 5 days'), findsOneWidget);
    expect(find.text('Practice more'), findsNothing);
  });

  testWidgets('the alphabet lists every letter with its name and sound', (
    tester,
  ) async {
    smallPhone(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: AlphabetScreen(
          repository: repository,
          language: vocab.hebrew,
          hebrew: true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('read from right to left'), findsOneWidget);
    expect(find.text('alef'), findsOneWidget);
    expect(find.text('tav'), findsOneWidget);
    expect(find.textContaining('used at the end of a word'), findsNWidgets(5));
  });

  testWidgets('the learn page shows how far each list has come', (
    tester,
  ) async {
    smallPhone(tester);
    final settings = await newSettings();
    await tester.pumpWidget(
      MaterialApp(
        home: LearnScreen(repository: repository, settings: settings),
      ),
    );
    for (
      var i = 0;
      i < 100 && find.text('The Greek alphabet').evaluate().isEmpty;
      i++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
      await tester.pump();
    }
    expect(find.text('The Greek alphabet'), findsOneWidget);
    expect(
      find.text('Start with the 120 words you will meet most'),
      findsNWidgets(2),
    );
    final keys = [for (final w in vocab.greek.words.take(3)) w.strong];
    final today = Flashcards.dayOf(DateTime.now());
    settings.vocabCards =
        '${keys[0]},4,${today + 10};${keys[1]},1,${today - 1};${keys[2]},1,$today';
    await tester.pumpAndSettle();
    expect(find.text('2 to review · 1 of 120 learned'), findsOneWidget);
  });

  test('the backup carries the practice and brings it back', () async {
    final settings = await newSettings('G0026,3,9100');
    final text = makeBackup(UserData(sqlite3.openInMemory()), settings);
    expect(jsonDecode(text)['vocab'], 'G0026,3,9100');
    final other = await newSettings('G0026,1,9001;G1,2,9050');
    restoreBackup(text, UserData(sqlite3.openInMemory()), other);
    final joined = Flashcards.parse(other.vocabCards);
    expect(joined.of('G0026')!.box, 3);
    expect(joined.of('G1')!.box, 2);
    final empty = await newSettings();
    expect(
      jsonDecode(makeBackup(UserData(sqlite3.openInMemory()), empty)),
      isNot(contains('vocab')),
    );
  });
}
