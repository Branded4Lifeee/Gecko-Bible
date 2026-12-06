import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/art/art_content.dart';
import 'package:gecko_bible/art/art_places.dart';
import 'package:gecko_bible/art/art_screen.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/stories/picture_store.dart';
import 'package:gecko_bible/stories/stories_screen.dart';
import 'package:gecko_bible/stories/story_data.dart';
import 'package:gecko_bible/study/paths_content.dart';
import 'package:gecko_bible/ui/backdrop.dart';

import 'test_repository.dart';
import 'voice_test.dart' show FakeSpeech;

/// A "pictures" release with one story of two pictures.
class FakePictures {
  static final _parts = [
    utf8.encode('first picture'),
    utf8.encode('second one'),
  ];
  static final _whole = [..._parts[0], ..._parts[1]];
  static final _pack = [...List.filled(7, 0), ..._whole];

  var published = true;
  var online = true;
  var damaged = false;
  final asked = <String>[];

  Future<Uint8List?> fetch(
    Uri address, {
    int? from,
    int? length,
    void Function(int received, int? total)? onProgress,
  }) async {
    final name = address.pathSegments.last;
    asked.add(name);
    expect(address.path, contains('/releases/download/pictures-1/'));
    if (!online) throw const SocketException('offline');
    if (!published) return null;
    if (name == 'stories.json') {
      return utf8.encode(
        jsonEncode({
          'v': 1,
          'asset': 'stories.pack',
          'items': {
            '01': {
              'at': 7,
              'parts': [for (final part in _parts) part.length],
              'sha256': sha256.convert(_whole).toString(),
            },
          },
        }),
      );
    }
    final part = Uint8List.fromList(_pack.sublist(from!, from + length!));
    if (damaged) part[0] ^= 1;
    return part;
  }
}

String? place(Passage? passage) => passage == null
    ? null
    : '${passage.book} ${passage.chapter} ${passage.verse}';

void main() {
  late BibleRepository repository;
  late Stories stories;
  setUpAll(() {
    Backdrop.animate = false;
    repository = openTestRepository();
    stories = Stories.read(File('assets/stories.json').readAsStringSync());
  });
  tearDownAll(() => repository.close());

  test('every story has words, a small picture and a place to read on', () {
    expect(stories.all, hasLength(50));
    for (final story in stories.all) {
      expect(story.frames, isNotEmpty, reason: story.id);
      expect(story.frames.every((words) => words.isNotEmpty), isTrue);
      expect(File(story.thumbnail).existsSync(), isTrue, reason: story.id);
      expect(
        firstPassage(repository, story.from),
        isNotNull,
        reason: '${story.id}: ${story.from}',
      );
    }
  });

  test('the story books hold every story once, each with a cover', () {
    expect([
      for (final book in storyBooks) ...book.of(stories.all),
    ], stories.all);
    for (final book in storyBooks) {
      expect(File(book.cover).existsSync(), isTrue, reason: book.title);
    }
  });

  test('every engraving has its pictures and a passage that exists', () {
    expect(engravings, hasLength(100));
    for (final (index, art) in engravings.indexed) {
      final where = '${art.key}: ${art.passage}';
      expect(art.number, index + 1);
      expect(File(art.thumbnail).existsSync(), isTrue, reason: where);
      if (art.hero case final hero?) {
        expect(File(hero).existsSync(), isTrue, reason: where);
      }
      expect(readingVerses(repository, art.passage), isNotEmpty, reason: where);
      // It stands beside the first verse it pictures.
      final place = placeOf(repository, art)!;
      expect(
        artAt(
          repository,
          Passage(place.book, place.chapter, place.from),
        ).map((each) => each.art),
        contains(art),
        reason: where,
      );
    }
  });

  test('the app and the tool that makes its pictures agree', () {
    final tool = File('tool/build_pictures.py').readAsStringSync();
    final heroes = RegExp(
      r'^HEROES = \(([^)]*)\)',
      multiLine: true,
    ).firstMatch(tool)![1]!.split(',').map((each) => int.parse(each.trim()));
    expect(heroes.toSet(), heroNumbers);
    final list = tool.substring(tool.indexOf('ENGRAVINGS = ('));
    final entries = RegExp(r'\("([^"]+)", "([^"]+)"\),')
        .allMatches(list.substring(0, list.indexOf('\n)')))
        .map((match) => '${match[1]}, ${match[2]}');
    expect(entries.toList(), [
      for (final art in engravings) '${art.title}, ${art.passage}',
    ]);
  });

  test('where a story is told from is understood', () {
    String? first(String from) => place(firstPassage(repository, from));
    expect(first('A Bible story from: Genesis 1-2'), '1 1 null');
    expect(first('A Bible story from: Exodus 16-17; Numbers 10'), '2 16 null');
    expect(first('A Bible story from: Psalm 23'), '19 23 null');
    expect(first('A Bible story from: nowhere at all'), isNull);
  });

  group('the pictures on the phone', () {
    late Directory folder;
    late FakePictures release;
    late PictureStore store;
    setUp(() {
      folder = Directory.systemTemp.createTempSync('pictures');
      release = FakePictures();
      store = PictureStore(folder: () async => folder, fetch: release.fetch);
    });
    tearDown(() => folder.deleteSync(recursive: true));

    Matcher says(String words) => throwsA(
      isA<PictureProblem>().having(
        (problem) => problem.message,
        'message',
        contains(words),
      ),
    );

    test('are fetched once and kept', () async {
      expect(await store.kept(PictureSet.stories, '01'), isNull);
      final files = await store.item(PictureSet.stories, '01');
      expect(
        [for (final file in files) file.readAsStringSync()],
        ['first picture', 'second one'],
      );
      expect(release.asked, ['stories.json', 'stories.pack']);

      release.online = false;
      expect(await store.item(PictureSet.stories, '01'), hasLength(2));
      expect(release.asked, hasLength(2));
      expect((await store.onPhone(PictureSet.stories)).items, 1);

      await store.remove(PictureSet.stories);
      expect(await store.kept(PictureSet.stories, '01'), isNull);
      expect((await store.onPhone(PictureSet.stories)).bytes, 0);
    });

    test('downloading the lot says how far along it is', () async {
      final seen = <String>[];
      await store.all(
        PictureSet.stories,
        onProgress: (done, total) => seen.add('$done of $total'),
      );
      expect(seen, ['1 of 1']);
    });

    test('say plainly what went wrong, and keep nothing bad', () async {
      release.published = false;
      await expectLater(
        store.item(PictureSet.stories, '01'),
        says("aren't ready"),
      );
      release
        ..published = true
        ..online = false;
      await expectLater(
        store.item(PictureSet.stories, '01'),
        says('Check your connection'),
      );
      release
        ..online = true
        ..damaged = true;
      await expectLater(store.item(PictureSet.stories, '01'), says('damaged'));
      expect(await store.kept(PictureSet.stories, '01'), isNull);
    });
  });

  group('on a small phone with large words', () {
    /// Returns what the page was closed with.
    Future<List<Passage?>> show(WidgetTester tester, Widget screen) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final closed = <Passage?>[];
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(1.6)),
            child: child!,
          ),
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async => closed.add(
                await Navigator.of(
                  context,
                ).push<Passage>(MaterialPageRoute(builder: (_) => screen)),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      return closed;
    }

    Future<void> press(WidgetTester tester, Finder finder) async {
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    const short = Story('01', 'The Creation', 'A Bible story from: Genesis 1', [
      'This is how God made everything in the beginning.',
      'Then God said, "Let there be light!"',
    ]);

    testWidgets('a story is read aloud page by page, then leads to the Bible', (
      tester,
    ) async {
      final speech = FakeSpeech();
      var quieted = 0;
      final closed = await show(
        tester,
        StoryScreen(
          repository: repository,
          stories: const [short],
          index: 0,
          speech: speech,
          beforeSpeaking: () => quieted++,
        ),
      );
      expect(find.text('Page 1 of 2'), findsOneWidget);

      await press(tester, find.text('Read to me'));
      expect(quieted, 1);
      expect(speech.said, [short.frames[0]]);
      speech.onWord!(0, 4);
      await tester.pump();
      speech.finish();
      await tester.pumpAndSettle();
      expect(speech.said, short.frames);
      expect(find.text('Page 2 of 2'), findsOneWidget);

      speech.finish();
      await tester.pumpAndSettle();
      expect(find.text('Read to me'), findsOneWidget);
      await press(tester, find.text('Read it in the Bible'));
      expect(closed.map(place), ['1 1 null']);
    });

    testWidgets('turning the page by hand reads the new page', (tester) async {
      final speech = FakeSpeech();
      await show(
        tester,
        StoryScreen(
          repository: repository,
          stories: const [short],
          index: 0,
          speech: speech,
        ),
      );
      await press(tester, find.text('Read to me'));
      await press(tester, find.byTooltip('Next page'));
      expect(speech.said, short.frames);
      await press(tester, find.text('Stop'));
      expect(find.text('Read to me'), findsOneWidget);
    });

    testWidgets('a story book lists its stories and opens one', (tester) async {
      await show(
        tester,
        StoryBookScreen(
          repository: repository,
          book: storyBooks[1],
          stories: stories,
        ),
      );
      final ninth = stories.all[8].title;
      await tester.scrollUntilVisible(
        find.text(ninth),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      await press(tester, find.text(ninth));
      expect(
        find.text('Page 1 of ${stories.all[8].frames.length}'),
        findsOneWidget,
      );
    });

    testWidgets('an engraving leads to the verses it pictures', (tester) async {
      final closed = await show(
        tester,
        ArtScreen(repository: repository, art: engraving(1)),
      );
      expect(find.textContaining('Gustave Doré'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Open in the reader'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      await press(tester, find.text('Open in the reader'));
      expect(closed.map(place), ['1 2 18']);
    });
  });
}
