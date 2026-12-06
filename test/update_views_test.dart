import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/app.dart';
import 'package:gecko_bible/app_info_screen.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/data/user_data.dart';
import 'package:gecko_bible/settings.dart';
import 'package:gecko_bible/ui/backdrop.dart';
import 'package:gecko_bible/update/update_install.dart';
import 'package:gecko_bible/update/updates.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart';

import 'test_repository.dart';

class _NoInstaller implements Installer {
  @override
  Future<String> install(String path) async => 'started';

  @override
  set onFailed(void Function(int status) listener) {}
}

/// Stands in for the download, which tests have no network for.
class FakeInstall extends UpdateInstall {
  FakeInstall()
    : super(
        folder: () async => Directory.systemTemp,
        installer: _NoInstaller(),
      );

  final _done = Completer<bool>();
  var installs = 0;

  @override
  Future<void> restore(Update? latest) async {}

  @override
  Future<bool> download(Update update) {
    stage = Stage.downloading;
    size = update.size;
    received = update.size ~/ 2;
    notifyListeners();
    return _done.future;
  }

  void finish() {
    stage = Stage.ready;
    notifyListeners();
    _done.complete(true);
  }

  @override
  Future<void> install() async => installs++;
}

void main() {
  late BibleRepository repository;
  setUpAll(() {
    Backdrop.animate = false;
    repository = openTestRepository();
  });
  tearDownAll(() => repository.close());

  final newer = jsonEncode({
    'version': '9.0.0',
    'build': 900,
    'apk': '$releasesAddress/download/v9.0.0/gecko-bible.apk',
    'size': 68000000,
    'sha256': 'a' * 64,
    'changelog': '## 9.0.0\n- A shiny new thing\n\n## 0.1.0\n- The start\n',
  });

  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<Updates> updates(String? answer, [FakeInstall? install]) async =>
      Updates(
        await SharedPreferences.getInstance(),
        installed: appVersion,
        installedBuild: appBuild,
        installer: install,
        fetch: (_) async => answer ?? (throw const SocketException('offline')),
      );

  Future<void> open(WidgetTester tester, Updates found, {Key? key}) async {
    await tester.pumpWidget(
      GeckoBibleApp(
        key: key,
        repository: repository,
        settings: Settings(await SharedPreferences.getInstance()),
        userData: UserData(sqlite3.openInMemory()),
        updates: found,
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('a new version is announced with the changelog, then waits', (
    tester,
  ) async {
    await open(tester, await updates(newer));
    expect(find.text('Version 9.0.0 is ready'), findsWidgets);
    expect(find.text('A shiny new thing'), findsOneWidget);
    expect(find.text('The start'), findsOneWidget);
    expect(find.text('Download in the browser'), findsOneWidget);

    await tester.tap(find.text('Later'));
    await tester.pumpAndSettle();
    expect(find.text('Download in the browser'), findsNothing);
    // It stays on Today, without a connection, but does not pop up again.
    await open(tester, await updates(null), key: const ValueKey('again'));
    expect(find.text('Download in the browser'), findsNothing);
    await tester.tap(find.text('Version 9.0.0 is ready'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Skip this version'));
    await tester.pumpAndSettle();
    expect(find.text('Version 9.0.0 is ready'), findsNothing);
  });

  testWidgets('downloads in the app and goes on to install', (tester) async {
    final install = FakeInstall();
    await open(tester, await updates(newer, install));
    await tester.tap(find.text('Download and install (68 MB)'));
    await tester.pump();
    expect(find.text('Downloading 34 of 68 MB'), findsNWidgets(2));

    install.finish();
    await tester.pumpAndSettle();
    expect(install.installs, 1);
    expect(find.text('Install'), findsOneWidget);
  });

  testWidgets('a download left running never pops up an installer', (
    tester,
  ) async {
    final install = FakeInstall();
    await open(tester, await updates(newer, install));
    await tester.tap(find.text('Download and install (68 MB)'));
    await tester.pump();
    await tester.tap(find.text('Later'));
    await tester.pumpAndSettle();
    expect(find.text('Downloading 34 of 68 MB'), findsOneWidget);

    install.finish();
    await tester.pumpAndSettle();
    expect(install.installs, 0);
    expect(find.text('Downloaded. Tap to install.'), findsOneWidget);
  });

  testWidgets('without internet the app opens as usual', (tester) async {
    await open(tester, await updates(null));
    expect(find.text('Continue in\nGenesis 1'), findsOneWidget);
    expect(find.textContaining('is ready'), findsNothing);
    expect(find.byType(BottomSheet), findsNothing);
  });

  testWidgets('About checks on request and lists every version', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: AppInfoScreen(updates: await updates(null))),
    );
    final check = find.text('Check for updates');
    final page = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(check, 200, scrollable: page);
    await tester.tap(check);
    await tester.pumpAndSettle();
    expect(find.textContaining('Could not check'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text("What's new"),
      -200,
      scrollable: page,
    );
    await tester.tap(find.text("What's new"));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    expect(find.textContaining('Version $appVersion'), findsWidgets);
    expect(find.textContaining('on this phone'), findsOneWidget);
  });
}
