/// Sync between devices, with no account, joining the website's sync (see
/// notes/WEB_NOTES.md, "Sync between devices"). Each device keeps its own work
/// as always; sync fetches the locked copy on the server, joins it with the
/// work here (sync_merge.dart), sends the joined copy back if it differs, and
/// saves the joined copy here. It runs when the app opens, a few seconds after
/// a change, when the app comes back to the front and every few minutes while
/// it is open. With no connection it waits: everything is still kept on the
/// phone.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

import '../data/backup.dart';
import '../data/bible_repository.dart';
import '../data/reading_plan.dart';
import '../data/user_data.dart';
import '../settings.dart';
import 'sync_code.dart';
import 'sync_merge.dart';

/// What the server answered.
typedef SyncReply = ({int status, List<int> body, String? etag});

/// The sync server: the Branded 4 Life site, or a stand-in in tests.
abstract class SyncServer {
  Future<SyncReply> call(
    String method,
    String path, {
    required String auth,
    Map<String, String> headers = const {},
    List<int>? body,
  });
}

/// The website's sync, at branded4life.net/StudyBible/api/sync.
class HttpSyncServer implements SyncServer {
  const HttpSyncServer({this.host = 'branded4life.net'});

  final String host;

  @override
  Future<SyncReply> call(
    String method,
    String path, {
    required String auth,
    Map<String, String> headers = const {},
    List<int>? body,
  }) async {
    final client = HttpClient()
      ..userAgent = 'Branded4Life'
      ..connectionTimeout = const Duration(seconds: 10);
    try {
      final request = await client.openUrl(
        method,
        Uri.https(host, '/StudyBible/api/sync/$path'),
      );
      request.headers.set('authorization', 'Bearer $auth');
      headers.forEach(request.headers.set);
      if (body != null) {
        request.headers.contentType = ContentType.binary;
        request.contentLength = body.length;
        request.add(body);
      }
      final response = await request.close().timeout(
        const Duration(seconds: 30),
      );
      final bytes = await response
          .fold<BytesBuilder>(BytesBuilder(), (b, chunk) => b..add(chunk))
          .then((b) => b.takeBytes());
      return (
        status: response.statusCode,
        body: bytes,
        etag: response.headers.value('etag'),
      );
    } finally {
      client.close(force: true);
    }
  }
}

enum SyncState { off, syncing, done, offline, failed }

class SyncException implements Exception {
  const SyncException(this.message);

  final String message;

  @override
  String toString() => message;
}

class _Gone implements Exception {}

const _notAccepted =
    'This sync code is not accepted any more. Sync may have been turned off '
    'on another device.';
const _unreachable = 'The sync server could not be reached.';

/// Keeps this phone in step with the reader's other devices.
class Sync extends ChangeNotifier {
  Sync({
    required this.userData,
    required this.settings,
    SyncServer? server,
    this.afterChange = const Duration(seconds: 4),
    this.every = const Duration(minutes: 5),
  }) : server = server ?? const HttpSyncServer();

  final UserData userData;
  final Settings settings;
  final SyncServer server;
  final Duration afterChange;
  final Duration every;

  SyncState state = SyncState.off;

  /// Why the last sync did not finish, or a note on what happened.
  String message = '';

  /// Notes changed on both devices since sync was turned on, kept both ways.
  int joined = 0;

  SyncKeys? _keys;
  Timer? _timer;
  Timer? _periodic;
  Future<void>? _running;
  var _again = false;
  var _applying = false;
  var _listening = false;

  String get code => _keys?.code ?? '';
  bool get on => _keys != null;
  int get last => settings.syncLast;

  /// The link that opens sync on another device; the code is after the #,
  /// which a browser never sends to the server.
  String link(String code) =>
      'https://branded4life.net/StudyBible/mine#sync=$code';

  void _set(SyncState value, [String note = '']) {
    state = value;
    message = note;
    notifyListeners();
  }

  /// Starts sync if it was turned on before. Call once when the app opens.
  Future<void> start() async {
    final saved = settings.syncCode;
    if (saved.isEmpty) return;
    try {
      _keys = deriveKeys(saved);
    } on SyncCodeException {
      return;
    }
    _listen();
    notifyListeners();
    await syncNow();
  }

  /// When the app comes back to the front.
  void resumed() {
    if (_keys == null) return;
    final since = DateTime.now().millisecondsSinceEpoch - settings.syncLast;
    if (since > 30000) unawaited(syncNow());
  }

  void _listen() {
    _periodic ??= Timer.periodic(every, (_) => unawaited(syncNow()));
    if (_listening) return;
    _listening = true;
    userData.addListener(_changed);
    settings.addListener(_changed);
  }

  void _changed() {
    if (_applying || _keys == null) return;
    if (_running != null) {
      _again = true;
    } else {
      _schedule(afterChange);
    }
  }

  void _schedule(Duration after) {
    _timer?.cancel();
    if (_keys == null) return;
    _timer = Timer(after, () {
      // Most changes to the settings (the text size, say) are not synced.
      if (!_unchanged()) unawaited(syncNow());
    });
  }

  bool _unchanged() {
    final base = settings.syncBase;
    if (base.isEmpty) return false;
    try {
      return sameWork(_local(), readBackup(base));
    } on FormatException {
      return false;
    }
  }

  Future<SyncReply> _call(
    SyncKeys keys,
    String method, {
    String sub = '',
    Map<String, String> headers = const {},
    List<int>? body,
  }) async {
    final reply = await server.call(
      method,
      '${keys.id}$sub',
      auth: keys.auth,
      headers: headers,
      body: body,
    );
    if (reply.status == 410) throw _Gone();
    if (reply.status == 401 || reply.status == 403) {
      throw const SyncException(_notAccepted);
    }
    return reply;
  }

  /// The work here, as the synced copy holds it, with what this version keeps
  /// only for the copy put back in.
  BackupData _local() {
    final data = readBackup(makeBackup(userData, settings));
    final extra = settings.syncExtra;
    if (extra.isEmpty) return data;
    final Object? kept;
    try {
      kept = jsonDecode(extra);
    } on FormatException {
      return data;
    }
    if (kept is! Map) return data;
    final plans = {...data.plans};
    if (kept['plans'] case final Map<Object?, Object?> more) {
      for (final MapEntry(:key, :value) in more.entries) {
        if (key is String && value is List && !plans.containsKey(key)) {
          plans[key] = [
            for (final d in value)
              if (d is int) d,
          ];
        }
      }
    }
    return BackupData(
      marks: data.marks,
      read: data.read,
      lists: data.lists,
      memory: data.memory,
      steps: data.steps,
      plans: plans,
      ownPlans: data.ownPlans,
      following: [
        ...data.following,
        if (kept['following'] case final List<Object?> more)
          for (final key in more)
            if (key is String && !data.following.contains(key)) key,
      ],
      activePlan:
          data.activePlan ??
          (kept['activePlan'] is String ? kept['activePlan'] as String : null),
      vocab: data.vocab,
      sermons: data.sermons,
      prayers: data.prayers,
      studies: data.studies,
    );
  }

  /// Makes the work here exactly [data].
  void _apply(BackupData data) {
    _applying = true;
    try {
      userData.restore(writeBackup(data), replace: true);
      final own = [
        for (final p in data.ownPlans)
          ReadingPlan.own(p['key'] as String, p['title'] as String, [
            for (final c in p['chapters'] as List)
              Passage((c as List)[0] as int, c[1] as int),
          ], p['days'] as int),
      ];
      final known = {
        for (final plan in [...ReadingPlan.all, ...own]) plan.key,
      };
      settings.replaceSynced(
        days: data.plans,
        own: own,
        following: data.following,
        active: data.activePlan,
        vocab: data.vocab,
        sermons: data.sermons.isEmpty ? '' : jsonEncode(data.sermons),
        prayers: data.prayers.isEmpty ? '' : jsonEncode(data.prayers),
      );
      if (data.studies case final studies?) {
        settings.studies = jsonEncode(studies);
      }
      // Kept so that the next sync sends them back unchanged.
      final extra = {
        'plans': {
          for (final MapEntry(:key, :value) in data.plans.entries)
            if (!known.contains(key)) key: value,
        },
        'following': [
          for (final key in data.following)
            if (!known.contains(key)) key,
        ],
        if (data.activePlan case final active? when !known.contains(active))
          'activePlan': active,
      };
      settings.syncExtra = jsonEncode(extra);
    } finally {
      _applying = false;
    }
  }

  /// One full sync: fetch, join, send, save here. Tries again if another
  /// device got in first.
  Future<int> _once(SyncKeys keys) async {
    for (var attempt = 0; attempt < 6; attempt++) {
      final local = _local();
      final base = settings.syncBase.isEmpty
          ? BackupData()
          : readBackup(settings.syncBase);
      final reply = await _call(keys, 'GET');
      if (reply.status != 200 && reply.status != 404) {
        throw const SyncException(_unreachable);
      }
      final theirs = reply.status == 404
          ? BackupData()
          : readBackup(unlock(keys, reply.body).backup);
      final (:data, :conflicts) = mergeSync(base, local, theirs);
      final text = writeBackup(data);
      if (reply.status == 404 || !sameWork(data, theirs)) {
        final sent = await _call(
          keys,
          'PUT',
          headers: reply.etag == null || reply.status == 404
              ? const {'if-none-match': '*'}
              : {'if-match': reply.etag!},
          body: lock(keys, text),
        );
        if (sent.status == 412) continue;
        if (sent.status == 413) {
          throw const SyncException(
            'There is too much to sync. Save a backup file instead.',
          );
        }
        if (sent.status >= 300) throw const SyncException(_unreachable);
      }
      if (!sameWork(data, local)) _apply(data);
      settings.syncBase = text;
      return conflicts;
    }
    throw const SyncException('Sync was busy. It will try again soon.');
  }

  /// Syncs now, or right after the sync already running.
  Future<void> syncNow() {
    if (_keys == null) return Future.value();
    if (_running case final running?) {
      _again = true;
      return running;
    }
    final running = _run();
    _running = running;
    return running;
  }

  Future<void> _run() async {
    try {
      do {
        _again = false;
        final keys = _keys;
        if (keys == null) break;
        _set(SyncState.syncing);
        try {
          joined += await _once(keys);
          settings.syncLast = DateTime.now().millisecondsSinceEpoch;
          _set(SyncState.done);
        } on _Gone {
          _off();
          _set(
            SyncState.off,
            'Sync was turned off on another device. Everything here is kept '
            'on this phone.',
          );
          break;
        } on SocketException {
          _set(
            SyncState.offline,
            'No connection. Your work is saved here and syncs when you are '
            'back online.',
          );
        } on TimeoutException {
          _set(
            SyncState.offline,
            'The connection is slow. Sync will try again.',
          );
        } on HttpException {
          _set(SyncState.offline, _unreachable);
        } on SyncException catch (e) {
          _set(SyncState.failed, e.message);
        } on SyncCodeException catch (e) {
          _set(SyncState.failed, e.message);
        } on FormatException {
          _set(SyncState.failed, 'The synced copy could not be read.');
        }
      } while (_again && _keys != null);
    } finally {
      _running = null;
    }
  }

  /// Turns sync on with a new code (the first device) or a code from another
  /// device or the website.
  Future<void> turnOn([String? typed]) async {
    final keys = deriveKeys(typed ?? newCode());
    if (typed != null) {
      // Joining: the code must find a copy, so that a typo is caught.
      final SyncReply reply;
      try {
        reply = await server.call('HEAD', keys.id, auth: keys.auth);
      } on Object {
        throw const SyncException(
          'No connection. Connect to the internet to join.',
        );
      }
      switch (reply.status) {
        case 410:
          throw const SyncException(
            'Sync with that code was turned off. Make a new code on the '
            'other device.',
          );
        case 404:
          throw const SyncException(
            'Nothing is synced with that code yet. Check it, or turn sync '
            'on on the other device first.',
          );
        case >= 300:
          throw const SyncException('That code is not accepted.');
      }
    }
    // A new pairing starts from nothing agreed, so nothing here is lost.
    settings.syncBase = '';
    settings.syncCode = keys.code;
    _keys = keys;
    joined = 0;
    _listen();
    notifyListeners();
    await syncNow();
  }

  void _off() {
    _keys = null;
    _timer?.cancel();
    _periodic?.cancel();
    _periodic = null;
    settings.syncCode = '';
    settings.syncBase = '';
  }

  /// Stops syncing on this phone. The work here and on the other devices
  /// stays.
  void turnOffHere() {
    _off();
    _set(SyncState.off);
  }

  /// Deletes the copy on the server, so no device syncs with this code again.
  Future<void> turnOffEverywhere() async {
    if (_keys case final keys?) {
      try {
        final reply = await _call(keys, 'DELETE');
        if (reply.status != 200) throw const SyncException(_unreachable);
      } on _Gone {
        // Already turned off elsewhere.
      } on Object {
        throw const SyncException(
          'The copy on the server could not be deleted. Try again with a '
          'connection.',
        );
      }
    }
    turnOffHere();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _periodic?.cancel();
    if (_listening) {
      userData.removeListener(_changed);
      settings.removeListener(_changed);
    }
    super.dispose();
  }
}

/// The SHA-256 of [text] as hex, as the server keeps the password.
String syncHash(String text) => sha256.convert(utf8.encode(text)).toString();
