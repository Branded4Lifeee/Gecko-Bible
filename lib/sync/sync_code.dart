/// The sync code, and the locking of what is sent, exactly as the website does
/// it (web/src/lib/user/synccode.ts), so a phone and a browser can share one
/// code. The code is 120 random bits made on the device, shown as 25 letters
/// and digits (the last one checks for typing mistakes). Three things come
/// from it by HKDF-SHA-256: the name of the copy on the server, a password the
/// server checks before it changes that copy, and the AES-256-GCM key that
/// locks it. The key never leaves the device.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:pointycastle/export.dart';

// Crockford's base 32: no I, L, O or U, so 1/I/L and 0/O read the same.
const _alphabet = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';
const _secretBytes = 15;
final _magic = ascii.encode('B4L1');
final _salt = utf8.encode('branded4life sync');

class SyncCodeException implements Exception {
  const SyncCodeException(this.message);

  final String message;

  @override
  String toString() => message;
}

int _check(List<int> digits) {
  var sum = 0;
  // Odd weights, so any one wrong letter changes the sum.
  for (var i = 0; i < digits.length; i++) {
    sum = (sum + digits[i] * (2 * i + 1)) % 32;
  }
  return sum;
}

/// The code for [secret] (15 bytes), as XXXXX-XXXXX-XXXXX-XXXXX-XXXXX.
String formatCode(List<int> secret) {
  final digits = <int>[];
  var bits = 0;
  var value = 0;
  for (final byte in secret) {
    value = (value << 8) | byte;
    bits += 8;
    while (bits >= 5) {
      digits.add((value >> (bits - 5)) & 31);
      bits -= 5;
    }
    value &= (1 << bits) - 1;
  }
  digits.add(_check(digits));
  final s = digits.map((d) => _alphabet[d]).join();
  return [
    for (var i = 0; i < s.length; i += 5) s.substring(i, i + 5),
  ].join('-');
}

/// A new random code.
String newCode([Random? random]) {
  final r = random ?? Random.secure();
  return formatCode([for (var i = 0; i < _secretBytes; i++) r.nextInt(256)]);
}

/// The secret in a typed code. Throws [SyncCodeException] when it is mistyped.
Uint8List parseCode(String typed) {
  final clean = typed
      .toUpperCase()
      .replaceAll(RegExp(r'[\s-]'), '')
      .replaceAll(RegExp('[IL]'), '1')
      .replaceAll('O', '0');
  if (clean.length != 25) {
    throw const SyncCodeException('A sync code has 25 letters and numbers');
  }
  final digits = [for (final c in clean.split('')) _alphabet.indexOf(c)];
  if (digits.any((d) => d < 0)) {
    throw const SyncCodeException(
      'That code has a letter that is not used in sync codes',
    );
  }
  if (_check(digits.sublist(0, 24)) != digits[24]) {
    throw const SyncCodeException('That code has a mistake in it');
  }
  final out = Uint8List(_secretBytes);
  var bits = 0;
  var value = 0;
  var i = 0;
  for (final d in digits.sublist(0, 24)) {
    value = (value << 5) | d;
    bits += 5;
    if (bits >= 8) {
      out[i++] = (value >> (bits - 8)) & 255;
      bits -= 8;
      value &= (1 << bits) - 1;
    }
  }
  return out;
}

/// What is made from a code.
class SyncKeys {
  const SyncKeys(this.code, this.id, this.auth, this.key);

  /// The code, tidied.
  final String code;

  /// The copy's name on the server (32 hex digits).
  final String id;

  /// The password the server checks (43 characters).
  final String auth;

  /// The AES-256-GCM key, which stays on the device.
  final Uint8List key;
}

/// HKDF-SHA-256 (RFC 5869).
Uint8List hkdf(List<int> secret, List<int> salt, String info, int length) {
  final prk = Hmac(sha256, salt).convert(secret).bytes;
  final out = BytesBuilder();
  var previous = <int>[];
  for (var i = 1; out.length < length; i++) {
    previous = Hmac(
      sha256,
      prk,
    ).convert([...previous, ...utf8.encode(info), i]).bytes;
    out.add(previous);
  }
  return Uint8List.fromList(out.takeBytes().sublist(0, length));
}

String _hex(List<int> b) =>
    b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();

String _b64url(List<int> b) => base64Url.encode(b).replaceAll('=', '');

/// The three values made from [code]. Throws [SyncCodeException] when the code
/// is mistyped.
SyncKeys deriveKeys(String code) {
  final secret = parseCode(code);
  return SyncKeys(
    formatCode(secret),
    _hex(hkdf(secret, _salt, 'b4l sync id', 16)),
    _b64url(hkdf(secret, _salt, 'b4l sync auth', 32)),
    hkdf(secret, _salt, 'b4l sync key', 32),
  );
}

Uint8List _gcm(bool encrypt, SyncKeys keys, Uint8List iv, Uint8List data) {
  final cipher = GCMBlockCipher(AESEngine())
    ..init(
      encrypt,
      AEADParameters(
        KeyParameter(keys.key),
        128,
        iv,
        Uint8List.fromList(utf8.encode(keys.id)),
      ),
    );
  return cipher.process(data);
}

/// What is synced: a backup's text, and when it was written.
typedef Envelope = ({int at, String backup});

/// Locks [backup] for the server: B4L1, the 12 byte IV, then
/// AES-GCM(gzip(JSON {v: 1, at, backup})) with the id as additional data.
Uint8List lock(SyncKeys keys, String backup, {int? at, Random? random}) {
  final plain = gzip.encode(
    utf8.encode(
      jsonEncode({
        'v': 1,
        'at': at ?? DateTime.now().millisecondsSinceEpoch,
        'backup': backup,
      }),
    ),
  );
  final r = random ?? Random.secure();
  final iv = Uint8List.fromList([for (var i = 0; i < 12; i++) r.nextInt(256)]);
  final sealed = _gcm(true, keys, iv, Uint8List.fromList(plain));
  return Uint8List.fromList([..._magic, ...iv, ...sealed]);
}

/// Opens a copy made by [lock], here or on the website.
Envelope unlock(SyncKeys keys, List<int> bytes) {
  if (bytes.length < _magic.length + 12 + 16 ||
      [for (var i = 0; i < 4; i++) bytes[i]].join(',') != _magic.join(',')) {
    throw const SyncCodeException('The synced copy is damaged');
  }
  final iv = Uint8List.fromList(bytes.sublist(4, 16));
  final Uint8List plain;
  try {
    plain = _gcm(false, keys, iv, Uint8List.fromList(bytes.sublist(16)));
  } on Object {
    throw const SyncCodeException(
      'The synced copy could not be unlocked with this code',
    );
  }
  final data = jsonDecode(utf8.decode(gzip.decode(plain)));
  if (data case {'v': 1, 'at': final num at, 'backup': final String backup}) {
    return (at: at.toInt(), backup: backup);
  }
  throw const SyncCodeException(
    'The synced copy was made by a newer version. Update the app.',
  );
}
