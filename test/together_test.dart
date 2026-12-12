import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/app.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/data/user_data.dart';
import 'package:gecko_bible/reader/reader_screen.dart';
import 'package:gecko_bible/reader/verse_tile.dart';
import 'package:gecko_bible/settings.dart';
import 'package:gecko_bible/ui/backdrop.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:gecko_bible/together/together.dart';

import 'nav.dart';
import 'test_repository.dart';

/// Made by the website's own code (web/src/lib/together/code.ts).
const webCode = 'ABCD-EFGH-JKMK';
const webId = '9ed8aba0c0915c7cadef6883f8d6a9ff';
const webLocked =
    'QjRUMcGznWFaPchHZcGcKe8pq0KpN1eUUl89/6gTPKCFiwOpE8yhZHGRcPJt8dS+buSuhPL6'
    'E+PLDJrCsE9eznOPnWakACs302QXn2JhkimCAq5mRmlp0DPYLcVSdbhMOg/eHio5';

/// A room on the server, kept in memory, as web/worker/together.ts runs it.
class FakeRoom {
  final lines = <int, FakeLine>{};
  var _ids = 0;

  Uint8List frame(int kind, int id, [List<int> body = const []]) {
    final out = Uint8List(5 + body.length);
    out[0] = kind;
    ByteData.sublistView(out).setUint32(1, id);
    out.setAll(5, body);
    return out;
  }

  Future<RoomLine> dial(String id) async {
    final line = FakeLine(this, ++_ids);
    lines[line.id] = line;
    line.out.add(frame(0, line.id, [lines.length]));
    for (final other in lines.values) {
      if (other != line) other.out.add(frame(3, line.id));
    }
    return line;
  }
}

class FakeLine implements RoomLine {
  FakeLine(this.room, this.id);
  final FakeRoom room;
  final int id;
  final out = StreamController<Object?>();
  @override
  Stream<Object?> get incoming => out.stream;
  @override
  int? get closeCode => null;
  @override
  void send(Object data) {
    if (data is! Uint8List) return;
    for (final other in room.lines.values) {
      if (other != this) other.out.add(room.frame(1, id, data));
    }
  }

  @override
  Future<void> close() async {
    room.lines.remove(id);
    for (final other in room.lines.values) {
      other.out.add(room.frame(2, id));
    }
    await out.close();
  }
}

void main() {
  test('the code and lock agree with the website', () {
    expect(parseRoomCode('abcd efgh jkmk'), webCode);
    final keys = roomKeys(webCode);
    expect(keys.id, webId);
    final p = unlockPresence(keys, base64.decode(webLocked))!;
    expect([p.name, p.book, p.chapter, p.verse], ['Sam', 43, 3, 16]);
    expect(p.marks, {16: 2});
    final again = unlockPresence(keys, lockPresence(keys, p))!;
    expect(again.marks, {16: 2});
    expect(
      unlockPresence(roomKeys(newRoomCode()), base64.decode(webLocked)),
      isNull,
    );
  });

  test('mistyped codes are caught', () {
    expect(
      () => parseRoomCode('ABCD-EFGH-JKMA'),
      throwsA(isA<RoomCodeException>()),
    );
    expect(() => parseRoomCode('ABCD'), throwsA(isA<RoomCodeException>()));
    expect(parseRoomCode(newRoomCode()), hasLength(14));
    expect(
      roomCodeFrom('https://branded4life.net/s/abcde12345#with=$webCode'),
      webCode,
    );
    expect(roomCodeFrom('John 3:16'), isNull);
  });

  test('two phones see where the other reads and their highlights', () async {
    final room = FakeRoom();
    final a = Together(dial: room.dial)..name = 'Ann';
    final b = Together(dial: room.dial)..name = 'Ben';
    a.share(43, 3, null, {16: 1});
    await a.join(webCode);
    b.share(43, 3, 16, {});
    await b.join(webCode);
    await Future<void>.delayed(const Duration(milliseconds: 400));
    expect(b.here(43, 3).single.presence.marks, {16: 1});
    expect(a.here(43, 3).single.name, 'Ben');
    expect(a.friends.single.initial, 'B');

    b.share(43, 4, null, {});
    await Future<void>.delayed(const Duration(milliseconds: 400));
    expect(a.moved, (43, 4, 'Ben'));

    b.leave();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(a.friends, isEmpty);
    a.leave();
  });

  testWidgets('the reader shows a friend’s highlights and turns with them', (
    tester,
  ) async {
    Backdrop.animate = false;
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = openTestRepository();
    addTearDown(repository.close);
    final john = repository.books.firstWhere((b) => b.code == 'JHN').id;
    SharedPreferences.setMockInitialValues({});
    final settings = Settings(await SharedPreferences.getInstance());
    final room = FakeRoom();
    together.dialer = room.dial;
    addTearDown(together.leave);
    await tester.pumpWidget(
      GeckoBibleApp(
        repository: repository,
        settings: settings,
        userData: UserData(sqlite3.openInMemory()),
      ),
    );
    await tester.pumpAndSettle();
    await goTo(tester, 'Read');
    tester
        .state<ReaderScreenState>(find.byType(ReaderScreen))
        .open(Passage(john, 3));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('With a friend'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start reading together'));
    await tester.pump(const Duration(seconds: 1));
    expect(together.code, hasLength(14));
    expect(find.text(together.code), findsOneWidget);
    await tester.tapAt(const Offset(200, 40));
    await tester.pumpAndSettle();

    final friend = Together(dial: room.dial)..name = 'Ruth';
    addTearDown(friend.leave);
    friend.share(john, 3, 16, {16: 2});
    await friend.join(together.code);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Reading together with Ruth'), findsOneWidget);
    final tile = tester.widget<VerseTile>(
      find.byWidgetPredicate((w) => w is VerseTile && w.verse.number == 16),
    );
    expect(tile.friendMarks, [('R', 2)]);
    // My page reached the friend too.
    expect(friend.here(john, 3), hasLength(1));

    friend.share(john, 4, null, {});
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    final now = tester.state<ReaderScreenState>(find.byType(ReaderScreen));
    expect([now.passage.book, now.passage.chapter], [john, 4]);
  });
}
