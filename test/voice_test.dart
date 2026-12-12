import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/app.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/data/user_data.dart';
import 'package:gecko_bible/settings.dart';
import 'package:gecko_bible/ui/backdrop.dart';
import 'package:gecko_bible/voice/audio.dart';
import 'package:gecko_bible/voice/listen_screen.dart';
import 'package:gecko_bible/voice/lyric_text.dart';
import 'package:gecko_bible/voice/mini_player.dart';
import 'package:gecko_bible/voice/original_speech.dart';
import 'package:gecko_bible/voice/player.dart';
import 'package:gecko_bible/voice/speech.dart';
import 'package:gecko_bible/voice/timings.dart';
import 'package:gecko_bible/voice/voice_store.dart';
import 'package:gecko_bible/voice/voices.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart';

import 'nav.dart';
import 'test_repository.dart';

/// A phone voice that says nothing until told it has finished.
class FakeSpeech implements Speech {
  final said = <String>[];
  Completer<void>? _saying;
  void Function(int, int)? onWord;
  double? speed;

  /// The language each thing was said in; null is English.
  final languages = <String?>[];

  /// Languages this phone has a voice for.
  final installed = <String>{'he-IL', 'el-GR'};

  @override
  Future<bool> canSpeak(String language) async => installed.contains(language);

  @override
  Future<void> speak(
    String text, {
    required double speed,
    PhoneVoice? voice,
    String? language,
    void Function(int start, int end)? onWord,
  }) {
    said.add(text);
    languages.add(language);
    this.speed = speed;
    this.onWord = onWord;
    return (_saying = Completer<void>()).future;
  }

  void finish() => _saying?.complete();

  @override
  Future<void> stop() async {
    final saying = _saying;
    _saying = null;
    if (saying != null && !saying.isCompleted) saying.complete();
  }

  @override
  Future<List<PhoneVoice>> voices() async => const [
    PhoneVoice('en-us-x-one', 'en-US'),
    PhoneVoice('en-gb-x-two', 'en-GB'),
  ];
}

class FakeAudio implements AudioOut {
  final calls = <String>[];
  String? path;
  var position = 0;
  var playing = false;
  void Function(String)? command;
  void Function(String)? radio;

  @override
  Future<void> load(
    String path, {
    required int startMs,
    required double speed,
    required String title,
    required String subtitle,
    required bool play,
  }) async {
    this.path = path;
    position = startMs;
    playing = play;
    calls.add('load $title, $subtitle, from $startMs at $speed');
  }

  @override
  Future<void> play() async {
    playing = true;
    calls.add('play');
  }

  @override
  Future<void> pause() async {
    playing = false;
    calls.add('pause');
  }

  @override
  Future<void> seek(int ms) async {
    position = ms;
    calls.add('seek $ms');
  }

  @override
  Future<void> setSpeed(double speed) async => calls.add('speed $speed');

  @override
  Future<void> stop() async {
    playing = false;
    calls.add('stop');
  }

  @override
  Future<AudioState?> state() async =>
      AudioState(position: position, duration: 60000, playing: playing);

  @override
  Future<void> hold({
    required String title,
    required String subtitle,
    required bool playing,
  }) async => calls.add('hold $title $playing');

  @override
  set onCommand(void Function(String command) listener) => command = listener;

  @override
  Future<void> stream(
    String url, {
    required String title,
    required String subtitle,
  }) async {
    playing = true;
    calls.add('stream $url');
  }

  @override
  set onRadio(void Function(String event) listener) => radio = listener;

  List<CarItem> car = const [];
  void Function(String id)? chosen;

  @override
  Future<void> carMenu(List<CarItem> items, {required String closed}) async =>
      car = items;

  @override
  set onCar(void Function(String id) listener) => chosen = listener;
}

/// The published files, as tool/voices writes them (test/fixtures).
class FakeReleases {
  FakeReleases({this.published = true});

  bool published;
  var online = true;
  var damaged = false;
  final asked = <String>[];

  Future<Uint8List?> fetch(
    Uri address, {
    int? from,
    int? length,
    void Function(int received, int? total)? onProgress,
  }) async {
    asked.add('${address.pathSegments.last} ${from ?? ''}'.trim());
    if (!online) throw const SocketException('offline');
    if (address.host == 'openbible.com') {
      return Uint8List.fromList(utf8.encode('a recording'));
    }
    if (!published) return null;
    final name = address.pathSegments.last;
    final bytes = File('test/fixtures/$name').readAsBytesSync();
    if (from == null) return bytes;
    final part = Uint8List.fromList(bytes.sublist(from, from + length!));
    if (damaged) part[0] ^= 1;
    return part;
  }
}

/// Files are really read and written, which takes as long as it takes: this
/// waits for the outcome rather than guessing how long that is.
Future<void> until(bool Function() done) async {
  for (var i = 0; i < 2000 && !done(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

void main() {
  late BibleRepository repository;
  setUpAll(() {
    Backdrop.animate = false;
    repository = openTestRepository();
  });
  tearDownAll(() => repository.close());

  late Directory folder;
  setUp(() => folder = Directory.systemTemp.createTempSync('voices'));
  tearDown(() {
    try {
      folder.deleteSync(recursive: true);
    } on FileSystemException {
      // The next chapter may still be arriving.
    }
  });

  Future<Settings> settings([Map<String, Object> saved = const {}]) async {
    SharedPreferences.setMockInitialValues(saved);
    return Settings(await SharedPreferences.getInstance());
  }

  VoiceStore store(FakeReleases releases) =>
      VoiceStore(folder: () async => folder, fetch: releases.fetch);

  Passage john3() => repository.reference('John 3')!;

  test('timings written by the tools are read letter for letter', () {
    final timings = ChapterTimings.read(
      File('test/fixtures/john3.times').readAsBytesSync(),
    );
    final verses = repository.chapter(john3());
    expect(timings.verses.map((v) => v.ord), [0, 1, 2]);
    for (final verse in timings.verses) {
      expect(verse.length, verses[verse.ord].english.runes.length);
      for (var i = 1; i < verse.length; i++) {
        expect(verse.times[i], greaterThanOrEqualTo(verse.times[i - 1]));
      }
      expect(verse.end, greaterThanOrEqualTo(verse.times.last));
    }
    final first = timings.verses.first;
    expect(first.start, 3000);
    expect(first.filled(0), 0);
    expect(first.filled(first.end), first.length);
    var last = 0.0;
    for (var ms = first.start; ms <= first.end; ms += 17) {
      final now = first.filled(ms);
      expect(now, greaterThanOrEqualTo(last));
      expect(now, lessThanOrEqualTo(first.length));
      last = now;
    }
    expect(timings.at(0)!.ord, 0);
    expect(timings.at(timings.verses[1].start)!.ord, 1);
    expect(timings.at(99999999)!.ord, 2);
  });

  test('men read what they recorded; a computer voice reads the rest', () {
    expect(Voice.barry.forBook('JHN'), Voice.barry);
    expect(Voice.barry.forBook('1EN'), Voice.michael);
    expect(Voice.emma.forBook('1EN'), Voice.emma);
    expect(Voice.phone.forBook('1EN'), Voice.phone);
    expect(Voice.byId('nobody'), Voice.phone);
    expect(recordedBooks.length, 66);
    expect(
      '${recordingAddress(Voice.barry, 'JHN', 3)}',
      'https://openbible.com/audio/hays/BSB_43_Jhn_003_H.mp3',
    );
    expect(
      '${recordingAddress(Voice.jordan, 'TIT', 1)}',
      'https://openbible.com/audio/gilbert/BSB_56_Tts_001_G.mp3',
    );
    expect(
      '${recordingAddress(Voice.bob, 'REV', 22)}',
      'https://openbible.com/audio/souer/BSB_66_Rev_022.mp3',
    );
    // Every one of the app's own 66 is known by its code.
    final codes = {for (final book in repository.books) book.code};
    expect(codes.containsAll(recordedBooks.keys), isTrue);
  });

  test('a computer voice is downloaded once and then works offline', () async {
    final releases = FakeReleases();
    final voices = store(releases);
    final first = await voices.chapter(Voice.hannah, 'JHN', 3);
    expect(first.sound.readAsStringSync(), 'sound-of-john-3');
    expect(first.timings!.verses, hasLength(3));
    expect(releases.asked, ['index.json', 'JHN.pack 0']);

    releases.online = false;
    final again = await store(releases).chapter(Voice.hannah, 'JHN', 3);
    expect(again.timings!.verses, hasLength(3));
    expect(await voices.kept(Voice.hannah), greaterThan(0));
    await voices.remove(Voice.hannah);
    expect(await voices.kept(Voice.hannah), 0);
  });

  test('damaged, missing and unreachable downloads are refused', () async {
    final releases = FakeReleases()..damaged = true;
    await expectLater(
      store(releases).chapter(Voice.hannah, 'JHN', 3),
      throwsA(isA<VoiceProblem>()),
    );
    expect(await store(releases).has(Voice.hannah, 'JHN', 3), isFalse);
    releases
      ..damaged = false
      ..published = false;
    await expectLater(
      store(releases).chapter(Voice.bella, 'JHN', 3),
      throwsA(
        isA<VoiceProblem>().having(
          (p) => p.message,
          'message',
          contains("isn't ready"),
        ),
      ),
    );
    releases.online = false;
    await expectLater(
      store(releases).chapter(Voice.barry, 'JHN', 3),
      throwsA(isA<VoiceProblem>()),
    );
  });

  test('a recording plays before its letters have been timed', () async {
    final releases = FakeReleases(published: false);
    final chapter = await store(releases).chapter(Voice.barry, 'JHN', 3);
    expect(chapter.sound.path, endsWith('3.mp3'));
    expect(chapter.timings, isNull);
  });

  test('the phone voice reads verse by verse and follows words', () async {
    final speech = FakeSpeech();
    var now = 0;
    final player = ReadingPlayer(
      repository: repository,
      settings: await settings({'keepReading': false}),
      speech: speech,
      clock: () => now,
    );
    final verses = repository.chapter(john3());
    unawaited(player.start(john3(), from: 34));
    await pumpEventQueue();
    expect(player.playing, isTrue);
    expect(speech.said, [verses[34].english]);

    speech.onWord!(4, 10);
    expect(player.filled(), 4);
    now += 100;
    expect(player.filled(), closeTo(5.8, 0.01));
    now += 5000;
    expect(player.filled(), 10, reason: 'never past the word being said');

    await player.pause();
    expect(player.state, PlayState.paused);
    expect(player.filled(), 10);
    unawaited(player.resume());
    await pumpEventQueue();
    expect(speech.said.last, verses[34].english);

    speech.finish();
    await pumpEventQueue();
    expect(player.current, 35);
    speech.finish();
    await pumpEventQueue();
    expect(player.state, PlayState.idle, reason: 'told to stop at the end');
  });

  test('the phone reads the Greek or Hebrew when asked', () async {
    final speech = FakeSpeech();
    final player = ReadingPlayer(
      repository: repository,
      settings: await settings({'keepReading': false, 'listenOriginal': true}),
      speech: speech,
    );
    final verses = repository.chapter(john3());
    unawaited(player.start(john3(), from: 15));
    await pumpEventQueue();
    expect(player.readingOriginal, isTrue);
    expect(player.originalName, 'Greek');
    // The letters of the English are not followed while the Greek is said.
    expect(player.followsLetters, isFalse);
    expect(speech.said.single, speakableOriginal(verses[15]));
    expect(speech.said.single, startsWith('ούτως'));
    expect(speech.languages.single, 'el-GR');
    expect(player.filled(), 0);
    player.stop();
    await pumpEventQueue();

    final hebrew = ReadingPlayer(
      repository: repository,
      settings: await settings({'keepReading': false, 'listenOriginal': true}),
      speech: speech,
    );
    unawaited(hebrew.start(const Passage(1, 1), from: 0));
    await pumpEventQueue();
    expect(hebrew.originalName, 'Hebrew');
    expect(speech.languages.last, 'he-IL');
    expect(speech.said.last, startsWith('בראשית'));
    hebrew.stop();
  });

  test(
    'without the phone voice, English is read and the reason given',
    () async {
      final speech = FakeSpeech()..installed.clear();
      final player = ReadingPlayer(
        repository: repository,
        settings: await settings({
          'keepReading': false,
          'listenOriginal': true,
        }),
        speech: speech,
      );
      unawaited(player.start(john3(), from: 15));
      await pumpEventQueue();
      expect(player.readingOriginal, isFalse);
      expect(player.problem, contains('no Greek voice yet'));
      expect(
        speech.said.single,
        repository.verseText(const Passage(58, 3, 16)),
      );
      expect(speech.languages.single, isNull);
      player.stop();
    },
  );

  test('where the book has no original, English is read as usual', () async {
    final speech = FakeSpeech();
    final player = ReadingPlayer(
      repository: repository,
      settings: await settings({'keepReading': false, 'listenOriginal': true}),
      speech: speech,
    );
    // 2 Esdras has no Greek.
    unawaited(player.start(const Passage(53, 1), from: 0));
    await pumpEventQueue();
    expect(player.readingOriginal, isFalse);
    expect(player.problem, isNull);
    expect(speech.languages.single, isNull);
    player.stop();
  });

  test('a list is read in its own order, a lone verse by itself', () async {
    final speech = FakeSpeech();
    final player = ReadingPlayer(
      repository: repository,
      settings: await settings(),
      speech: speech,
    );
    final psalm = repository.reference('Psalm 117')!;
    final verses = repository.chapter(psalm);
    unawaited(player.playAll([const Passage(58, 3, 16), psalm]));
    await pumpEventQueue();
    expect(player.queueAt, 0);
    expect(player.current, 15);
    expect(speech.said.single, repository.verseText(const Passage(58, 3, 16)));

    // One verse was asked for, so the psalm is next, not John 3:17.
    speech.finish();
    await pumpEventQueue();
    expect(player.queueAt, 1);
    expect(player.title, 'Psalms 117');
    expect(speech.said.last, verses.first.english);

    // Like start, these finish only when the reading does.
    unawaited(player.skipChapter(-1));
    await pumpEventQueue();
    expect(player.queueAt, 0);
    unawaited(player.skipChapter(1));
    await pumpEventQueue();
    for (var i = 0; i < verses.length; i++) {
      speech.finish();
      await pumpEventQueue();
    }
    expect(player.state, PlayState.idle, reason: 'the list is done');
    expect(player.queue, isNull);
  });

  test('a download follows its timings and carries on', () async {
    final audio = FakeAudio();
    var now = 0;
    final player = ReadingPlayer(
      repository: repository,
      settings: await settings({'voice': 'af_heart'}),
      speech: FakeSpeech(),
      store: store(FakeReleases()),
      audio: audio,
      clock: () => now,
    );
    await player.start(john3(), from: 1);
    expect(player.reader, Voice.hannah);
    expect(player.playing, isTrue);
    expect(player.followsLetters, isTrue);
    expect(audio.calls.single, 'load John 3, Hannah, from 8840 at 1.0');
    now += 500;
    expect(player.position, 9340);
    expect(player.filled(), greaterThan(0));

    audio.position = 22000;
    await player.look();
    expect(player.current, 2);

    await player.seekVerse(0);
    expect(audio.calls.last, 'seek 0', reason: 'the chapter is named again');
    await player.setSpeed(1.5);
    expect(audio.calls.last, 'speed 1.5');
    now += 1000;
    expect(player.position, 1500);

    audio.command!('pause');
    await pumpEventQueue();
    expect(player.state, PlayState.paused);
    audio.command!('play');
    await pumpEventQueue();
    expect(player.playing, isTrue);

    // John 4 is not among the test files, so the phone takes over, and says so.
    audio.command!('ended');
    await until(() => player.problem != null);
    expect(player.title, 'John 4');
    expect(player.reader, Voice.phone);
    expect(player.problem, contains('Your phone is reading instead.'));
    await player.stop();
    expect(player.active, isFalse);
    expect(audio.calls.last, 'stop');
  });

  group('on screen', () {
    late FakeSpeech speech;

    Future<Settings> open(
      WidgetTester tester, {
      Map<String, Object> saved = const {},
      FakeAudio? audio,
      VoiceStore? voices,
      Size size = const Size(390, 844),
      double textScale = 1,
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      speech = FakeSpeech();
      final kept = await settings(saved);
      kept.rememberPassage(john3());
      await tester.pumpWidget(
        GeckoBibleApp(
          repository: repository,
          settings: kept,
          userData: UserData(sqlite3.openInMemory()),
          speech: speech,
          audio: audio,
          voiceStore: voices,
        ),
      );
      await goTo(tester, 'Read');
      return kept;
    }

    /// The headphones over the chapter, then "Hear this chapter".
    Future<void> listen(WidgetTester tester) async {
      await tester.tap(find.byTooltip('Listen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hear this chapter'));
    }

    /// While something is being read the screen never stops moving.
    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 120));
      }
    }

    testWidgets('listening lights the verse and stays with the reader', (
      tester,
    ) async {
      await open(tester);
      await listen(tester);
      await settle(tester);
      final verses = repository.chapter(john3());
      expect(find.byType(ListenScreen), findsOneWidget);
      expect(find.text('John 3'), findsOneWidget);
      expect(find.text('Phone voice'), findsOneWidget);
      expect(speech.said, [verses.first.english]);
      LyricVerse lit() => tester.widget(find.byType(LyricVerse));
      expect(lit().text, verses.first.english);

      speech.onWord!(0, 5);
      await tester.pump(const Duration(milliseconds: 40));
      expect(lit().filled.value, greaterThanOrEqualTo(0));

      speech.finish();
      await settle(tester);
      expect(lit().text, verses[1].english);

      await tester.tap(find.byTooltip('Pause'));
      await settle(tester);
      expect(find.byTooltip('Play'), findsOneWidget);

      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(find.byType(ListenScreen), findsNothing);
      expect(find.text('John 3, Phone voice'), findsOneWidget);

      // It stays while reading goes on elsewhere, until closed.
      await tester.tap(find.text('Explore'));
      await tester.pumpAndSettle();
      expect(find.byType(MiniPlayer), findsOneWidget);
      await tester.tap(find.byTooltip('Stop reading'));
      await tester.pumpAndSettle();
      expect(find.text('John 3, Phone voice'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the original is read, and shown under the English', (
      tester,
    ) async {
      await open(tester, saved: {'listenOriginal': true});
      await listen(tester);
      await settle(tester);
      final verses = repository.chapter(john3());
      expect(speech.languages.first, 'el-GR');
      expect(speech.said.first, speakableOriginal(verses.first));
      expect(find.text(verses.first.english), findsOneWidget);
      expect(find.text(verses.first.original!), findsOneWidget);
      expect(find.textContaining('Greek voice is reading'), findsOneWidget);
      speech.finish();
      await settle(tester);
      // The next verse is the one that stands out now.
      expect(find.text(verses[1].original!), findsOneWidget);
      expect(find.text(verses.first.original!), findsNothing);
      await tester.tap(find.byTooltip('Pause'));
      await settle(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the voice sheet chooses Hebrew and Greek', (tester) async {
      final kept = await open(tester);
      await listen(tester);
      await settle(tester);
      await tester.tap(find.text('Phone voice').first);
      await settle(tester);
      expect(find.text('Read the Hebrew and Greek'), findsOneWidget);
      expect(kept.listenOriginal, isFalse);
      await tester.tap(find.text('Read the Hebrew and Greek'));
      await settle(tester);
      expect(kept.listenOriginal, isTrue);
      // The reading starts again from the verse it was at, in Greek.
      expect(speech.languages.last, 'el-GR');
    });

    testWidgets('a newcomer picks a voice first', (tester) async {
      final audio = FakeAudio();
      final releases = FakeReleases();
      final kept = await open(tester, audio: audio, voices: store(releases));
      await listen(tester);
      await tester.pumpAndSettle();
      expect(find.text('Who reads'), findsOneWidget);
      for (final voice in Voice.choices) {
        await tester.scrollUntilVisible(
          find.widgetWithText(ListTile, voice.name),
          120,
          scrollable: find.byType(Scrollable).last,
        );
      }
      expect(audio.calls, isEmpty);
      await tester.scrollUntilVisible(
        find.widgetWithText(ListTile, 'Hannah'),
        -120,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.runAsync(() async {
        await tester.tap(find.widgetWithText(ListTile, 'Hannah'));
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      expect(kept.voice, 'af_heart');
      await tester.tapAt(const Offset(10, 10));
      // The files are really written, which needs real time.
      for (var i = 0; i < 1000 && audio.path == null; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
      await settle(tester);
      expect(audio.calls.first, startsWith('load John 3, Hannah'));
      expect(find.text('Hannah'), findsOneWidget);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Stop reading'));
      await tester.pumpAndSettle();
    });

    testWidgets('it fits a small phone with large writing', (tester) async {
      await open(tester, size: const Size(320, 640), textScale: 1.3);
      await listen(tester);
      await settle(tester);
      expect(tester.takeException(), isNull);
      for (final tip in ['Previous verse', 'Pause', 'Next verse', 'Speed']) {
        expect(
          tester.getRect(find.byTooltip(tip)).right,
          lessThanOrEqualTo(320),
        );
      }
      await tester.tap(find.byTooltip('Next verse'));
      await settle(tester);
      await tester.tap(find.byTooltip('Sleep timer'));
      await settle(tester);
      await tester.tap(find.text('Stop in 10 minutes'));
      await settle(tester);
      expect(find.byTooltip('10 min'), findsOneWidget);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Stop reading'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
