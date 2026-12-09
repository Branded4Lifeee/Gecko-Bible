import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/app.dart';
import 'package:gecko_bible/data/backup.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/data/user_data.dart';
import 'package:gecko_bible/device/device.dart';
import 'package:gecko_bible/marks_screen.dart';
import 'package:gecko_bible/plans_screen.dart';
import 'package:gecko_bible/settings.dart';
import 'package:gecko_bible/study/mark_bar.dart';
import 'package:gecko_bible/ui/backdrop.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart';

import 'test_repository.dart';

void main() {
  late BibleRepository repository;
  setUpAll(() {
    Backdrop.animate = false;
    repository = openTestRepository();
  });
  tearDownAll(() => repository.close());
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<Settings> newSettings() async =>
      Settings(await SharedPreferences.getInstance());
  UserData newData() => UserData(sqlite3.openInMemory());
  const verse = Passage(58, 3, 16);

  /// Stands in for the phone, noting what it is asked.
  List<MethodCall> phone(
    WidgetTester tester, [
    Object? Function(MethodCall call)? answer,
  ]) {
    final calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      Device.channel,
      (call) async {
        calls.add(call);
        return answer?.call(call);
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        Device.channel,
        null,
      ),
    );
    return calls;
  }

  Future<void> show(
    WidgetTester tester,
    Widget screen, {
    Device? device = const Device(),
  }) async {
    await tester.pumpWidget(
      DeviceScope(
        device: device,
        child: MaterialApp(home: screen),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('backup', () {
    test('carries marks and plan progress to a fresh install', () async {
      final settings = await newSettings();
      final data = newData();
      data.save(verse, const Mark(note: 'loved'));
      settings.activePlan = 'john';
      settings.setDayRead('john', 2, true);
      settings.setDayRead('john', 0, true);
      final text = makeBackup(data, settings);

      SharedPreferences.setMockInitialValues({});
      final fresh = await newSettings();
      final restored = newData();
      expect(restoreBackup(text, restored, fresh), (
        marks: 1,
        plans: 1,
        lists: 0,
      ));
      expect(restored.mark(verse).note, 'loved');
      expect(fresh.daysRead('john'), {0, 2});
      expect(fresh.activePlan, 'john');
      // Older versions can still read the marks.
      expect(newData().restore(text).marks, 1);
    });

    test('adds to what is there and keeps the plan in use', () async {
      final settings = await newSettings();
      settings.activePlan = 'nt';
      settings.setDayRead('john', 5, true);
      final text = jsonEncode({
        'geckoBible': 1,
        'marks': <Object>[],
        'plans': {
          'john': [1, 99, -1],
          'unknown': [0],
        },
        'activePlan': 'john',
      });
      expect(restoreBackup(text, newData(), settings), (
        marks: 0,
        plans: 1,
        lists: 0,
      ));
      expect(settings.daysRead('john'), {1, 5});
      expect(settings.activePlan, 'nt');
    });

    test('reads marks-only backups and rejects damaged ones whole', () async {
      final settings = await newSettings();
      final data = newData()..save(verse, const Mark(bookmarked: true));
      expect(restoreBackup(data.backup(), newData(), settings), (
        marks: 1,
        plans: 0,
        lists: 0,
      ));

      final target = newData();
      for (final text in [
        'hello',
        '[]',
        '{"geckoBible":1,"marks":[],"plans":{"john":"all"}}',
        '{"geckoBible":1,"marks":[[1]],"plans":{"john":[0]}}',
      ]) {
        expect(
          () => restoreBackup(text, target, settings),
          throwsFormatException,
          reason: text,
        );
      }
      expect(settings.daysRead('john'), isEmpty);
      expect(target.all(), isEmpty);
    });

    testWidgets('saves to a file and restores from one', (tester) async {
      final settings = await newSettings();
      final data = newData()..save(verse, const Mark(note: 'loved'));
      String? file;
      final calls = phone(tester, (call) {
        if (call.method == 'open') return file;
        file = (call.arguments as Map)['text'] as String;
        return true;
      });
      Future<void> choose(String item) async {
        await tester.tap(find.byTooltip('Back up and restore'));
        await tester.pumpAndSettle();
        await tester.tap(find.text(item));
        await tester.pumpAndSettle();
      }

      await show(
        tester,
        MarksScreen(repository: repository, userData: data, settings: settings),
      );
      await choose('Save a backup file');
      expect(find.text('Backup saved.'), findsOneWidget);
      final name = (calls.single.arguments as Map)['name'] as String;
      expect(name, matches(r'^branded-4-life-backup-\d{4}-\d\d-\d\d\.json$'));

      data.save(verse, const Mark());
      tester.state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger))
        ..removeCurrentSnackBar();
      await choose('Restore from a file');
      expect(find.text('Restored 1 mark.'), findsOneWidget);
      expect(data.mark(verse).note, 'loved');
    });

    testWidgets('without a phone only the text ways are offered', (
      tester,
    ) async {
      await show(
        tester,
        MarksScreen(
          repository: repository,
          userData: newData(),
          settings: await newSettings(),
        ),
        device: null,
      );
      await tester.tap(find.byTooltip('Back up and restore'));
      await tester.pumpAndSettle();
      expect(find.text('Copy a backup as text'), findsOneWidget);
      expect(find.text('Save a backup file'), findsNothing);
    });
  });

  testWidgets('a verse can be shared with its reference', (tester) async {
    final calls = phone(tester);
    final bar = Scaffold(
      body: MarkBar(
        userData: newData(),
        passage: verse,
        quote: 'For God so loved\n— John 3:16',
      ),
    );
    await show(tester, bar);
    await tester.tap(find.byTooltip('Share verse'));
    expect(calls.single.method, 'share');
    expect(
      (calls.single.arguments as Map)['text'],
      'For God so loved\n— John 3:16',
    );

    await show(tester, bar, device: null);
    expect(find.byTooltip('Share verse'), findsNothing);
  });

  group('daily reminder', () {
    Future<Settings> plans(WidgetTester tester) async {
      final settings = await newSettings();
      await show(
        tester,
        PlansScreen(
          repository: repository,
          settings: settings,
          userData: UserData(sqlite3.openInMemory()),
        ),
      );
      return settings;
    }

    Object? minutes(MethodCall call) => (call.arguments as Map)['minutes'];

    testWidgets('is off until turned on, and can be moved and stopped', (
      tester,
    ) async {
      final calls = phone(
        tester,
        (call) => call.method == 'allowNotifications' ? true : null,
      );
      final settings = await plans(tester);
      expect(settings.reminderMinutes, isNull);
      expect(calls, isEmpty);

      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(settings.reminderMinutes, 8 * 60);
      expect(minutes(calls.last), 8 * 60);
      expect(find.text('Every day around 8:00 AM'), findsOneWidget);

      await tester.tap(find.text('Change the time'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('PM'));
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(settings.reminderMinutes, 20 * 60);

      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(settings.reminderMinutes, isNull);
      expect(calls.last.method, 'reminder');
      expect(minutes(calls.last), isNull);
    });

    testWidgets('stays off when notifications are not allowed', (tester) async {
      final calls = phone(tester, (call) => false);
      final settings = await plans(tester);
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(settings.reminderMinutes, isNull);
      await tester.tap(find.text('Settings'));
      expect(calls.last.method, 'notificationSettings');
    });

    testWidgets('is set again each time the app opens', (tester) async {
      SharedPreferences.setMockInitialValues({'reminder': 450});
      final calls = phone(tester);
      await tester.pumpWidget(
        GeckoBibleApp(
          repository: repository,
          settings: await newSettings(),
          userData: newData(),
          device: const Device(),
        ),
      );
      await tester.pumpAndSettle();
      expect(calls.single.method, 'reminder');
      expect(minutes(calls.single), 450);
    });
  });
}
