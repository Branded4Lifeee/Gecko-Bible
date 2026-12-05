import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/data/user_data.dart';
import 'package:gecko_bible/radio/directory.dart';
import 'package:gecko_bible/radio/radio_player.dart';
import 'package:gecko_bible/radio/radio_screen.dart';
import 'package:gecko_bible/radio/station.dart';
import 'package:gecko_bible/settings.dart';
import 'package:gecko_bible/shell.dart';
import 'package:gecko_bible/ui/backdrop.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart';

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

  Future<void> show(WidgetTester tester, Widget screen) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: screen));
    await tester.pumpAndSettle();
  }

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

    await tester.tap(find.text('Praise'));
    await tester.pump();
    expect(audio.calls.single, 'stream https://example.org/praise');
    audio.radio!('playing');
    await tester.pumpAndSettle();
    expect(find.byTooltip('Pause radio'), findsOneWidget);

    await tester.tap(find.byTooltip('Add Praise to favorites'));
    await tester.pumpAndSettle();
    expect(settings.radioFavorites.single.id, 'praise');
    expect(find.text('FAVORITES'), findsOneWidget);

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

  testWidgets('radio is on Today, plays on, and gives way to reading', (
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
    await tester.scrollUntilVisible(
      find.text('Radio'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Radio'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Praise'));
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
    await tester.scrollUntilVisible(
      find.text('Lists'),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Lists'));
    await tester.pumpAndSettle();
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
}
