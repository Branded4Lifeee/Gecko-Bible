import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/data/user_data.dart';
import 'package:gecko_bible/mine/your_year_screen.dart';
import 'package:gecko_bible/prayer/prayer_journal_screen.dart';
import 'package:gecko_bible/settings.dart';
import 'package:gecko_bible/study/sermon_presenter.dart';
import 'package:gecko_bible/study/sermons_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart';

import 'test_repository.dart';

void main() {
  late BibleRepository repository;
  setUpAll(() => repository = openTestRepository());
  tearDownAll(() => repository.close());

  Future<Settings> newSettings() async {
    SharedPreferences.setMockInitialValues({});
    return Settings(await SharedPreferences.getInstance());
  }

  test('a sermon steps through its title, each point, then its verses', () {
    final john = repository.book(58).name;
    final slides = sermonSlides(
      repository,
      'Grace',
      '# Loved first\nJohn 3:16 and John 3:16 again\n\n- Held, John 10:28-29',
    );
    expect(slides.map((s) => s.kind).toList(), [
      SlideKind.title,
      SlideKind.note,
      SlideKind.verse,
      SlideKind.note,
      SlideKind.verse,
      SlideKind.verse,
    ]);
    expect(slides[1].text, 'Loved first\nJohn 3:16 and John 3:16 again');
    expect(slides[2].label, '$john 3:16');
    expect(slides[2].text, contains('loved the world'));
    expect(slides[3].text, 'Held, John 10:28-29');
    expect([slides[4].label, slides[5].label], ['$john 10:28', '$john 10:29']);
    expect(sermonParagraphs('a\n\n\nb\n- c'), ['a', 'b', '- c']);
    expect(sermonSlides(repository, ' ', ''), isEmpty);
  });

  testWidgets('the presenter steps, and can leave the notes off', (
    tester,
  ) async {
    final slides = sermonSlides(repository, 'Grace', 'Loved\nJohn 3:16-17');
    await tester.pumpWidget(
      MaterialApp(home: SermonPresenterScreen(slides: slides)),
    );
    expect(find.text('Grace'), findsOneWidget);
    expect(find.text('1 / 4'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(find.text('Loved\nJohn 3:16-17'), findsOneWidget);
    await tester.tapAt(const Offset(700, 300));
    await tester.pump();
    expect(find.textContaining('loved the world'), findsOneWidget);
    await tester.tap(find.text('Notes shown'));
    await tester.pump();
    expect(find.text('Verses only'), findsOneWidget);
    // Still on the same verse, now the second of three.
    expect(find.text('2 / 3'), findsOneWidget);
    expect(find.textContaining('loved the world'), findsOneWidget);
    await tester.tapAt(const Offset(50, 300));
    await tester.tap(find.text('Leave the presenter'));
    await tester.pumpAndSettle();
  });

  test('a line of notes becomes a prayer waiting for an answer', () async {
    final settings = await newSettings();
    final id = prayFor(
      settings,
      '- For the sick in our town',
      'From sermon notes: Grace, 2026-12-13',
      now: DateTime(2026, 12, 13, 10),
    );
    final prayer = prayersIn(settings).single;
    expect(prayer.id, id);
    expect(prayer.text, 'For the sick in our town');
    expect(prayer.date, '2026-12-13');
    expect(prayer.answered, '');
    expect(prayer.note, 'From sermon notes: Grace, 2026-12-13');
  });

  testWidgets('Your year lists the prayers answered that year', (tester) async {
    final settings = await newSettings();
    final year = DateTime.now().year;
    savePrayers(settings, [
      Prayer(
        id: 'a',
        text: 'A job for Sam',
        date: '$year-01-02',
        answered: '$year-03-04',
        at: 1,
      ),
      Prayer(id: 'b', text: 'Still waiting', date: '$year-01-02', at: 2),
      Prayer(
        id: 'c',
        text: 'Last year',
        date: '${year - 1}-01-02',
        answered: '${year - 1}-02-02',
        at: 3,
      ),
    ]);
    await tester.pumpWidget(
      MaterialApp(
        home: YourYearScreen(
          repository: repository,
          userData: UserData(sqlite3.openInMemory()),
          settings: settings,
        ),
      ),
    );
    expect(find.text('ANSWERED PRAYERS'), findsOneWidget);
    expect(find.text('A job for Sam'), findsOneWidget);
    expect(
      find.text('Asked $year-01-02, answered $year-03-04'),
      findsOneWidget,
    );
    expect(find.text('Still waiting'), findsNothing);
    expect(find.text('Last year'), findsNothing);
    // Last year's answer makes that year one to choose.
    await tester.tap(find.text('${year - 1}'));
    await tester.pump();
    expect(find.text('Last year'), findsOneWidget);
  });
}
