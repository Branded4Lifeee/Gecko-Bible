import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/data/backup.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/data/user_data.dart';
import 'package:gecko_bible/settings.dart';
import 'package:gecko_bible/sync/sync_code.dart';
import 'package:gecko_bible/sync/sync_merge.dart';
import 'package:gecko_bible/sync/sync_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart';

/// Made by the website's own code (web/src/lib/user/synccode.ts), so that the
/// phone and the site are known to agree.
const webCode = '0CA2A-DJ7B1-MQN2W-WNPZC-ZR7HN';
const webId = '7bd27e7ddca219a996be16c64dfe5cd3';
const webAuth = 'xFW5--beWHU0txjogKtsV966qaI48jm5mEOaheEH0ZQ';
const webLocked =
    'QjRMMZn3eba8TkzSN/6/+mM8wpzDfim0uLUF6MYOsYD9Tse2OZqryofN6FKesAOnj+ghQEac'
    'nW5HiglZ8q3Iiisso1quMGzA86z3yBVIksxAOuzFMn83wos26ofw+rC+DmjUEbeL8wcrufsm'
    'Scwh9ukzcDMVH2/40sH6THi5UT/SoNyri3FpLTj9BqLK7QlE0Ts=';
const webBackup =
    '{"geckoBible":1,"marks":[[43,3,16,1,true,"For God so loved"]]}';

/// The website's sync server (web/worker/sync.ts), kept in memory.
class FakeServer implements SyncServer {
  final copies = <String, (Uint8List, String, String)>{};
  final gone = <String>{};
  var _etags = 0;
  var puts = 0;

  /// Runs just before a PUT is answered, as another device might.
  Future<void> Function()? beforePut;

  @override
  Future<SyncReply> call(
    String method,
    String path, {
    required String auth,
    Map<String, String> headers = const {},
    List<int>? body,
  }) async {
    final id = path;
    if (gone.contains(id)) return (status: 410, body: <int>[], etag: null);
    final current = copies[id];
    if (current != null && current.$3 != syncHash(auth)) {
      return (status: 403, body: <int>[], etag: null);
    }
    switch (method) {
      case 'HEAD':
        return (status: current == null ? 404 : 200, body: <int>[], etag: null);
      case 'GET':
        if (current == null) return (status: 404, body: <int>[], etag: null);
        return (status: 200, body: current.$1, etag: current.$2);
      case 'PUT':
        final hook = beforePut;
        beforePut = null;
        await hook?.call();
        final now = copies[id];
        final ok = now == null
            ? headers['if-none-match'] == '*'
            : headers['if-match'] == now.$2;
        if (!ok) return (status: 412, body: <int>[], etag: null);
        puts++;
        final etag = '"${++_etags}"';
        copies[id] = (Uint8List.fromList(body!), etag, syncHash(auth));
        return (status: 200, body: <int>[], etag: etag);
      case 'DELETE':
        copies.remove(id);
        gone.add(id);
        return (status: 200, body: <int>[], etag: null);
    }
    return (status: 405, body: <int>[], etag: null);
  }
}

/// A browser on the website: its own work and base, joined the website's way.
class Browser {
  Browser(this.server, String code) : keys = deriveKeys(code);

  final FakeServer server;
  final SyncKeys keys;
  BackupData work = BackupData();
  BackupData base = BackupData();

  Future<void> sync() async {
    final got = await server.call('GET', keys.id, auth: keys.auth);
    final theirs = got.status == 404
        ? BackupData()
        : readBackup(unlock(keys, got.body).backup);
    final joined = mergeSync(base, work, theirs).data;
    if (got.status == 404 || !sameWork(joined, theirs)) {
      final sent = await server.call(
        'PUT',
        keys.id,
        auth: keys.auth,
        headers: got.status == 404
            ? {'if-none-match': '*'}
            : {'if-match': got.etag!},
        body: lock(keys, writeBackup(joined)),
      );
      expect(sent.status, 200);
    }
    work = readBackup(writeBackup(joined));
    base = readBackup(writeBackup(joined));
  }

  void edit(void Function(Map<String, Object?> data) change) {
    final data = jsonDecode(writeBackup(work)) as Map<String, Object?>;
    change(data);
    work = readBackup(jsonEncode(data));
  }
}

void main() {
  late UserData userData;
  late Settings settings;
  late FakeServer server;
  late Sync sync;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    settings = Settings(await SharedPreferences.getInstance());
    userData = UserData(sqlite3.openInMemory());
    server = FakeServer();
    sync = Sync(userData: userData, settings: settings, server: server);
  });
  tearDown(() {
    sync.dispose();
    userData.close();
  });

  group('the code', () {
    test('gives the same name, password and key as the website', () {
      final keys = deriveKeys(webCode);
      expect(keys.id, webId);
      expect(keys.auth, webAuth);
      final opened = unlock(keys, base64.decode(webLocked));
      expect(opened.backup, webBackup);
      expect(opened.at, 1765500000000);
    });

    test('locks what only the same code opens', () {
      final keys = deriveKeys(webCode);
      final locked = lock(keys, webBackup);
      expect(utf8.decode(locked.sublist(0, 4)), 'B4L1');
      expect(unlock(keys, locked).backup, webBackup);
      expect(
        () => unlock(deriveKeys(newCode()), locked),
        throwsA(isA<SyncCodeException>()),
      );
    });

    test('is read however it is typed, and mistakes are caught', () {
      final code = newCode();
      expect(code, matches(RegExp(r'^([0-9A-Z]{5}-){4}[0-9A-Z]{5}$')));
      expect(formatCode(parseCode(code)), code);
      expect(
        formatCode(parseCode(webCode.toLowerCase().replaceAll('-', ' '))),
        webCode,
      );
      expect(formatCode(parseCode('OCA2A-DJ7Bl-MQN2W-WNPZC-ZR7HN')), webCode);
      expect(
        () => parseCode('0CA2A-DJ7B1-MQN2W-WNPZC-ZR7HM'),
        throwsA(isA<SyncCodeException>()),
      );
      expect(() => parseCode('0CA2A'), throwsA(isA<SyncCodeException>()));
    });
  });

  group('joining', () {
    test('keeps both notes when both devices changed one', () {
      BackupData note(String text) => readBackup(
        jsonEncode({
          'geckoBible': 1,
          'marks': [
            [43, 3, 16, null, false, text],
          ],
        }),
      );
      final joined = mergeSync(note('Love'), note('Love!'), note('God'));
      expect(joined.conflicts, 1);
      expect((joined.data.marks.single['mark'] as Map)['note'], 'Love!\n\nGod');
    });

    test('takes a deletion made on one side only', () {
      final one = readBackup(
        jsonEncode({
          'geckoBible': 1,
          'marks': [
            [43, 3, 16, 2, false, ''],
          ],
        }),
      );
      final none = readBackup('{"geckoBible":1,"marks":[]}');
      expect(mergeSync(one, none, one).data.marks, isEmpty);
      expect(mergeSync(one, one, none).data.marks, isEmpty);
      // Nothing agreed yet: nothing is lost.
      expect(mergeSync(BackupData(), none, one).data.marks, hasLength(1));
    });
  });

  group('a phone and a browser', () {
    test('share their work both ways, deletions included', () async {
      userData.save(const Passage(43, 3, 16), const Mark(highlight: 1));
      userData.save(const Passage(1, 1, 1), const Mark(note: 'In the start'));
      userData.learn(const Passage(19, 23, 1));
      settings.addDaysRead('john', [0, 1]);
      await sync.turnOn();
      expect(sync.state, SyncState.done);
      expect(sync.code, isNotEmpty);

      final browser = Browser(server, sync.code);
      await browser.sync();
      expect(browser.work.marks, hasLength(2));
      expect(browser.work.memory, hasLength(1));
      expect(browser.work.plans['john'], [0, 1]);

      browser.edit((data) {
        (data['marks'] as List).add([45, 8, 28, null, true, 'All things']);
        data['marks'] = [
          for (final m in data['marks'] as List)
            if ((m as List)[0] != 1) m,
        ];
        data['prayers'] = [
          {
            'id': 'p1',
            'text': 'For my mother',
            'date': '2026-12-12',
            'answered': '',
            'note': '',
            'at': 5,
          },
        ];
        // A plan only the website has: the phone keeps it for the site.
        (data['plans'] as Map)['site.only'] = [3];
      });
      await browser.sync();

      await sync.syncNow();
      expect(sync.state, SyncState.done);
      expect(userData.mark(const Passage(1, 1, 1)).note, isEmpty);
      expect(userData.mark(const Passage(45, 8, 28)).bookmarked, isTrue);
      expect(prayersOf(settings).single['text'], 'For my mother');

      userData.save(const Passage(43, 3, 16), const Mark());
      settings.setDayRead('john', 2, true);
      await sync.syncNow();
      await browser.sync();
      expect(
        [for (final m in browser.work.marks) m['book']],
        [45],
        reason: 'the highlight taken off on the phone is gone on the site',
      );
      expect(browser.work.plans['john'], [0, 1, 2]);
      expect(browser.work.plans['site.only'], [3]);
      expect(browser.work.prayers, hasLength(1));
      expect(browser.work.memory, hasLength(1));
    });

    test('joining with a code adds the work on both sides', () async {
      final browser = Browser(server, newCode());
      browser.edit((data) {
        data['marks'] = [
          [43, 1, 1, 0, false, 'The Word'],
        ];
      });
      await browser.sync();

      userData.save(const Passage(43, 1, 2), const Mark(bookmarked: true));
      await sync.turnOn(browser.keys.code.toLowerCase());
      expect(sync.state, SyncState.done);
      expect(userData.mark(const Passage(43, 1, 1)).note, 'The Word');
      await browser.sync();
      expect(browser.work.marks, hasLength(2));
    });

    test('a wrong code is caught before anything changes', () async {
      await expectLater(sync.turnOn(newCode()), throwsA(isA<SyncException>()));
      expect(sync.on, isFalse);
      expect(settings.syncCode, isEmpty);
    });

    test(
      'a save from another device at the same moment is joined in',
      () async {
        await sync.turnOn();
        final browser = Browser(server, sync.code);
        await browser.sync();
        userData.save(const Passage(1, 1, 1), const Mark(highlight: 0));
        browser.edit((data) {
          data['marks'] = [
            [2, 1, 1, 3, false, ''],
          ];
        });
        server.beforePut = () => browser.sync();
        await sync.syncNow();
        expect(sync.state, SyncState.done);
        expect(userData.mark(const Passage(2, 1, 1)).highlight, 3);
        await browser.sync();
        expect(browser.work.marks, hasLength(2));
      },
    );

    test('nothing is sent when nothing changed', () async {
      userData.save(const Passage(1, 1, 1), const Mark(highlight: 0));
      await sync.turnOn();
      final puts = server.puts;
      await sync.syncNow();
      await sync.syncNow();
      expect(server.puts, puts);
    });

    test('turning off everywhere stops the other devices', () async {
      await sync.turnOn();
      final code = sync.code;
      await sync.turnOffEverywhere();
      expect(sync.on, isFalse);
      expect(settings.syncCode, isEmpty);

      final other = Sync(
        userData: userData,
        settings: settings,
        server: server,
      );
      settings.syncCode = code;
      await other.start();
      expect(other.on, isFalse);
      expect(other.message, contains('turned off on another device'));
      other.dispose();
    });

    test('with no connection the work stays and sync waits', () async {
      final offline = Sync(
        userData: userData,
        settings: settings,
        server: _Offline(),
      );
      settings.syncCode = newCode();
      await offline.start();
      expect(offline.state, SyncState.offline);
      expect(offline.on, isTrue);
      offline.dispose();
    });
  });
}

class _Offline implements SyncServer {
  @override
  Future<SyncReply> call(
    String method,
    String path, {
    required String auth,
    Map<String, String> headers = const {},
    List<int>? body,
  }) async => throw const SocketException('offline');
}
