import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/study/aramaic_screen.dart';
import 'package:gecko_bible/study/greek_sound.dart';
import 'package:gecko_bible/voice/original_speech.dart';
import 'package:gecko_bible/voice/speech.dart';

import 'test_repository.dart';

class _Phone implements Speech {
  final said = <(String, String?)>[];
  final installed = <String>{'he-IL'};

  @override
  Future<bool> canSpeak(String language) async => installed.contains(language);

  @override
  Future<void> speak(
    String text, {
    required double speed,
    PhoneVoice? voice,
    String? language,
    void Function(int start, int end)? onWord,
  }) async => said.add((text, language));

  @override
  Future<void> stop() async {}

  @override
  Future<List<PhoneVoice>> voices() async => const [];
}

void main() {
  late BibleRepository repository;
  setUpAll(() => repository = openTestRepository());
  tearDownAll(() => repository.close());

  group('the words', () {
    test(
      'each is found in the verse that is named, as the Greek spells it',
      () {
        for (final word in jesusWords) {
          final at = repository.reference(word.reference);
          expect(at, isNotNull, reason: word.reference);
          final verse = repository
              .chapter(at!)
              .firstWhere((each) => each.number == at.verse);
          final greek = {
            for (final token in verse.original!.split(RegExp(r'\s+')))
              plainGreek(token),
          };
          for (final token in word.gospel.split(' ')) {
            expect(
              greek,
              contains(plainGreek(token)),
              reason: '${word.gospel} in ${word.reference}',
            );
          }
        }
      },
    );

    test('each has Aramaic, a guide and a meaning', () {
      for (final word in jesusWords) {
        expect(word.aramaic, matches(RegExp('^[א-ת ]+\$')));
        expect(word.guide, matches(RegExp(r'^[a-z \-]+$')), reason: word.guide);
        expect(word.meaning, isNotEmpty);
      }
    });

    test(
      'the Old Testament passages are found, and most are tagged Aramaic',
      () {
        for (final each in aramaicPassages) {
          final at = repository.reference(each.reference)!;
          final verses = repository.chapter(at);
          expect(verses, isNotEmpty, reason: each.reference);
          // Genesis 31:47 has both names in one verse, which the text keeps as
          // Hebrew, so it is only required to be found.
          if (at.book == 1) continue;
          expect(
            verses.any((verse) => verse.language == OriginalLanguage.aramaic),
            isTrue,
            reason: each.reference,
          );
        }
      },
    );
  });

  group('the screen', () {
    Future<Passage?> show(WidgetTester tester, {String? press}) async {
      tester.view.physicalSize = const Size(420, 2600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      Passage? picked;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async =>
                  picked = await Navigator.of(context).push<Passage>(
                    MaterialPageRoute(
                      builder: (_) => AramaicScreen(repository: repository),
                    ),
                  ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      if (press != null) {
        final button = find.text(press);
        await tester.scrollUntilVisible(button, 300);
        await tester.tap(button);
        await tester.pumpAndSettle();
      }
      return picked;
    }

    testWidgets('names his language and keeps to what is known', (
      tester,
    ) async {
      await show(tester);
      expect(find.text('Aramaic'), findsOneWidget);
      expect(find.textContaining('Nothing was recorded'), findsOneWidget);
      expect(find.text('Little girl, get up!'), findsOneWidget);
      expect(find.text('tah-lee-thah koom'), findsOneWidget);
    });

    testWidgets('a word opens at its verse in the reader', (tester) async {
      final picked = await show(tester, press: 'Read Mark 5:41');
      expect(picked?.book, 56);
      expect(picked?.chapter, 5);
      expect(picked?.verse, 41);
    });

    testWidgets('Daniel opens at its Aramaic', (tester) async {
      final picked = await show(tester, press: 'Daniel 2:4');
      expect(picked?.chapter, 2);
      expect(picked?.verse, 4);
    });

    testWidgets('the guide and the Hebrew voice can both be heard', (
      tester,
    ) async {
      final phone = _Phone();
      final was = wordVoice.speech;
      wordVoice.speech = phone;
      addTearDown(() => wordVoice.speech = was);
      await show(tester);
      await tester.tap(find.byTooltip('Hear the sound guide').first);
      await tester.pumpAndSettle();
      expect(phone.said.last, ('tah-lee-thah koom', null));
      await tester.tap(
        find.byTooltip("Hear it in your phone's Hebrew voice").first,
      );
      await tester.pumpAndSettle();
      expect(phone.said.last, ('טליתא קום', 'he-IL'));
    });
  });
}
