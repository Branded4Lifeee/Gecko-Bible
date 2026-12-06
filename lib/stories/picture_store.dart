import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

import '../update/updates.dart';
import '../voice/voice_store.dart';

/// The two sets of pictures, each published as one pack: the story books'
/// pictures, and the engravings that sit beside the scripture.
enum PictureSet {
  stories(50),
  art(100);

  const PictureSet(this.items);

  /// How many stories or engravings the whole set has.
  final int items;
}

/// Something to tell the reader, said plainly.
class PictureProblem implements Exception {
  const PictureProblem(this.message);

  final String message;

  @override
  String toString() => message;
}

class _Item {
  const _Item(this.at, this.parts, this.sha256);

  final int at;
  final List<int> parts;
  final String sha256;

  int get length => parts.fold(0, (sum, part) => sum + part);
}

/// What a pack holds: tool/build_pictures.py writes it.
class PictureIndex {
  PictureIndex._(this._items);

  factory PictureIndex.read(String text) {
    final data = jsonDecode(text) as Map;
    if (data['v'] != 1) throw const FormatException('Unknown picture list');
    return PictureIndex._({
      for (final MapEntry(:key, :value) in (data['items'] as Map).entries)
        key as String: _Item(
          (value as Map)['at'] as int,
          (value['parts'] as List).cast<int>(),
          value['sha256'] as String,
        ),
    });
  }

  final Map<String, _Item> _items;

  Iterable<String> get keys => _items.keys;

  /// Bytes in the whole set.
  int get size => _items.values.fold(0, (sum, item) => sum + item.length);
}

/// Keeps downloaded pictures on the phone. Nothing is fetched unless the
/// reader opens a story or asks for the lot.
class PictureStore extends ChangeNotifier {
  PictureStore({required this.folder, Fetch? fetch})
    : _fetch = fetch ?? VoiceStore.download;

  final Future<Directory> Function() folder;
  final Fetch _fetch;
  final _indexes = <PictureSet, PictureIndex>{};
  final _have = <PictureSet, Map<String, List<File>>>{};

  /// The pictures of one story or engraving if they are known to be on the
  /// phone, without waiting. [scan] learns what is there when the app opens.
  List<File>? peek(PictureSet set, String key) => _have[set]?[key];

  /// Looks over what is on the phone.
  Future<void> scan() async {
    for (final set in PictureSet.values) {
      final directory = await _of(set);
      if (!await directory.exists()) continue;
      await for (final entry in directory.list()) {
        if (entry is! Directory) continue;
        await kept(set, entry.uri.pathSegments.lastWhere((p) => p.isNotEmpty));
      }
    }
    notifyListeners();
  }

  void _know(PictureSet set, String key, List<File> files) =>
      (_have[set] ??= {})[key] = files;

  static const release = 'pictures-1';

  static Uri releaseAddress(String file) =>
      Uri.parse('$releasesAddress/download/$release/$file');

  Future<Directory> _of(PictureSet set) async =>
      Directory('${(await folder()).path}/pictures/${set.name}');

  static var _writes = 0;

  static Future<void> _keep(File file, List<int> bytes) async {
    await file.parent.create(recursive: true);
    final part = File('${file.path}.${_writes++}.part');
    await part.writeAsBytes(bytes, flush: true);
    await part.rename(file.path);
  }

  /// The pictures of one story or engraving, if they are all on the phone.
  Future<List<File>?> kept(PictureSet set, String key) async {
    final directory = '${(await _of(set)).path}/$key';
    final done = File('$directory/done');
    if (!await done.exists()) return null;
    final count = int.tryParse(await done.readAsString());
    if (count == null) return null;
    final files = [for (var i = 0; i < count; i++) File('$directory/$i.webp')];
    for (final file in files) {
      if (!await file.exists()) return null;
    }
    _know(set, key, files);
    return files;
  }

  Future<PictureIndex> index(PictureSet set, {bool refresh = false}) async {
    if (!refresh) {
      if (_indexes[set] case final index?) return index;
    }
    final file = File('${(await _of(set)).path}/list.json');
    if (!refresh && await file.exists()) {
      try {
        return _indexes[set] = PictureIndex.read(await file.readAsString());
      } on FormatException {
        await file.delete();
      }
    }
    final bytes = await _fetch(releaseAddress('${set.name}.json'));
    if (bytes == null) {
      throw const PictureProblem("The pictures aren't ready to download yet.");
    }
    final index = PictureIndex.read(utf8.decode(bytes));
    await _keep(file, bytes);
    return _indexes[set] = index;
  }

  /// The pictures of one story or engraving, downloading them if needed.
  Future<List<File>> item(PictureSet set, String key) async {
    final here = await kept(set, key);
    if (here != null) return here;
    try {
      var list = await index(set);
      if (!list._items.containsKey(key)) {
        list = await index(set, refresh: true);
      }
      final entry = list._items[key];
      if (entry == null) {
        throw const PictureProblem(
          "The pictures aren't ready to download yet.",
        );
      }
      final bytes = await _fetch(
        releaseAddress('${set.name}.pack'),
        from: entry.at,
        length: entry.length,
      );
      if (bytes == null || sha256.convert(bytes).toString() != entry.sha256) {
        // The list may be older than the pack.
        await index(set, refresh: true);
        throw const PictureProblem('The download was damaged. Try again.');
      }
      final directory = '${(await _of(set)).path}/$key';
      final files = <File>[];
      var at = 0;
      for (var i = 0; i < entry.parts.length; i++) {
        final file = File('$directory/$i.webp');
        await _keep(file, bytes.sublist(at, at + entry.parts[i]));
        at += entry.parts[i];
        files.add(file);
      }
      await _keep(File('$directory/done'), utf8.encode('${files.length}'));
      _know(set, key, files);
      notifyListeners();
      return files;
    } on PictureProblem {
      rethrow;
    } catch (error) {
      debugPrint('Picture download failed: $error');
      throw const PictureProblem(
        "Couldn't download the pictures. Check your connection.",
      );
    }
  }

  /// Downloads a whole set, saying how far along it is. Stops when [stop]
  /// answers true.
  Future<void> all(
    PictureSet set, {
    void Function(int done, int total)? onProgress,
    bool Function()? stop,
  }) async {
    final PictureIndex list;
    try {
      list = await index(set, refresh: true);
    } on PictureProblem {
      rethrow;
    } catch (error) {
      debugPrint('Picture list failed: $error');
      throw const PictureProblem(
        "Couldn't download the pictures. Check your connection.",
      );
    }
    final keys = list.keys.toList()..sort();
    for (var i = 0; i < keys.length; i++) {
      if (stop?.call() ?? false) return;
      await item(set, keys[i]);
      onProgress?.call(i + 1, keys.length);
    }
  }

  /// How many stories or engravings of [set] are on the phone, and their
  /// size in bytes.
  Future<({int items, int bytes})> onPhone(PictureSet set) async {
    final directory = await _of(set);
    if (!await directory.exists()) return (items: 0, bytes: 0);
    var items = 0, bytes = 0;
    await for (final entry in directory.list(recursive: true)) {
      if (entry is! File) continue;
      bytes += await entry.length();
      if (entry.uri.pathSegments.last == 'done') items++;
    }
    return (items: items, bytes: bytes);
  }

  Future<void> remove(PictureSet set) async {
    final directory = await _of(set);
    if (await directory.exists()) await directory.delete(recursive: true);
    _indexes.remove(set);
    _have.remove(set);
    notifyListeners();
  }
}
