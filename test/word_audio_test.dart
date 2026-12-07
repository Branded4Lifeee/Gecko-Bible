import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/data/user_data.dart';
import 'package:gecko_bible/study/study_screen.dart';
import 'package:gecko_bible/voice/original_speech.dart';
import 'package:gecko_bible/voice/speech.dart';
import 'package:sqlite3/sqlite3.dart';

import 'test_repository.dart';

/// A phone that records what it is asked to say.
class _Phone implements Speech {
  final said = <(String, String?)>[];
  final installed = <String>{};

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

  group('what a phone voice is given', () {
    test('Hebrew has its points, accents and joins taken out', () {
      expect(
        speakableHebrew('בְּרֵאשִׁ֖ית בָּרָ֣א אֱלֹהִ֑ים'),
        'בראשית ברא אלהים',
      );
      // A maqaf joins two words; the voice must hear two.
      expect(speakableHebrew('אֶת־הַשָּׁמַ֖יִם׃'), 'את השמים');
      expect(speakableHebrew(''), '');
    });

    test('a verse offers its original only where it has one', () {
      final genesis = repository.chapter(const Passage(1, 1)).first;
      expect(speakableOriginal(genesis), startsWith('בראשית'));
      final john = repository.chapter(const Passage(58, 3))[15];
      expect(speakableOriginal(john), startsWith('ούτως'));
      expect(speechLanguage(genesis.language), 'he-IL');
      expect(speechLanguage(john.language), 'el-GR');
      expect(speechLanguage(OriginalLanguage.aramaic), 'he-IL');
      final esdras = repository.chapter(const Passage(53, 1)).first;
      expect(speakableOriginal(esdras), isNull);
    });
  });

  group('a single word', () {
    test('is said by the phone voice for its language', () async {
      final phone = _Phone()..installed.add('el-GR');
      final heard = await WordVoice(phone).say(
        text: 'οὕτως',
        language: OriginalLanguage.greek,
        guide: 'OO-tos  (houtōs)',
      );
      expect(heard, Heard.original);
      expect(phone.said, [('ούτως', 'el-GR')]);
    });

    test('is said as an English guide where the phone has no voice', () async {
      final phone = _Phone();
      final heard = await WordVoice(phone).say(
        text: 'בְּרֵאשִׁ֖ית',
        language: OriginalLanguage.hebrew,
        guide: 'beh-reh-SHEET',
      );
      expect(heard, Heard.guide);
      // In lower case, so a voice does not spell out the capitals.
      expect(phone.said, [('beh-reh-sheet', null)]);
    });
  });

  group('on the study page', () {
    Future<void> show(WidgetTester tester, Passage passage) async {
      tester.view.physicalSize = const Size(420, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: StudyScreen(
            repository: repository,
            passage: passage,
            userData: UserData(sqlite3.openInMemory()),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('Greek words come with a sound guide, as Hebrew ones do', (
      tester,
    ) async {
      await show(tester, const Passage(58, 3, 16));
      final words = find.byTooltip('Hear this word');
      expect(words, findsWidgets);
      expect(find.textContaining('OO-tos', findRichText: true), findsWidgets);
      expect(
        find.textContaining('ee-GAH-pee-sen', findRichText: true),
        findsWidgets,
      );
    });

    testWidgets('a word is heard when its speaker is tapped', (tester) async {
      final phone = _Phone()..installed.add('el-GR');
      final was = wordVoice.speech;
      wordVoice.speech = phone;
      addTearDown(() => wordVoice.speech = was);
      await show(tester, const Passage(58, 3, 16));
      await tester.ensureVisible(find.byTooltip('Hear this word').first);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Hear this word').first);
      await tester.pumpAndSettle();
      expect(phone.said, [('ούτως', 'el-GR')]);
    });

    testWidgets('a phone without the voice says so', (tester) async {
      final phone = _Phone();
      final was = wordVoice.speech;
      wordVoice.speech = phone;
      addTearDown(() => wordVoice.speech = was);
      await show(tester, const Passage(58, 3, 16));
      await tester.ensureVisible(find.byTooltip('Hear this word').first);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Hear this word').first);
      await tester.pumpAndSettle();
      expect(find.textContaining('no Greek voice yet'), findsOneWidget);
    });
  });

  group('the Apocrypha', () {
    test('has its Greek words found by their spelling', () {
      // Tobit 1:1 begins "Book of the words of Tobit".
      final words = repository.wordsAt(const Passage(40, 1, 1));
      expect(words, isNotEmpty);
      expect(words.first.text, 'ΒΙΒΛΟΣ');
      // "λόγων" is a form the New Testament has, so it has a meaning.
      final logon = words.firstWhere((word) => word.text == 'λόγων');
      expect(logon.strong, 'G3056');
      expect(logon.gloss, isNotEmpty);
      // A name the New Testament lacks has none, but is still a word.
      final tobit = words.firstWhere((word) => word.text.startsWith('Τωβὶτ'));
      expect(tobit.strong, isEmpty);
      expect(
        words.where((word) => word.strong.isNotEmpty).length,
        greaterThan(5),
      );
    });

    test('2 Esdras has no Greek to show', () {
      expect(repository.wordsAt(const Passage(53, 1, 1)), isEmpty);
    });

    test('the tagged books are untouched', () {
      expect(
        repository.wordsAt(const Passage(1, 1, 1)).length,
        repository.study.words(const Passage(1, 1, 1)).length,
      );
      expect(
        repository.wordsAt(const Passage(58, 3, 16)).length,
        greaterThan(10),
      );
    });

    testWidgets('Study shows them, with a note on how they were found', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(420, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: StudyScreen(
            repository: repository,
            passage: const Passage(40, 1, 1),
            userData: UserData(sqlite3.openInMemory()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Words'), findsOneWidget);
      expect(find.textContaining('matched by spelling'), findsOneWidget);
    });
  });
}
