import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/app_info_screen.dart';
import 'package:gecko_bible/update/changelog.dart';
import 'package:gecko_bible/update/updates.dart';
import 'package:shared_preferences/shared_preferences.dart';

String manifest(String version, int build, {String? apk}) => jsonEncode({
  'version': version,
  'build': build,
  'apk': apk ?? '$releasesAddress/download/v$version/gecko-bible.apk',
  'size': 4,
  'sha256': 'a' * 64,
  'changelog':
      '## $version (2027-01-01)\n- A new thing\n\n## 1.0.0\n- An old thing\n',
});

void main() {
  late SharedPreferences store;
  var calls = 0;
  var clock = DateTime(2027);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    store = await SharedPreferences.getInstance();
    calls = 0;
    clock = DateTime(2027);
  });

  Updates updates(String? answer, {int installedBuild = 10}) => Updates(
    store,
    installed: '1.0.0',
    installedBuild: installedBuild,
    now: () => clock,
    fetch: (_) async {
      calls++;
      if (answer == null) throw const SocketException('offline');
      return answer;
    },
  );

  test('the bundled changelog starts with this version', () {
    final releases = parseChangelog(File('CHANGELOG.md').readAsStringSync());
    expect(releases.first.version, appVersion);
    for (final release in releases) {
      expect(release.changes, isNotEmpty, reason: release.version);
    }
    expect(isNewerVersion('0.14.0', '0.9.0'), isTrue);
    expect(isNewerVersion('0.9.0', '0.14.0'), isFalse);
    expect(isNewerVersion('1.0', '1.0.0'), isFalse);
  });

  test('a newer version is offered, and announced only once', () async {
    final found = updates(manifest('1.1.0', 11));
    expect(await found.check(), Checked.newer);
    expect(found.offered!.version, '1.1.0');
    expect(found.offered!.releases.first.changes, ['A new thing']);
    expect(found.announce(), isNotNull);
    expect(found.announce(), isNull);
  });

  test('the same or an older version is not offered', () async {
    for (final build in [10, 9]) {
      final found = updates(manifest('1.0.0', build));
      expect(await found.check(), Checked.current);
      expect(found.latest, isNull);
    }
  });

  test('without internet nothing happens and it tries again later', () async {
    final found = updates(null);
    await found.checkQuietly();
    expect(found.latest, isNull);
    await found.checkQuietly();
    expect(calls, 2);
  });

  test('it looks by itself about once a day, and not at all if off', () async {
    final found = updates(manifest('1.1.0', 11));
    await found.checkQuietly();
    await found.checkQuietly();
    expect(calls, 1);
    clock = clock.add(const Duration(hours: 25));
    await found.checkQuietly();
    expect(calls, 2);

    found.automatic = false;
    clock = clock.add(const Duration(days: 3));
    await found.checkQuietly();
    expect(calls, 2);
  });

  test('what was found is remembered without a connection', () async {
    await updates(manifest('1.1.0', 11)).check();
    expect(updates(null).offered!.version, '1.1.0');
    // Once that version is installed there is nothing left to offer.
    expect(updates(null, installedBuild: 11).latest, isNull);
  });

  test('a skipped version is not offered again but a later one is', () async {
    final first = updates(manifest('1.1.0', 11));
    await first.check();
    first.skip();
    expect(first.offered, isNull);
    expect(first.latest, isNotNull);

    final second = updates(manifest('1.2.0', 12));
    await second.check();
    expect(second.offered!.version, '1.2.0');
  });

  test('anything but this project\'s releases is refused', () async {
    for (final answer in [
      manifest('1.1.0', 11, apk: 'https://example.com/gecko-bible.apk'),
      manifest('1.1.0', 11, apk: '$releasesAddress/download/../../../evil'),
      'Not Found',
      '{}',
    ]) {
      final found = updates(answer);
      expect(await found.check(), Checked.failed, reason: answer);
      expect(found.latest, isNull);
    }
  });

  test('reads a real server and treats errors as no answer', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) {
      // GitHub answers the "latest" address with a redirect.
      switch (request.uri.path) {
        case '/latest':
          request.response.redirect(Uri.parse('/file'));
        case '/file':
          request.response
            ..write(manifest('1.1.0', 11))
            ..close();
        default:
          request.response
            ..statusCode = HttpStatus.notFound
            ..close();
      }
    });
    Future<Checked> check(String path) => Updates(
      store,
      installed: '1.0.0',
      installedBuild: 10,
      address: Uri.parse('http://127.0.0.1:${server.port}/$path'),
    ).check();

    expect(await check('latest'), Checked.newer);
    expect(await check('missing'), Checked.failed);
  });

  test('the app can read what a release publishes', () async {
    final folder = Directory.systemTemp.createTempSync('release');
    addTearDown(() => folder.deleteSync(recursive: true));
    final apk = utf8.encode('not really an APK');
    File('${folder.path}/branded-4-life.apk').writeAsBytesSync(apk);
    final run = Process.runSync(
      'python3',
      ['tool/release_info.py', 'v$appVersion', folder.path],
      environment: {'PYTHONDONTWRITEBYTECODE': '1'},
    );
    expect(run.exitCode, 0, reason: '${run.stderr}');
    final update = Update.read(
      File('${folder.path}/update.json').readAsStringSync(),
    );
    expect(update.version, appVersion);
    expect(update.build, appBuild);
    expect(update.size, apk.length);
    expect(update.sha256, sha256.convert(apk).toString());
    expect(update.releases.first.version, appVersion);
  });
}
