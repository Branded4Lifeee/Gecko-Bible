import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/update/update_install.dart';
import 'package:gecko_bible/update/updates.dart';

class FakeInstaller implements Installer {
  var answer = 'started';
  final asked = <String>[];
  void Function(int status)? failed;

  @override
  Future<String> install(String path) async {
    asked.add(path);
    return answer;
  }

  @override
  set onFailed(void Function(int status) listener) => failed = listener;
}

void main() {
  final apk = List.generate(300000, (i) => i % 251);
  late HttpServer server;
  late Directory folder;
  late FakeInstaller installer;
  late UpdateInstall install;

  /// What the server does with the next request.
  late void Function(HttpResponse response) answer;

  setUp(() async {
    folder = Directory.systemTemp.createTempSync('update');
    installer = FakeInstaller();
    install = UpdateInstall(folder: () async => folder, installer: installer);
    answer = (response) => response
      ..add(apk)
      ..close();
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) => answer(request.response));
  });

  tearDown(() async {
    await server.close(force: true);
    folder.deleteSync(recursive: true);
  });

  Update update({String? checksum, int build = 20}) => Update(
    version: '2.0.0',
    build: build,
    download: Uri.parse('http://127.0.0.1:${server.port}/app.apk'),
    size: apk.length,
    sha256: checksum ?? sha256.convert(apk).toString(),
    releases: const [],
  );

  List<String> files() => [
    for (final entry in folder.listSync(recursive: true))
      if (entry is File) entry.uri.pathSegments.last,
  ];

  test('downloads, checks and hands the file to Android', () async {
    final progress = <int>[];
    install.addListener(() => progress.add(install.received));
    expect(await install.download(update()), isTrue);
    expect(install.stage, Stage.ready);
    expect(install.problem, isNull);
    expect(progress.last, apk.length);
    expect(files(), ['branded-4-life-20.apk']);

    await install.install();
    expect(install.stage, Stage.installing);
    expect(File(installer.asked.single).readAsBytesSync(), apk);
  });

  test('a damaged or oversized file is thrown away', () async {
    expect(await install.download(update(checksum: 'a' * 64)), isFalse);
    expect(install.stage, Stage.idle);
    expect(install.problem, contains('damaged'));
    expect(files(), isEmpty);

    answer = (response) => response
      ..add([...apk, 1, 2, 3])
      ..close();
    expect(await install.download(update()), isFalse);
    expect(files(), isEmpty);
    await install.install();
    expect(installer.asked, isEmpty);
  });

  test('a lost connection or a missing file can be tried again', () async {
    answer = (response) => response
      ..statusCode = HttpStatus.notFound
      ..close();
    expect(await install.download(update()), isFalse);
    expect(install.problem, contains('connection'));

    answer = (response) => response
      ..add(apk)
      ..close();
    expect(await install.download(update()), isTrue);
    expect(install.problem, isNull);
  });

  test('cancelling stops quietly', () async {
    // Half the file, then silence.
    answer = (response) {
      response
        ..bufferOutput = false
        ..contentLength = apk.length
        ..add(apk.sublist(0, 1000));
      unawaited(response.flush());
    };
    final done = install.download(update());
    while (install.received == 0) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    install.cancel();
    expect(await done, isFalse);
    expect(install.stage, Stage.idle);
    expect(install.problem, isNull);
    expect(files(), isEmpty);
  });

  test('asks for permission, and says why an install did not happen', () async {
    await install.download(update());
    installer.answer = 'permission';
    await install.install();
    expect(install.stage, Stage.ready);
    expect(install.problem, contains('Allow installs'));

    installer.answer = 'started';
    await install.install();
    installer.failed!(3);
    expect(install.stage, Stage.ready);
    expect(install.problem, contains('cancelled'));
    installer.failed!(5);
    expect(install.problem, contains('backup'));
  });

  test('a finished download is kept until it is no longer needed', () async {
    await install.download(update());
    final later = UpdateInstall(
      folder: () async => folder,
      installer: installer,
    );
    await later.restore(update());
    expect(later.stage, Stage.ready);

    // Once installed there is nothing newer, so the file goes.
    await later.restore(null);
    expect(later.stage, Stage.idle);
    expect(files(), isEmpty);
  });
}
