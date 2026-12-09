import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/data/study_share.dart';
import 'package:gecko_bible/data/user_data.dart';
import 'package:gecko_bible/device/device.dart';
import 'package:gecko_bible/lists/lists_screen.dart';
import 'package:gecko_bible/marks_screen.dart';
import 'package:gecko_bible/settings.dart';
import 'package:gecko_bible/study/share_study.dart';
import 'package:gecko_bible/study/study_pdf.dart';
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

  UserData newData() => UserData(sqlite3.openInMemory());
  const john = 58;

  Study notes() => Study.fromMarks('Love', [
    (
      const Passage(john, 3, 16),
      const Mark(note: 'The whole gospel', highlight: 1),
    ),
    (const Passage(john, 13, 34), const Mark(note: 'A new command')),
    (const Passage(john, 1, 1), const Mark(bookmarked: true)),
  ]);

  group('the file', () {
    test('keeps the places, notes and highlights', () {
      final study = notes();
      // A bookmark on its own is not a note.
      expect(study.entries, hasLength(2));
      final back = readStudy(repository, studyFile(repository, study));
      expect(back.skipped, 0);
      expect(back.study.kind, StudyKind.notes);
      expect(back.study.title, 'Love');
      final first = back.study.entries.first;
      expect([first.book, first.chapter, first.verse], [john, 3, 16]);
      expect(first.note, 'The whole gospel');
      expect(first.highlight, 1);
      expect(back.study.entries.last.highlight, isNull);
    });

    test('a list keeps whole books and chapters', () {
      final study = Study.fromList('Gospels', const [
        ListItem(40),
        ListItem(john, 3),
        ListItem(john, 3, 16),
      ]);
      final back = readStudy(repository, studyFile(repository, study)).study;
      expect(back.kind, StudyKind.list);
      expect(
        [for (final e in back.entries) (e.book, e.chapter, e.verse)],
        [(40, 0, 0), (john, 3, 0), (john, 3, 16)],
      );
    });

    test('goes through a code, even in the middle of a message', () {
      final code = studyCode(repository, notes());
      expect(code, startsWith('gecko-study:'));
      expect(code.contains(RegExp(r'\s')), isFalse);
      final back = readStudy(
        repository,
        'Here is my study on love!\n$code\nSee you Sunday.',
      );
      expect(back.study.entries, hasLength(2));
      expect(back.study.title, 'Love');
    });

    test('is found inside other words', () {
      final text = 'My study: ${studyFile(repository, notes())} thanks';
      expect(readStudy(repository, text).study.entries, hasLength(2));
    });

    test('is refused when it is not a study', () {
      for (final text in [
        '',
        'hello',
        '{}',
        '{"geckoBible":1,"marks":[]}',
        'gecko-study:',
        'gecko-study:notacode',
        '{"geckoStudy":2,"kind":"list","title":"x","entries":[]}',
        '{"geckoStudy":1,"kind":"poem","title":"x","entries":[]}',
        '{"geckoStudy":1,"kind":"list","title":"x","entries":[["JHN","a",0]]}',
        '{"geckoStudy":1,"kind":"notes","title":"x","entries":[["JHN",3,16,"n",9]]}',
        '{"geckoStudy":1,"kind":"notes","title":"x","entries":[["JHN",3,16,5]]}',
        '{"geckoStudy":1,"kind":"list","title":"x","entries":[["JHN",-1,0]]}',
      ]) {
        expect(
          () => readStudy(repository, text),
          throwsFormatException,
          reason: text,
        );
      }
    });

    test('leaves out places this version does not have', () {
      final code = repository.book(john).code;
      final text = jsonEncode({
        'geckoStudy': 1,
        'kind': 'list',
        'title': 'From a newer app',
        'entries': [
          [code, 3, 16],
          ['ZZZ', 1, 1],
          [code, 999, 1],
        ],
      });
      final back = readStudy(repository, text);
      expect(back.study.entries, hasLength(1));
      expect(back.skipped, 2);
    });

    test('a long title is cut and a blank one named', () {
      final long = jsonEncode({
        'geckoStudy': 1,
        'kind': 'list',
        'title': 'x' * 500,
        'entries': <Object>[],
      });
      expect(readStudy(repository, long).study.title, hasLength(120));
      final blank = long.replaceFirst('x' * 500, '  ');
      expect(readStudy(repository, blank).study.title, 'A shared study');
    });

    test('names its file safely', () {
      expect(
        studyFileName('My Study: John 3/16!'),
        'gecko-study-my-study-john-3-16',
      );
      expect(studyFileName('???'), 'gecko-study-notes');
    });

    test('reads as plain words with the verses written out', () {
      final text = studyText(repository, notes());
      expect(text, startsWith('Love\n\n'));
      expect(text, contains('John 3:16\n'));
      expect(text, contains('Note: The whole gospel'));
      expect(text, contains(repository.verseText(const Passage(john, 3, 16))));
    });
  });

  group('adding a study', () {
    test('a list becomes a new list, and a second time adds nothing', () {
      final data = newData();
      final study = Study.fromList('Gospels', const [
        ListItem(40),
        ListItem(john, 3, 16),
      ]);
      final first = addStudy(data, study);
      expect(first.added, 2);
      expect(data.lists().single.name, 'Gospels');
      expect(data.items(data.lists().single.id), hasLength(2));
      final again = addStudy(data, study);
      expect((again.added, again.kept), (0, 2));
      expect(data.lists(), hasLength(1));
    });

    test('a list joins the reader\'s list of the same name', () {
      final data = newData();
      final mine = data.createList('Gospels');
      data.addItem(mine, const ListItem(40));
      final got = addStudy(
        data,
        Study.fromList('Gospels', const [ListItem(40), ListItem(john, 3)]),
      );
      expect(got.added, 1);
      expect(data.lists(), hasLength(1));
      expect(data.items(mine), const [ListItem(40), ListItem(john, 3)]);
    });

    test('notes go into a folder and keep what the reader wrote', () {
      final data = newData();
      const own = Passage(john, 13, 34);
      data.save(own, const Mark(note: 'My own thought', highlight: 2));
      final got = addStudy(data, notes());
      expect((got.added, got.kept), (1, 1));
      final sixteen = data.mark(const Passage(john, 3, 16));
      expect(sixteen.note, 'The whole gospel');
      expect(sixteen.highlight, 1);
      expect(sixteen.folder, 'Love');
      expect(data.folders(), ['Love']);
      // The reader's own note stays, and is not moved into the folder.
      expect(data.mark(own).note, 'My own thought');
      expect(data.mark(own).folder, '');
      // The same study again changes nothing and loses nothing.
      final twice = addStudy(data, notes());
      expect(twice.kept, 1);
      expect(data.mark(own).note, 'My own thought');
    });

    test('a highlight is added where there was only a bookmark', () {
      final data = newData();
      const place = Passage(john, 3, 16);
      data.save(place, const Mark(bookmarked: true));
      addStudy(data, notes());
      final got = data.mark(place);
      expect(got.bookmarked, isTrue);
      expect(got.note, 'The whole gospel');
      expect(got.highlight, 1);
    });
  });

  group('on the phone', () {
    Future<Settings> newSettings() async {
      SharedPreferences.setMockInitialValues({});
      return Settings(await SharedPreferences.getInstance());
    }

    List<MethodCall> phone(
      WidgetTester tester, [
      Object? Function(MethodCall)? answer,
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

    String? copied;
    void clipboard(WidgetTester tester, {String? holding}) {
      copied = holding;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String;
          }
          if (call.method == 'Clipboard.getData') {
            return copied == null ? null : {'text': copied};
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
    }

    Future<void> show(
      WidgetTester tester,
      Widget screen, {
      Device? device = const Device(),
    }) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        DeviceScope(
          device: device,
          child: MaterialApp(home: screen),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('a list is sent as text, as a file, or as a code', (
      tester,
    ) async {
      final calls = phone(tester);
      clipboard(tester);
      final data = newData();
      final list = data.createList('For Mom');
      data.addItem(list, const ListItem(john, 3, 16));
      final folder = Directory.systemTemp.createTempSync('study');
      addTearDown(() => folder.deleteSync(recursive: true));
      await show(
        tester,
        Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => showShareStudy(
                  context,
                  repository: repository,
                  study: Study.fromList('For Mom', data.items(list)),
                  folder: () async => folder,
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('Share "For Mom"'), findsOneWidget);
      expect(find.text('1 place'), findsOneWidget);
      await tester.tap(find.text('Send as text'));
      await tester.pumpAndSettle();
      expect(calls.single.method, 'share');
      expect((calls.single.arguments as Map)['text'], contains('John 3:16'));

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(find.text('Send as a study file'));
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      expect(calls.last.method, 'shareFile');
      expect((calls.last.arguments as Map)['name'], 'gecko-study-for-mom.json');
      expect((calls.last.arguments as Map)['type'], 'application/json');
      final sent = File('${folder.path}/share/gecko-study-for-mom.json');
      expect(
        readStudy(repository, sent.readAsStringSync()).study.title,
        'For Mom',
      );

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Copy a study code'));
      await tester.pumpAndSettle();
      expect(copied, startsWith('gecko-study:'));
      expect(
        find.text('Study code copied. Paste it into a message.'),
        findsOneWidget,
      );
    });

    testWidgets('a study is made into a PDF and sent', (tester) async {
      final calls = phone(tester);
      clipboard(tester);
      final folder = Directory.systemTemp.createTempSync('studypdf');
      addTearDown(() => folder.deleteSync(recursive: true));
      await show(
        tester,
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showShareStudy(
                context,
                repository: repository,
                study: notes(),
                folder: () async => folder,
                fonts: () => PdfFonts.load(
                  (path) async =>
                      ByteData.sublistView(File(path).readAsBytesSync()),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(find.text('Send as a PDF'));
        await Future<void>.delayed(const Duration(seconds: 2));
      });
      await tester.pumpAndSettle();
      expect(calls.last.method, 'shareFile');
      expect((calls.last.arguments as Map)['name'], 'gecko-study-love.pdf');
      expect((calls.last.arguments as Map)['type'], 'application/pdf');
      final pdf = File('${folder.path}/share/gecko-study-love.pdf');
      expect(
        String.fromCharCodes(pdf.readAsBytesSync().sublist(0, 5)),
        '%PDF-',
      );
    });

    testWidgets('a phone without the bridge can still copy a code', (
      tester,
    ) async {
      clipboard(tester);
      await show(
        tester,
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showShareStudy(
                context,
                repository: repository,
                study: notes(),
              ),
              child: const Text('open'),
            ),
          ),
        ),
        device: null,
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('Send as text'), findsNothing);
      expect(find.text('Save a study file'), findsNothing);
      expect(find.text('Copy a study code'), findsOneWidget);
    });

    testWidgets('a pasted code is previewed, then added', (tester) async {
      final calls = phone(tester);
      final code = studyCode(repository, notes());
      clipboard(tester, holding: 'Look at this:\n$code');
      final data = newData();
      final settings = await newSettings();
      await show(
        tester,
        ListsScreen(repository: repository, userData: data, settings: settings),
      );
      await tester.tap(find.text('Open a study someone sent'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Paste a study code'));
      await tester.pumpAndSettle();
      expect(find.text('Add "Love"?'), findsOneWidget);
      expect(
        find.textContaining('2 places with notes or highlights'),
        findsOneWidget,
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(data.all(), isEmpty);

      await tester.tap(find.text('Open a study someone sent'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Paste a study code'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      expect(data.all(), hasLength(2));
      expect(find.text('Added 2 places to the folder "Love".'), findsOneWidget);
      expect(calls, isEmpty);
    });

    testWidgets('a file from the phone is read the same way', (tester) async {
      final file = studyFile(
        repository,
        Study.fromList('Psalms', [ListItem(18, 23)]),
      );
      final calls = phone(
        tester,
        (call) => call.method == 'open' ? file : null,
      );
      final data = newData();
      await show(
        tester,
        ListsScreen(
          repository: repository,
          userData: data,
          settings: await newSettings(),
        ),
      );
      await tester.tap(find.text('Open a study someone sent'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open a study file'));
      await tester.pumpAndSettle();
      expect(calls.single.method, 'open');
      expect(find.text('1 place, as a new reading list.'), findsOneWidget);
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      expect(data.lists().single.name, 'Psalms');
      expect(find.text('Added 1 place to "Psalms".'), findsOneWidget);
    });

    testWidgets('something else is refused plainly', (tester) async {
      clipboard(tester, holding: 'just some words');
      final data = newData();
      await show(
        tester,
        ListsScreen(
          repository: repository,
          userData: data,
          settings: await newSettings(),
        ),
        device: null,
      );
      await tester.tap(find.text('Open a study someone sent'));
      await tester.pumpAndSettle();
      expect(find.text('Open a study file'), findsNothing);
      await tester.tap(find.text('Paste a study code'));
      await tester.pumpAndSettle();
      expect(find.text('That is not a Branded 4 Life study.'), findsOneWidget);
      expect(data.lists(), isEmpty);
    });

    testWidgets('the notes screen shares one folder', (tester) async {
      clipboard(tester);
      final data = newData();
      data.save(
        const Passage(john, 3, 16),
        const Mark(note: 'Gospel', folder: 'Love'),
      );
      data.save(
        const Passage(john, 1, 1),
        const Mark(note: 'Beginning', folder: 'Word'),
      );
      await show(
        tester,
        MarksScreen(
          repository: repository,
          userData: data,
          settings: await newSettings(),
        ),
      );
      await tester.tap(find.widgetWithText(ChoiceChip, 'Love'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Share notes'));
      await tester.pumpAndSettle();
      expect(find.text('Share "Love"'), findsOneWidget);
      await tester.tap(find.text('Share "Love"'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Copy a study code'));
      await tester.pumpAndSettle();
      final sent = readStudy(repository, copied!).study;
      expect(sent.title, 'Love');
      expect(sent.entries.single.note, 'Gospel');
    });
  });
}
