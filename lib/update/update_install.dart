import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'updates.dart';

/// Hands a downloaded APK to Android, which asks the reader to confirm.
abstract class Installer {
  /// Returns "started", or "permission" if Android's settings were opened so
  /// the reader can allow installs from this app.
  Future<String> install(String path);

  /// Called with Android's status code when an install does not happen.
  set onFailed(void Function(int status) listener);
}

/// Talks to android_kotlin/MainActivity.kt.
class AndroidInstaller implements Installer {
  static const _channel = MethodChannel('gecko/update');

  @override
  Future<String> install(String path) async =>
      await _channel.invokeMethod<String>('install', {'path': path}) ?? '';

  @override
  set onFailed(void Function(int status) listener) =>
      _channel.setMethodCallHandler((call) async {
        if (call.method == 'failed') listener(call.arguments as int);
      });
}

enum Stage { idle, downloading, ready, installing }

/// Downloads a published APK inside the app and installs it. Nothing is
/// downloaded unless the reader asks.
class UpdateInstall extends ChangeNotifier {
  UpdateInstall({required this.folder, required this.installer}) {
    installer.onFailed = _failed;
  }

  /// Where downloads may be kept; Android may clear it when short of space.
  final Future<Directory> Function() folder;
  final Installer installer;

  // PackageInstaller status codes.
  static const _aborted = 3;
  static const _conflict = 5;
  static const _storage = 6;
  static const _incompatible = 7;

  var stage = Stage.idle;
  var received = 0;

  /// The size being downloaded, for the progress bar.
  var size = 0;

  /// Something the reader should know, or null.
  String? problem;

  HttpClient? _client;
  void Function()? _stop;
  var _cancelled = false;
  File? _apk;

  Future<Directory> _updates() async =>
      Directory('${(await folder()).path}/updates');

  Future<File> _fileFor(Update update) async =>
      File('${(await _updates()).path}/branded-4-life-${update.build}.apk');

  /// Picks up a download finished earlier, and removes ones no longer needed.
  Future<void> restore(Update? latest) async {
    if (stage == Stage.downloading) return;
    try {
      if (latest != null) {
        final file = await _fileFor(latest);
        if (await file.exists() && await file.length() == latest.size) {
          _apk = file;
          stage = Stage.ready;
          notifyListeners();
          return;
        }
      }
      final old = await _updates();
      if (await old.exists()) await old.delete(recursive: true);
      _apk = null;
      stage = Stage.idle;
      notifyListeners();
    } catch (_) {
      // Only tidying; a later download starts clean anyway.
    }
  }

  /// Returns true when the APK arrived whole and is ready to install.
  Future<bool> download(Update update) async {
    if (stage == Stage.downloading) return false;
    stage = Stage.downloading;
    received = 0;
    size = update.size;
    problem = null;
    _cancelled = false;
    _apk = null;
    notifyListeners();
    final client = _client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    File? part;
    try {
      final updates = await _updates();
      if (await updates.exists()) await updates.delete(recursive: true);
      await updates.create(recursive: true);
      final file = await _fileFor(update);
      part = File('${file.path}.part');
      await _fetch(client, update, part);
      final digest = await sha256.bind(part.openRead()).first;
      if (await part.length() != update.size ||
          digest.toString() != update.sha256) {
        throw const FormatException('The file does not match the release');
      }
      _apk = await part.rename(file.path);
      stage = Stage.ready;
      return true;
    } catch (error) {
      stage = Stage.idle;
      if (!_cancelled) {
        problem = error is FormatException
            ? 'The download was damaged. Please try again.'
            : 'The download stopped. Check your connection and try again.';
      }
      try {
        if (part != null && await part.exists()) await part.delete();
      } catch (_) {}
      return false;
    } finally {
      client.close(force: true);
      _client = null;
      notifyListeners();
    }
  }

  Future<void> _fetch(HttpClient client, Update update, File into) async {
    final response = await (await client.getUrl(update.download)).close();
    if (_cancelled) throw const HttpException('Cancelled');
    if (response.statusCode != HttpStatus.ok) {
      throw HttpException('Status ${response.statusCode}');
    }
    final file = await into.open(mode: FileMode.writeOnly);
    final done = Completer<void>();
    void fail(Object error) {
      if (!done.isCompleted) done.completeError(error);
    }

    var shown = -1;
    // Listened to by hand so that cancelling works while nothing arrives.
    final bytes = response
        .timeout(const Duration(seconds: 30))
        .listen(
          (chunk) {
            if (done.isCompleted) return;
            received += chunk.length;
            if (received > update.size) {
              return fail(const FormatException('Longer than the release'));
            }
            try {
              file.writeFromSync(chunk);
            } catch (error) {
              return fail(error);
            }
            final percent = received * 100 ~/ update.size;
            if (percent != shown) {
              shown = percent;
              notifyListeners();
            }
          },
          onError: fail,
          onDone: () {
            if (!done.isCompleted) done.complete();
          },
        );
    _stop = () => fail(const HttpException('Cancelled'));
    try {
      await done.future;
    } finally {
      _stop = null;
      unawaited(bytes.cancel());
      await file.close();
    }
  }

  void cancel() {
    if (stage != Stage.downloading) return;
    _cancelled = true;
    _stop?.call();
    _client?.close(force: true);
  }

  Future<void> install() async {
    final apk = _apk;
    if (apk == null || stage == Stage.downloading) return;
    problem = null;
    try {
      if (!await apk.exists()) {
        _apk = null;
        stage = Stage.idle;
        problem = 'The download is gone. Please download it again.';
      } else if (await installer.install(apk.path) == 'permission') {
        stage = Stage.ready;
        problem =
            'Allow installs from Branded 4 Life, come back, then tap '
            'Install.';
      } else {
        stage = Stage.installing;
      }
    } catch (_) {
      stage = Stage.ready;
      problem = 'Android could not start the install.';
    }
    notifyListeners();
  }

  void _failed(int status) {
    stage = _apk == null ? Stage.idle : Stage.ready;
    problem = switch (status) {
      _aborted => 'Install cancelled. It is downloaded, so you can try again.',
      _storage => 'There is not enough free space to install it.',
      _conflict || _incompatible =>
        'Android would not install it over this copy. Copy a backup of your '
            'marks before trying anything else.',
      _ => 'Android could not install this file.',
    };
    notifyListeners();
  }
}
