import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/app.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/data/topics.dart';
import 'package:gecko_bible/data/user_data.dart';
import 'package:gecko_bible/settings.dart';
import 'package:gecko_bible/study/living_panel.dart';
import 'package:gecko_bible/study/topics_screen.dart';
import 'package:gecko_bible/ui/backdrop.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart';

import 'nav.dart';
import 'test_repository.dart';

void main() {
  late BibleRepository repository;
  setUpAll(() {
    Backdrop.animate = false;
    repository = openTestRepository();
  });
  tearDownAll(() => repository.close());

  TopicRepository topics() => repository.topics;

  group('the topics data', () {
    test('holds every subject, in alphabetical order', () {
      expect(topics().available, isTrue);
      expect(topics().all, hasLength(5322));
      final terms = [for (final topic in topics().all) topic.term];
      expect(terms.first, 'Aaron');
      final sorted = [...terms]
        ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
      expect(terms, orderedEquals(sorted));
    });

    test('searches by the start of a name before words inside it', () {
      final found = topics().search('faith');
      expect(found.map((topic) => topic.term), [
        'Faith',
        'Faithfulness',
        'Fight of Faith',
        'Unfaithfulness',
      ]);
      expect(topics().search('zzzz'), isEmpty);
      expect(topics().search('  '), hasLength(5322));
    });

    test('writes passages the way people say them', () {
      TopicPassage one(String text) => TopicPassage.parse(text);
      expect(one('7.12.13-12.15').label('Judges'), 'Judges 12:13-15');
      expect(one('19.2.12').label('Psalms'), 'Psalms 2:12');
      expect(one('1.1.26-2.3').label('Genesis'), 'Genesis 1:26-2:3');
      expect(one('23.7.0').label('Isaiah'), 'Isaiah 7');
      expect(one('2.20.5').target.verse, 5);
      expect(one('23.7.0').target.verse, isNull);
    });

    test('keeps the lines of a topic with their passages', () {
      final abdon = topics().named('abdon')!;
      final parts = topics().parts(abdon);
      expect(parts.first.text, startsWith('1. A judge of Israel'));
      final judge = parts.first.passages.single;
      expect(judge.book, 7);
      expect(judge.label('Judges'), 'Judges 12:13-15');
      // "Son of Micah" is 2 Chronicles 34:20, which the source mislabeled.
      final micah = parts.firstWhere((part) => part.text == '5. Son of Micah');
      expect(micah.passages.single.book, 14);
      expect(micah.passages.single.chapter, 34);
      // Lines under another one are set in.
      expect(
        topics().parts(topics().named('Faith')!).any((p) => p.depth == 1),
        isTrue,
      );
    });

    test('points to other subjects by name', () {
      final abdon = topics().parts(topics().named('Abdon')!);
      final see = abdon.firstWhere((part) => part.see.isNotEmpty);
      expect(see.see, ['Achbor']);
      expect(topics().named('Achbor'), isNotNull);
    });

    test('finds the subjects that speak of a verse', () {
      final love = topics().about(const Passage(58, 3, 16));
      expect(love.map((topic) => topic.term), containsAll(['Faith', 'Life']));
      final shepherd = topics().about(const Passage(19, 23, 1));
      expect(shepherd.map((topic) => topic.term), contains('Shepherd'));
      // A verse a subject does not name is not listed under it.
      final other = topics().about(const Passage(19, 23, 6));
      expect(other.length, lessThan(topics().all.length));
      expect(
        topics().about(const Passage(31, 1, 5)).map((topic) => topic.term),
        isNot(contains('Shepherd')),
      );
    });

    test('a theme is followed in the order of the books', () {
      final order = [for (final b in repository.books) b.id];
      TopicPart part(String refs) => TopicPart(
        depth: 0,
        text: '',
        see: const [],
        passages: [for (final r in refs.split(' ')) TopicPassage.parse(r)],
      );
      final steps = themeSteps([
        part('45.5.8 1.3.15 45.5.8'),
        part('1.2.16 1.2.17 1.2.19 1.2.18-2.20 1.3.0'),
      ], order);
      expect(
        [for (final s in steps) s.label('B')],
        ['B 2:16-20', 'B 3', 'B 3:15', 'B 5:8'],
      );
      expect(steps.last.book, 45);
      expect(stepVerses(steps[1], 24), [1, 2, 3, 4, 5, 6, 7, 8]);
      expect(stepVerses(steps.first, 25), [16, 17, 18, 19, 20]);
      // Every topic can be followed.
      for (final topic in topics().all.take(400)) {
        final all = themeSteps(topics().parts(topic), order);
        for (final s in all) {
          expect(order, contains(s.book));
        }
      }
    });

    test('every passage lies inside the book it names', () {
      for (final topic in topics().all) {
        for (final part in topics().parts(topic)) {
          for (final passage in part.passages) {
            final book = repository.book(passage.book);
            expect(passage.book, inInclusiveRange(1, 81), reason: topic.term);
            expect(
              passage.chapter,
              inInclusiveRange(1, book.chapters),
              reason: '${topic.term} ${passage.label(book.name)}',
            );
          }
        }
      }
    });
  });

  group('in the app', () {
    Future<void> start(WidgetTester tester) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({
        'book': 58,
        'chapter': 3,
        'showOriginal': false,
        'showArt': false,
      });
      await tester.pumpWidget(
        GeckoBibleApp(
          repository: repository,
          settings: Settings(await SharedPreferences.getInstance()),
          userData: UserData(sqlite3.openInMemory()),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('Study offers a topic and shows its passages', (tester) async {
      await start(tester);
      await openStudy(tester, 'Topics');
      expect(find.text('Search a subject'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'abdon');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Abdon'));
      await tester.pumpAndSettle();
      expect(find.text('Judges 12:13-15'), findsOneWidget);
      await tester.tap(find.text('Judges 12:13-15'));
      await tester.pumpAndSettle();
      // Back in the reader, on the verse that was chosen.
      expect(find.textContaining('Judges'), findsWidgets);
    });

    testWidgets('a topic can be followed passage by passage', (tester) async {
      await start(tester);
      await openStudy(tester, 'Topics');
      await tester.enterText(find.byType(TextField), 'covenant');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Covenant').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Follow this theme through the Bible'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Passage 1 of'), findsOneWidget);
      expect(find.text('GENESIS 2:16-17'), findsOneWidget);
      await tester.tap(find.text('Next ›'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Passage 2 of'), findsOneWidget);
      // Where the reader got to is kept for next time.
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Follow this theme through the Bible'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Passage 2 of'), findsOneWidget);
      await tester.tap(find.text('Read it in place'));
      await tester.pumpAndSettle();
      expect(find.byType(ThemeFollowScreen), findsNothing);
    });

    testWidgets('a verse lists the subjects that speak of it', (tester) async {
      final picked = <Passage>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: LivingPanel(
                repository: repository,
                passage: const Passage(58, 3, 16),
                userData: UserData(sqlite3.openInMemory()),
                onGo: picked.add,
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.widgetWithText(ChoiceChip, 'Topics'));
      await tester.pumpAndSettle();
      expect(find.text('Subjects that speak of this verse'), findsOneWidget);
      await tester.tap(find.widgetWithText(ActionChip, 'Faith'));
      await tester.pumpAndSettle();
      expect(find.text('General scriptures concerning'), findsOneWidget);
      await tester.tap(find.text('2 Samuel 22:31'));
      await tester.pumpAndSettle();
      expect(picked.single.book, 10);
      expect(picked.single.chapter, 22);
      expect(picked.single.verse, 31);
    });

    testWidgets('a verse no subject speaks of has no Topics tab', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: LivingPanel(
                repository: repository,
                passage: const Passage(31, 1, 5),
                userData: UserData(sqlite3.openInMemory()),
                onGo: (_) {},
              ),
            ),
          ),
        ),
      );
      expect(repository.topics.about(const Passage(31, 1, 5)), isEmpty);
      expect(find.widgetWithText(ChoiceChip, 'Topics'), findsNothing);
    });
  });
}
