import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

import '../update/updates.dart';
import 'timings.dart';
import 'voices.dart';

/// Something the listener should know, said plainly.
class VoiceProblem implements Exception {
  const VoiceProblem(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Fetches [address], or [length] bytes of it from [from]. Null when there is
/// nothing there.
typedef Fetch =
    Future<Uint8List?> Function(
      Uri address, {
      int? from,
      int? length,
      void Function(int received, int? total)? onProgress,
    });

/// One chapter ready to be played.
class ChapterSound {
  const ChapterSound(this.sound, this.timings);

  final File sound;

  /// Null where the letters of this chapter have not been timed yet.
  final ChapterTimings? timings;
}

class _Entry {
  const _Entry(this.offset, this.soundLength, this.timesLength, this.sha256);

  final int offset;
  final int soundLength;
  final int timesLength;
  final String sha256;
}

/// What a voice's release holds: tool/voices/pack.py writes it.
class VoiceIndex {
  VoiceIndex._(this._books);

  factory VoiceIndex.read(String text) {
    final data = jsonDecode(text) as Map;
    if (data['v'] != 1) throw const FormatException('Unknown voice list');
    final books = <String, (String, Map<int, _Entry>)>{};
    (data['books'] as Map).forEach((code, book) {
      final asset = (book as Map)['asset'] as String;
      // Only plain file names, never somewhere else.
      if (!RegExp(r'^[A-Z0-9]+\.pack$').hasMatch(asset)) {
        throw const FormatException('Unexpected file name');
      }
      books[code as String] = (
        asset,
        {
          for (final MapEntry(:key, :value)
              in (book['chapters'] as Map).entries)
            int.parse(key as String): _Entry(
              (value as List)[0] as int,
              value[1] as int,
              value[2] as int,
              value[3] as String,
            ),
        },
      );
    });
    return VoiceIndex._(books);
  }

  final Map<String, (String, Map<int, _Entry>)> _books;

  bool has(String code, int chapter) =>
      _books[code]?.$2.containsKey(chapter) ?? false;

  /// The bytes of a whole book, or null if it is not there.
  int? sizeOf(String code) => _books[code]?.$2.values.fold<int>(
    0,
    (sum, entry) => sum + entry.soundLength + entry.timesLength,
  );
}

/// Keeps downloaded readings on the phone. Nothing is fetched unless the
/// listener asks to hear it.
class VoiceStore extends ChangeNotifier {
  VoiceStore({required this.folder, Fetch? fetch, DateTime Function()? now})
    : _fetch = fetch ?? download,
      _now = now ?? DateTime.now;

  /// Where the readings are kept; they stay until removed.
  final Future<Directory> Function() folder;
  final Fetch _fetch;
  final DateTime Function() _now;
  final _indexes = <String, VoiceIndex>{};

  static const _day = Duration(days: 1);

  static Uri releaseAddress(Voice voice, String file) =>
      Uri.parse('$releasesAddress/download/audio-${voice.id}/$file');

  Future<Directory> _of(Voice voice) async =>
      Directory('${(await folder()).path}/voices/${voice.id}');

  Future<(File, File)> _files(Voice voice, String code, int chapter) async {
    final path = '${(await _of(voice)).path}/$code/$chapter';
    final kind = voice.kind == VoiceKind.person ? 'mp3' : 'ogg';
    return (File('$path.$kind'), File('$path.times'));
  }

  Future<bool> has(Voice voice, String code, int chapter) async =>
      (await _files(voice, code, chapter)).$1.exists();

  static var _writes = 0;

  static Future<void> _keep(File file, List<int> bytes) async {
    await file.parent.create(recursive: true);
    // Under a name of its own until it is whole, as the same file may be
    // wanted twice at once.
    final part = File('${file.path}.${_writes++}.part');
    await part.writeAsBytes(bytes, flush: true);
    await part.rename(file.path);
  }

  /// The list of what [voice] has, or null if nothing has been published.
  /// Looks again after a day; keeps using the last list without a connection.
  Future<VoiceIndex?> index(Voice voice, {bool refresh = false}) async {
    final file = File('${(await _of(voice)).path}/index.json');
    final saved = await file.exists();
    final fresh =
        saved && _now().difference(await file.lastModified()).abs() < _day;
    if (!refresh) {
      if (_indexes[voice.id] case final index? when fresh) return index;
    }
    if (refresh || !fresh) {
      try {
        final bytes = await _fetch(releaseAddress(voice, 'index.json'));
        if (bytes != null) {
          final index = VoiceIndex.read(utf8.decode(bytes));
          await _keep(file, bytes);
          return _indexes[voice.id] = index;
        }
        if (!saved) return null;
      } catch (error) {
        if (!saved) rethrow;
      }
    }
    try {
      return _indexes[voice.id] = VoiceIndex.read(await file.readAsString());
    } on FormatException {
      await file.delete();
      return null;
    }
  }

  Future<Uint8List> _range(
    Voice voice,
    VoiceIndex index,
    String code,
    int chapter,
  ) async {
    final (asset, chapters) = index._books[code]!;
    final entry = chapters[chapter]!;
    final bytes = await _fetch(
      releaseAddress(voice, asset),
      from: entry.offset,
      length: entry.soundLength + entry.timesLength,
    );
    if (bytes == null || sha256.convert(bytes).toString() != entry.sha256) {
      throw const VoiceProblem('The download was damaged. Try again.');
    }
    return bytes;
  }

  static ChapterTimings? _read(List<int> bytes) {
    try {
      return ChapterTimings.read(bytes);
    } catch (error) {
      debugPrint('Unreadable timings: $error');
      return null;
    }
  }

  /// The chapter on the phone, fetching what is missing.
  Future<ChapterSound> chapter(
    Voice voice,
    String code,
    int chapter, {
    void Function(int received, int? total)? onProgress,
  }) async {
    final (sound, times) = await _files(voice, code, chapter);
    try {
      if (voice.kind == VoiceKind.person) {
        if (!await sound.exists()) {
          final bytes = await _fetch(
            recordingAddress(voice, code, chapter),
            onProgress: onProgress,
          );
          if (bytes == null || bytes.isEmpty) {
            throw const VoiceProblem('That recording could not be found.');
          }
          await _keep(sound, bytes);
          notifyListeners();
        }
        if (!await times.exists()) {
          // The recording plays without them, so failing here is no matter.
          try {
            final list = await index(voice);
            if (list != null && list.has(code, chapter)) {
              final entry = list._books[code]!.$2[chapter]!;
              final bytes = await _range(voice, list, code, chapter);
              await _keep(times, bytes.sublist(entry.soundLength));
            }
          } catch (error) {
            debugPrint('No timings yet: $error');
          }
        }
      } else if (!await sound.exists() || !await times.exists()) {
        var list = await index(voice);
        if (list != null && !list.has(code, chapter)) {
          list = await index(voice, refresh: true);
        }
        if (list == null || !list.has(code, chapter)) {
          throw VoiceProblem(
            "${voice.name}'s reading of this isn't ready yet.",
          );
        }
        final entry = list._books[code]!.$2[chapter]!;
        final bytes = await _range(voice, list, code, chapter);
        onProgress?.call(bytes.length, bytes.length);
        await _keep(times, bytes.sublist(entry.soundLength));
        await _keep(sound, bytes.sublist(0, entry.soundLength));
        notifyListeners();
      }
    } on VoiceProblem {
      rethrow;
    } catch (error) {
      debugPrint('Download failed: $error');
      throw const VoiceProblem(
        "Couldn't download. Check your connection; chapters you already have "
        'still play.',
      );
    }
    return ChapterSound(
      sound,
      await times.exists() ? _read(await times.readAsBytes()) : null,
    );
  }

  /// Bytes of [voice]'s readings on this phone.
  Future<int> kept(Voice voice) async {
    final directory = await _of(voice);
    if (!await directory.exists()) return 0;
    var sum = 0;
    await for (final entry in directory.list(recursive: true)) {
      if (entry is File) sum += await entry.length();
    }
    return sum;
  }

  Future<void> remove(Voice voice) async {
    final directory = await _of(voice);
    if (await directory.exists()) await directory.delete(recursive: true);
    _indexes.remove(voice.id);
    notifyListeners();
  }

  /// How many chapters of each book [voice] has on this phone, and their size
  /// in bytes, by the book's code.
  Future<Map<String, ({int chapters, int bytes})>> books(Voice voice) async {
    final directory = await _of(voice);
    final found = <String, ({int chapters, int bytes})>{};
    if (!await directory.exists()) return found;
    await for (final book in directory.list()) {
      if (book is! Directory) continue;
      var chapters = 0, bytes = 0;
      await for (final entry in book.list()) {
        if (entry is! File || entry.path.endsWith('.part')) continue;
        bytes += await entry.length();
        if (!entry.path.endsWith('.times')) chapters++;
      }
      if (bytes == 0) continue;
      final code = book.uri.pathSegments.lastWhere((part) => part.isNotEmpty);
      found[code] = (chapters: chapters, bytes: bytes);
    }
    return found;
  }

  Future<void> removeBook(Voice voice, String code) async {
    final directory = Directory('${(await _of(voice)).path}/$code');
    if (await directory.exists()) await directory.delete(recursive: true);
    notifyListeners();
  }

  /// Fetches over a secure connection; also used for picture packs.
  static Future<Uint8List?> download(
    Uri address, {
    int? from,
    int? length,
    void Function(int received, int? total)? onProgress,
  }) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      var uri = address;
      for (var hop = 0; hop < 6; hop++) {
        final request = await client.getUrl(uri);
        // Followed by hand, so that the range goes along.
        request.followRedirects = false;
        if (from != null) {
          request.headers.set(
            HttpHeaders.rangeHeader,
            'bytes=$from-${from + length! - 1}',
          );
        }
        final response = await request.close().timeout(
          const Duration(seconds: 30),
        );
        if (response.isRedirect) {
          uri = uri.resolve(
            response.headers.value(HttpHeaders.locationHeader)!,
          );
          await response.drain<void>();
          if (uri.scheme != 'https') {
            throw HttpException('Not secure', uri: uri);
          }
          continue;
        }
        if (response.statusCode == HttpStatus.notFound) return null;
        final expected = from == null
            ? HttpStatus.ok
            : HttpStatus.partialContent;
        if (response.statusCode != expected) {
          throw HttpException('Status ${response.statusCode}', uri: uri);
        }
        final total = response.contentLength < 0
            ? null
            : response.contentLength;
        final bytes = BytesBuilder(copy: false);
        await for (final chunk in response.timeout(
          const Duration(seconds: 30),
        )) {
          bytes.add(chunk);
          // No chapter is anywhere near this long.
          if (bytes.length > 80 * 1024 * 1024) {
            throw HttpException('Too large', uri: uri);
          }
          onProgress?.call(bytes.length, total);
        }
        if (total != null && bytes.length != total) {
          throw HttpException('Cut short', uri: uri);
        }
        return bytes.takeBytes();
      }
      throw HttpException('Too many redirects', uri: address);
    } finally {
      client.close(force: true);
    }
  }
}
