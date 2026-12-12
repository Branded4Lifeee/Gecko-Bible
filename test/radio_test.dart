import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/data/user_data.dart';
import 'package:gecko_bible/radio/directory.dart';
import 'package:gecko_bible/radio/klove.dart';
import 'package:gecko_bible/radio/radio_player.dart';
import 'package:gecko_bible/radio/radio_screen.dart';
import 'package:gecko_bible/radio/station.dart';
import 'package:gecko_bible/settings.dart';
import 'package:gecko_bible/shell.dart';
import 'package:gecko_bible/ui/backdrop.dart';
import 'package:gecko_bible/voice/car.dart';
import 'package:gecko_bible/voice/mini_player.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart';

import 'nav.dart';
import 'test_repository.dart';
import 'voice_test.dart' show FakeAudio, FakeSpeech;

Map<String, Object> entry(
  String id, {
  String? name,
  String? url,
  String tags = 'christian,worship',
  String language = 'english',
  int clicks = 1,
}) => {
  'stationuuid': id,
  'name': name ?? 'Station $id',
  'url_resolved': url ?? 'https://example.org/$id',
  'codec': 'MP3',
  'bitrate': 128,
  'countrycode': 'US',
  'language': language,
  'tags': tags,
  'lastcheckok': 1,
  'clickcount': clicks,
};

/// A directory of three stations, noting what was asked of it.
class FakeDirectory {
  final asked = <Uri>[];
  var online = true;

  RadioDirectory get directory => RadioDirectory(
    servers: () async => ['one.example', 'two.example'],
    get: (address) async {
      asked.add(address);
      if (!online || address.host == 'down.example') {
        throw const SocketException('offline');
      }
      return jsonEncode(switch (address.queryParameters['tag']) {
        'christian' => [
          entry('praise', name: 'Praise', clicks: 9),
          entry('lieder', name: 'Lieder', language: 'german', clicks: 5),
        ],
        'hymn' => [entry('hymns', name: 'Old Hymns', tags: 'hymns')],
        // The same station under another tag.
        'worship' => [entry('praise', name: 'Praise', clicks: 9)],
        _ => const [],
      });
    },
  );
}

/// K-LOVE's page, standing still.
class FakePage implements WebPage {
  FakePage(this.address);

  final Uri address;
  var pages = 0;
  var closed = false;

  @override
  Widget view() => const Text('their player');

  @override
  Future<bool> back() async {
    if (pages == 0) return false;
    pages--;
    return true;
  }

  @override
  Future<void> close() async => closed = true;
}

/// Opens the radio from the headphones over a chapter.
Future<void> behindHeadphones(WidgetTester tester) async {
  await goTo(tester, 'Read');
  await tester.tap(find.byTooltip('Listen'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Christian radio'));
  await tester.pumpAndSettle();
}

/// Scrolls the radio page until a station (or K-LOVE) can be pressed, then
/// presses it. [up] looks above where the page is now.
Future<void> pressStation(
  WidgetTester tester,
  String name, {
  bool up = false,
}) async {
  await tester.scrollUntilVisible(
    find.text(name),
    up ? -100 : 100,
    scrollable: find.byType(Scrollable).last,
  );
  await tester.tap(find.text(name));
}

void main() {
  late BibleRepository repository;
  setUpAll(() {
    Backdrop.animate = false;
    repository = openTestRepository();
  });
  tearDownAll(() => repository.close());

  Future<Settings> newSettings() async {
    SharedPreferences.setMockInitialValues({});
    return Settings(await SharedPreferences.getInstance());
  }

  Future<void> show(WidgetTester tester, Widget screen) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: screen));
    await tester.pumpAndSettle();
  }

  Station station(String id) => Station.fromDirectory(entry(id))!;

  test('only secure, working Christian music stations are listed', () {
    final good = Station.fromDirectory(entry('a'))!;
    expect(good.detail, 'US · MP3 128k · 58 MB/hour');
    expect(good.english, isTrue);
    expect(good.isA(RadioKind.worship), isTrue);
    expect(good.isA(RadioKind.hymns), isFalse);
    expect(Station.fromJson(good.toJson())!.url, good.url);

    expect(Station.fromDirectory(entry('b', url: 'http://a.example')), isNull);
    expect(Station.fromDirectory({...entry('c'), 'lastcheckok': 0}), isNull);
    expect(Station.fromDirectory(entry('d', tags: 'christian,talk')), isNull);
    // Talk with music in it stays.
    expect(
      Station.fromDirectory(entry('e', tags: 'christian,talk,worship')),
      isNotNull,
    );
    expect(Station.fromDirectory(entry('f', tags: 'worship,bhajan')), isNull);
    expect(Station.fromDirectory('nonsense'), isNull);
  });

  test('stations are sorted into every style', () {
    Set<RadioKind> of(String tags, [String name = 'A station']) =>
        Station.fromDirectory(
          entry('x', name: name, tags: tags),
        )!.kinds.difference({RadioKind.all});

    expect(of('christian rock'), {RadioKind.rock});
    expect(of('christian,metalcore'), {RadioKind.rock});
    expect(of('christian rap'), {RadioKind.rap});
    expect(of('christian,hip-hop'), {RadioKind.rap});
    expect(of('holy hip hop'), {RadioKind.rap});
    expect(of('southern gospel'), {RadioKind.gospel, RadioKind.country});
    expect(of('christian,country'), {RadioKind.country});
    expect(of('christian,reggae'), {RadioKind.reggae});
    expect(of('christian,instrumental'), {RadioKind.instrumental});
    expect(of('christian,children'), {RadioKind.kids});
    expect(of('ccm'), {RadioKind.contemporary});
    // A name says it where the tags don't.
    expect(of('christian', 'ChristianHardRock.Net'), {RadioKind.rock});
    expect(of('christian', 'Holy Hip Hop Radio'), {RadioKind.rap});
    // A word inside another word, or a church's name, says nothing.
    expect(of('christian,therapy', 'Solid Rock Church Radio'), isEmpty);
  });

  test('a station of unknown language and country is not hidden', () {
    final unknown = Station.fromDirectory({
      ...entry('x', language: ''),
      'countrycode': '',
    })!;
    expect(unknown.english, isTrue);
  });

  test("K-LOVE's window never hands anything to another app", () {
    expect(kloveAddress.toString(), 'https://listen.klove.com/');
    expect(staysInside('https://listen.klove.com/pop'), isTrue);
    expect(staysInside('about:blank'), isTrue);
    for (final away in [
      'http://listen.klove.com/',
      'intent://listen#Intent;end',
      'market://details?id=x',
      'tel:8005255683',
      'mailto:a@example.org',
      'nonsense',
    ]) {
      expect(staysInside(away), isFalse, reason: away);
    }
  });

  testWidgets('K-LOVE opens inside the app and plays on until something else '
      'is heard', (tester) async {
    final settings = await newSettings();
    final audio = FakeAudio();
    final pages = <FakePage>[];
    await show(
      tester,
      Shell(
        repository: repository,
        settings: settings,
        userData: UserData(sqlite3.openInMemory()),
        audio: audio,
        speech: FakeSpeech(),
        radioDirectory: FakeDirectory().directory,
        webPage: (address) {
          final page = FakePage(address);
          pages.add(page);
          return page;
        },
      ),
    );
    Future<void> openRadio() => behindHeadphones(tester);

    await openRadio();
    expect(find.widgetWithText(ChoiceChip, 'Hymns'), findsOneWidget);
    expect(
      find.widgetWithText(ChoiceChip, 'Rap & hip hop'),
      findsNothing,
      reason: 'there is none of it in this list',
    );
    await tester.tap(find.text('K-LOVE'));
    await tester.pumpAndSettle();
    expect(pages.single.address, kloveAddress);
    expect(find.text('their player'), findsOneWidget);

    // Back goes back a page of theirs first, then back to the app.
    pages.single.pages = 1;
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('their player'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('their player'), findsNothing);
    expect(find.text('K-LOVE · tap to open'), findsOneWidget);
    expect(pages.single.closed, isFalse, reason: 'it plays on');

    await tester.tap(find.text('K-LOVE · tap to open'));
    await tester.pumpAndSettle();
    expect(pages, hasLength(1), reason: 'the same page');
    await tester.tap(find.byTooltip('Back to the app'));
    await tester.pumpAndSettle();

    // A station takes over.
    await openRadio();
    await pressStation(tester, 'Praise');
    await tester.pump();
    await tester.pump();
    expect(pages.single.closed, isTrue);
    audio.radio!('playing');
    await tester.pumpAndSettle();

    // And K-LOVE takes over from a station.
    audio.calls.clear();
    await pressStation(tester, 'K-LOVE', up: true);
    await tester.pumpAndSettle();
    expect(audio.calls, ['stop']);
    expect(pages, hasLength(2));
    await tester.tap(find.text('Stop'));
    await tester.pumpAndSettle();
    expect(pages.last.closed, isTrue);
    expect(find.text('K-LOVE · tap to open'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the directory is asked for everything Christian', (
    tester,
  ) async {
    final fake = FakeDirectory();
    await tester.runAsync(fake.directory.christianStations);
    final christian = fake.asked.firstWhere(
      (a) => a.queryParameters['tag'] == 'christian',
    );
    expect(int.parse(christian.queryParameters['limit']!), 3000);
    expect(
      fake.asked.map((a) => a.queryParameters['tag']),
      containsAll(['gospel', 'worship', 'hymn', 'holy hip']),
    );
  });

  test('the directory merges its answers and tries another server', () async {
    final asked = <Uri>[];
    final directory = RadioDirectory(
      servers: () async => ['down.example', 'up.example'],
      get: (address) async {
        asked.add(address);
        if (address.host == 'down.example') {
          throw const SocketException('down');
        }
        return jsonEncode([
          entry('one', clicks: 1),
          entry('two', clicks: 7),
          // Entered twice, under another id.
          entry('copy', url: 'https://example.org/two'),
        ]);
      },
    );
    final found = await directory.christianStations();
    expect(found.map((s) => s.id), ['two', 'one']);
    expect(asked.last.path, '/json/stations/search');
    expect(asked.last.queryParameters['hidebroken'], 'true');

    asked.clear();
    await directory.chosen(found.first);
    expect(asked.single.toString(), 'https://up.example/json/url/two');
  });

  test('a station plays, is tried again, paused and passed on', () async {
    final audio = FakeAudio();
    final fake = FakeDirectory();
    var inUk = false;
    var hushed = 0;
    final radio = RadioPlayer(
      audio: audio,
      settings: await newSettings(),
      directory: fake.directory,
      blocked: () => inUk,
      beforePlay: () async => hushed++,
      patience: Duration.zero,
    );
    final a = station('a'), b = station('b');
    await radio.play(a, among: [a, b]);
    expect(hushed, 1, reason: 'reading aloud is stopped first');
    expect(audio.calls, ['stream ${a.url}']);
    expect(radio.state, RadioState.connecting);
    audio.radio!('playing');
    expect(radio.state, RadioState.playing);
    expect(radio.settings.radioLast!.id, 'a');

    audio.calls.clear();
    audio.radio!('pause');
    expect(radio.state, RadioState.paused);
    expect(audio.calls, ['pause']);
    // A late error from the stream that was hung up changes nothing.
    audio.radio!('error');
    expect(radio.state, RadioState.paused);
    audio.radio!('play');
    await pumpEventQueue();
    expect(audio.calls.last, 'stream ${a.url}');

    audio.radio!('next');
    await pumpEventQueue();
    expect(radio.station!.id, 'b');
    audio.radio!('next');
    await pumpEventQueue();
    expect(radio.station!.id, 'a', reason: 'round to the first again');

    // Lost: three more tries, then it says so.
    audio.calls.clear();
    for (var i = 0; i < 4; i++) {
      audio.radio!('error');
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(audio.calls.where((c) => c.startsWith('stream')), hasLength(3));
    expect(radio.state, RadioState.failed);
    expect(radio.problem, isNotNull);

    await radio.stop();
    expect(radio.active, isFalse);
    expect(audio.calls.last, 'stop');

    inUk = true;
    audio.calls.clear();
    await radio.play(a);
    expect(audio.calls, isEmpty);
    expect(radio.active, isFalse);
  });

  testWidgets('stations are chosen, starred, narrowed and hidden', (
    tester,
  ) async {
    final settings = await newSettings();
    final audio = FakeAudio();
    final fake = FakeDirectory();
    final radio = RadioPlayer(
      audio: audio,
      settings: settings,
      directory: fake.directory,
      blocked: () => false,
    );
    await show(
      tester,
      RadioScreen(radio: radio, settings: settings, repository: repository),
    );
    expect(find.text('Praise'), findsOneWidget);
    expect(find.text('Old Hymns'), findsOneWidget);
    expect(find.text('Lieder'), findsNothing, reason: 'English only');
    await tester.tap(find.text('English only'));
    await tester.pumpAndSettle();
    expect(find.text('Lieder'), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Hymns'));
    await tester.pumpAndSettle();
    expect(find.text('Praise'), findsNothing);
    await tester.tap(find.widgetWithText(ChoiceChip, 'All'));
    await tester.pumpAndSettle();

    await pressStation(tester, 'Praise');
    await tester.pump();
    expect(audio.calls.single, 'stream https://example.org/praise');
    audio.radio!('playing');
    await tester.pumpAndSettle();
    expect(find.byTooltip('Pause radio'), findsOneWidget);

    await tester.tap(find.byTooltip('Add Praise to favorites'));
    await tester.pumpAndSettle();
    expect(settings.radioFavorites.single.id, 'praise');
    expect(find.text('Favorites'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Lieder'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.longPress(find.text('Lieder'));
    await tester.pumpAndSettle();
    expect(find.text('Lieder'), findsNothing);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('Lieder'), findsOneWidget);

    // Tapping the one playing pauses it.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 2000));
    await tester.pumpAndSettle();
    audio.calls.clear();
    await tester.tap(find.text('Praise').first);
    await tester.pumpAndSettle();
    expect(audio.calls, ['pause']);
    expect(find.byTooltip('Play radio'), findsOneWidget);

    await tester.tap(find.byTooltip('Stop radio'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Play radio'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('without a connection it says so and tries again', (
    tester,
  ) async {
    final settings = await newSettings();
    final fake = FakeDirectory()..online = false;
    final radio = RadioPlayer(
      audio: FakeAudio(),
      settings: settings,
      directory: fake.directory,
      blocked: () => false,
    );
    await show(
      tester,
      RadioScreen(radio: radio, settings: settings, repository: repository),
    );
    expect(
      find.textContaining("Couldn't get the station list"),
      findsOneWidget,
    );
    fake.online = true;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Praise'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('in the United Kingdom nothing is asked for', (tester) async {
    final settings = await newSettings();
    final fake = FakeDirectory();
    repository.inUk = true;
    addTearDown(() => repository.inUk = false);
    await show(
      tester,
      RadioScreen(
        radio: RadioPlayer(
          audio: FakeAudio(),
          settings: settings,
          directory: fake.directory,
          blocked: () => repository.inUk,
        ),
        settings: settings,
        repository: repository,
      ),
    );
    expect(
      find.textContaining("Radio isn't offered in the United Kingdom"),
      findsOneWidget,
    );
    expect(fake.asked, isEmpty);
  });

  testWidgets('radio is with listening, plays on, and gives way to reading', (
    tester,
  ) async {
    final settings = await newSettings();
    final audio = FakeAudio();
    final speech = FakeSpeech();
    await show(
      tester,
      Shell(
        repository: repository,
        settings: settings,
        userData: UserData(sqlite3.openInMemory()),
        audio: audio,
        speech: speech,
        radioDirectory: FakeDirectory().directory,
      ),
    );
    await behindHeadphones(tester);
    await pressStation(tester, 'Praise');
    await tester.pump();
    audio.radio!('playing');
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Praise'), findsOneWidget, reason: 'the bar stays');
    expect(find.byTooltip('Pause radio'), findsOneWidget);

    // A list read aloud takes over.
    final data = tester.widget<Shell>(find.byType(Shell)).userData;
    final list = data.createList('One');
    data.addItem(list, const ListItem(58, 3, 16));
    await openMine(tester, 'Reading lists');
    await tester.tap(find.text('One'));
    await tester.pumpAndSettle();
    audio.calls.clear();
    await tester.tap(find.text('Listen to the list'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(audio.calls.first, 'pause', reason: 'the radio hangs up');
    expect(find.byTooltip('Pause radio'), findsNothing);
    speech.finish();
    await tester.pump(const Duration(seconds: 1));
  });

  test(
    'the car lists where you were, the day’s reading and kept stations',
    () async {
      final settings = await newSettings();
      expect(
        carItems(repository, settings, radio: true).map((item) => item.id),
        ['resume'],
      );
      settings.follow('john');
      settings.activePlan = 'john';
      settings.radioLast = station('a');
      settings.toggleFavorite(station('b'));
      final items = carItems(repository, settings, radio: true);
      expect(items.map((item) => item.id), [
        'resume',
        'today',
        'station:b',
        'station:a',
      ]);
      expect(items[1].subtitle, contains('John 1'));
      expect(
        carItems(repository, settings, radio: false).map((item) => item.id),
        ['resume', 'today'],
      );
    },
  );

  testWidgets('what is chosen in the car plays in the app', (tester) async {
    final settings = await newSettings();
    settings.radioLast = station('a');
    final audio = FakeAudio();
    await show(
      tester,
      Shell(
        repository: repository,
        settings: settings,
        userData: UserData(sqlite3.openInMemory()),
        audio: audio,
        speech: FakeSpeech(),
        radioDirectory: FakeDirectory().directory,
      ),
    );
    expect(audio.car.map((item) => item.id), ['resume', 'station:a']);

    audio.chosen!('station:a');
    await tester.pumpAndSettle();
    expect(audio.calls, contains('stream https://example.org/a'));

    audio.chosen!('resume');
    await tester.pumpAndSettle();
    expect(find.byType(MiniPlayer), findsOneWidget);
  });
}
