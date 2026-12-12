/// Reading with a friend, the same as the website's (web/src/lib/together):
/// two or more people open the same chapter by a short code and see each
/// other's highlights as they make them. No account. Everything sent is locked
/// on the phone with a key made from the code, and the code never reaches the
/// server (links carry it after the #), so the room on branded4life.net only
/// passes on bytes it cannot read (web/worker/together.ts). Nothing is kept.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:pointycastle/export.dart';

import '../i18n/i18n.dart';
import '../sync/sync_code.dart' show hkdf;

const _alphabet = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';
const _digits = 11;
final _magic = ascii.encode('B4T1');
final _salt = utf8.encode('branded4life together');

class RoomCodeException implements Exception {
  const RoomCodeException(this.message);
  final String message;
  @override
  String toString() => message;
}

int _check(List<int> digits) {
  var sum = 0;
  for (final (i, d) in digits.indexed) {
    sum = (sum + d * (2 * i + 1)) % 32;
  }
  return sum;
}

String _show(List<int> digits) {
  final s = digits.map((d) => _alphabet[d]).join();
  return '${s.substring(0, 4)}-${s.substring(4, 8)}-${s.substring(8)}';
}

/// A new room code, XXXX-XXXX-XXXX.
String newRoomCode([Random? random]) {
  final r = random ?? Random.secure();
  final digits = [for (var i = 0; i < _digits; i++) r.nextInt(32)];
  return _show([...digits, _check(digits)]);
}

/// The code as typed, tidied. Throws [RoomCodeException] when it is mistyped.
String parseRoomCode(String typed) {
  final clean = typed
      .toUpperCase()
      .replaceAll(RegExp(r'[\s-]'), '')
      .replaceAll(RegExp('[IL]'), '1')
      .replaceAll('O', '0');
  if (clean.length != _digits + 1) {
    throw RoomCodeException(t('A reading code has 12 letters and numbers'));
  }
  final digits = [for (final c in clean.split('')) _alphabet.indexOf(c)];
  if (digits.any((d) => d < 0)) {
    throw RoomCodeException(
      t('That code has a letter that is not used in reading codes'),
    );
  }
  if (_check(digits.sublist(0, _digits)) != digits[_digits]) {
    throw RoomCodeException(t('That code has a mistake in it'));
  }
  return _show(digits);
}

/// The reading code in a link (…#with=CODE), or null.
String? roomCodeFrom(String text) {
  final m = RegExp(
    r'with=([0-9A-Za-z]{4}-?[0-9A-Za-z]{4}-?[0-9A-Za-z]{4})',
  ).firstMatch(text);
  if (m == null) return null;
  try {
    return parseRoomCode(m[1]!);
  } on RoomCodeException {
    return null;
  }
}

/// The room's name on the server, and the key that locks what is sent.
class RoomKeys {
  const RoomKeys(this.id, this.key);
  final String id;
  final Uint8List key;
}

RoomKeys roomKeys(String code) {
  final secret = utf8.encode(parseRoomCode(code).replaceAll('-', ''));
  final id = hkdf(secret, _salt, 'b4l together id', 16);
  return RoomKeys(
    id.map((b) => b.toRadixString(16).padLeft(2, '0')).join(),
    hkdf(secret, _salt, 'b4l together key', 32),
  );
}

/// Who someone is, where they are reading and their highlights there.
class Presence {
  const Presence(this.name, this.book, this.chapter, this.verse, this.marks);

  final String name;
  final int book, chapter;
  final int? verse;

  /// Highlight colour (0 to 3) by verse, in the chapter they are on.
  final Map<int, int> marks;

  Map<String, Object?> toJson() => {
    'v': 1,
    'name': name,
    'book': book,
    'chapter': chapter,
    'verse': verse,
    'marks': [
      for (final e in marks.entries) [e.key, e.value],
    ],
  };

  static Presence? fromJson(Object? raw) {
    bool ok(Object? n, int lo, int hi) => n is int && n >= lo && n <= hi;
    if (raw case {
      'v': 1,
      'name': final String name,
      'book': final int book,
      'chapter': final int chapter,
      'marks': final List<Object?> list,
    }) {
      final verse = raw['verse'];
      if (!ok(book, 1, 400) || !ok(chapter, 1, 200)) return null;
      if (verse != null && !ok(verse, 0, 200)) return null;
      if (list.length > 200) return null;
      final marks = <int, int>{};
      for (final m in list) {
        if (m case [
          final int v,
          final int h,
        ] when ok(v, 0, 200) && ok(h, 0, 3)) {
          marks[v] = h;
        } else {
          return null;
        }
      }
      return Presence(
        name.length > 30 ? name.substring(0, 30) : name,
        book,
        chapter,
        verse as int?,
        marks,
      );
    }
    return null;
  }
}

Uint8List _gcm(bool lock, RoomKeys keys, Uint8List iv, Uint8List data) =>
    (GCMBlockCipher(AESEngine())..init(
          lock,
          AEADParameters(
            KeyParameter(keys.key),
            128,
            iv,
            Uint8List.fromList(utf8.encode(keys.id)),
          ),
        ))
        .process(data);

/// B4T1, a 12 byte IV, then the AES-GCM of the presence's JSON.
Uint8List lockPresence(RoomKeys keys, Presence p, [Random? random]) {
  final r = random ?? Random.secure();
  final iv = Uint8List.fromList([for (var i = 0; i < 12; i++) r.nextInt(256)]);
  final sealed = _gcm(
    true,
    keys,
    iv,
    Uint8List.fromList(utf8.encode(jsonEncode(p.toJson()))),
  );
  return Uint8List.fromList([..._magic, ...iv, ...sealed]);
}

/// The presence in [bytes], or null when damaged or locked with another code.
Presence? unlockPresence(RoomKeys keys, Uint8List bytes) {
  if (bytes.length < 4 + 12 + 16) return null;
  for (var i = 0; i < 4; i++) {
    if (bytes[i] != _magic[i]) return null;
  }
  try {
    final plain = _gcm(false, keys, bytes.sublist(4, 16), bytes.sublist(16));
    return Presence.fromJson(jsonDecode(utf8.decode(plain)));
  } on Object {
    return null;
  }
}

/// Someone else in the room.
class Friend {
  const Friend(this.id, this.presence);
  final int id;
  final Presence presence;
  String get name => presence.name;
  String get initial => name.trim().isEmpty
      ? '?'
      : String.fromCharCode(name.trim().runes.first).toUpperCase();
}

enum RoomStatus { off, joining, on, lost, full, missing }

/// A connection to a room: opened and closed, bytes in and out.
abstract class RoomLine {
  Stream<Object?> get incoming;
  void send(Object data);
  Future<void> close();
  int? get closeCode;
}

class _Socket implements RoomLine {
  _Socket(this.ws);
  final WebSocket ws;
  @override
  Stream<Object?> get incoming => ws;
  @override
  void send(Object data) => ws.add(data);
  @override
  Future<void> close() => ws.close(1000);
  @override
  int? get closeCode => ws.closeCode;
}

typedef RoomDialer = Future<RoomLine> Function(String id);

/// Reaches rooms at [base], such as wss://branded4life.net/StudyBible.
RoomDialer dialAt(String base) =>
    (id) async => _Socket(
      await WebSocket.connect(
        '$base/api/together/$id',
      ).timeout(const Duration(seconds: 15)),
    );

final _dial = dialAt('wss://branded4life.net/StudyBible');

/// The room this phone is in. One for the app: [together].
class Together extends ChangeNotifier {
  Together({RoomDialer? dial}) : dialer = dial ?? _dial;

  /// How a room is reached; tests swap it for one kept in memory.
  RoomDialer dialer;

  String code = '';
  RoomStatus status = RoomStatus.off;
  final _friends = <int, Friend>{};
  List<Friend> get friends => _friends.values.toList();

  /// Go along when a friend turns to another chapter.
  bool follow = true;

  /// The last chapter a friend turned to: (book, chapter, name).
  (int, int, String)? moved;

  /// Counts the times a friend turned the page, so each is followed once.
  int moves = 0;

  /// The name shown to friends.
  String name = '';

  RoomKeys? _keys;
  RoomLine? _line;
  StreamSubscription<Object?>? _sub;
  Presence? _mine;
  Timer? _ping, _retry, _soon;
  var _tries = 0;

  bool get inRoom => code.isNotEmpty;

  /// Friends reading this chapter.
  List<Friend> here(int book, int chapter) => [
    for (final f in _friends.values)
      if (f.presence.book == book && f.presence.chapter == chapter) f,
  ];

  /// Starts a new room and gives its code.
  Future<String> start() async {
    final c = newRoomCode();
    await join(c);
    return c;
  }

  /// Joins the room of a typed or linked code. Throws [RoomCodeException].
  Future<void> join(String typed) async {
    final c = parseRoomCode(typed);
    if (c == code && status != RoomStatus.off) return;
    leave();
    code = c;
    status = RoomStatus.joining;
    _keys = roomKeys(c);
    notifyListeners();
    await _connect();
  }

  void leave() {
    _retry?.cancel();
    _ping?.cancel();
    _soon?.cancel();
    _sub?.cancel();
    _sub = null;
    final old = _line;
    _line = null;
    unawaited(old?.close().catchError((_) {}));
    _keys = null;
    _friends.clear();
    code = '';
    status = RoomStatus.off;
    moved = null;
    _tries = 0;
    notifyListeners();
  }

  Future<void> _connect() async {
    final keys = _keys;
    if (keys == null) return;
    RoomLine line;
    try {
      line = await dialer(keys.id);
    } on Object {
      if (_keys != keys) return;
      _lost(null);
      return;
    }
    if (_keys != keys) {
      unawaited(line.close().catchError((_) {}));
      return;
    }
    _line = line;
    _tries = 0;
    status = RoomStatus.on;
    notifyListeners();
    _ping?.cancel();
    _ping = Timer.periodic(const Duration(seconds: 30), (_) {
      try {
        line.send('ping');
      } on Object {
        // Closing.
      }
    });
    _sub = line.incoming.listen(
      (data) {
        if (_line == line && data is List<int>) {
          _received(Uint8List.fromList(data));
        }
      },
      onDone: () {
        if (_line == line) _lost(line.closeCode);
      },
      onError: (Object _) {
        if (_line == line) _lost(line.closeCode);
      },
      cancelOnError: true,
    );
    _send();
  }

  void _lost(int? closeCode) {
    _ping?.cancel();
    _sub?.cancel();
    _sub = null;
    _line = null;
    _friends.clear();
    if (closeCode == 4001) {
      status = RoomStatus.full;
      notifyListeners();
      return;
    }
    if (++_tries > 5) {
      status = RoomStatus.missing;
      notifyListeners();
      return;
    }
    status = RoomStatus.lost;
    notifyListeners();
    _retry = Timer(
      Duration(milliseconds: min(30000, 1000 * (1 << _tries))),
      _connect,
    );
  }

  void _received(Uint8List data) {
    final keys = _keys;
    if (data.length < 5 || keys == null) return;
    final kind = data[0];
    final id = ByteData.sublistView(data).getUint32(1);
    switch (kind) {
      case 3:
        _send();
      case 2:
        if (_friends.remove(id) != null) notifyListeners();
      case 1:
        final p = unlockPresence(keys, data.sublist(5));
        if (p == null) return;
        final before = _friends[id]?.presence;
        _friends[id] = Friend(id, p);
        if (before != null &&
            (before.book != p.book || before.chapter != p.chapter)) {
          moved = (p.book, p.chapter, p.name);
          moves++;
        }
        notifyListeners();
    }
  }

  void _send() {
    final keys = _keys, line = _line, mine = _mine;
    if (keys == null || line == null || mine == null) return;
    try {
      line.send(
        lockPresence(
          keys,
          Presence(name, mine.book, mine.chapter, mine.verse, mine.marks),
        ),
      );
    } on Object {
      // Closing: sent again on the way back in.
    }
  }

  void _sendSoon() {
    _soon?.cancel();
    _soon = Timer(const Duration(milliseconds: 250), _send);
  }

  void setName(String value) {
    final next = value.trim();
    name = next.length > 30 ? next.substring(0, 30) : next;
    _sendSoon();
  }

  /// Tells the room where this phone is reading and what is highlighted.
  void share(int book, int chapter, int? verse, Map<int, int> marks) {
    final old = _mine;
    if (old != null &&
        old.book == book &&
        old.chapter == chapter &&
        old.verse == verse &&
        mapEquals(old.marks, marks)) {
      return;
    }
    _mine = Presence(name, book, chapter, verse, marks);
    if (inRoom) _sendSoon();
  }
}

final together = Together();
