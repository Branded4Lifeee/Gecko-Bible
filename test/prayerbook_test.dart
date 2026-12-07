import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/data/prayerbook.dart';
import 'package:gecko_bible/prayer/church_year.dart';
import 'package:gecko_bible/prayer/daily_prayer_screen.dart';
import 'package:gecko_bible/prayer/prayer_book_screen.dart';
import 'package:gecko_bible/prayer/scripture_ref.dart';
import 'package:gecko_bible/settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_repository.dart';

void main() {
  late BibleRepository repository;
  setUpAll(() => repository = openTestRepository());
  tearDownAll(() => repository.close());

  PrayerBookRepository prayer() => repository.prayer;
  ChurchDay on(int y, int m, int d) => prayer().churchDay(DateTime(y, m, d));

  group('the church year', () {
    test('finds Easter and the first Sunday of Advent', () {
      DateTime day(int days) =>
          DateTime.fromMillisecondsSinceEpoch(days * 86400000, isUtc: true);
      expect(day(easterDays(2024)), DateTime.utc(2024, 3, 31));
      expect(day(easterDays(2025)), DateTime.utc(2025, 4, 20));
      expect(day(easterDays(2026)), DateTime.utc(2026, 4, 5));
      expect(day(easterDays(2027)), DateTime.utc(2027, 3, 28));
      expect(day(adventDays(2025)), DateTime.utc(2025, 11, 30));
      expect(day(adventDays(2026)), DateTime.utc(2026, 11, 29));
      // Christmas on a Sunday: Advent begins four weeks before.
      expect(day(adventDays(2022)), DateTime.utc(2022, 11, 27));
    });

    test('Year One begins at Advent before an odd-numbered year', () {
      expect(on(2026, 12, 7).year, 1);
      expect(on(2027, 3, 1).year, 1);
      expect(on(2027, 11, 27).year, 1);
      expect(on(2027, 11, 28).year, 2);
      expect(on(2025, 12, 7).year, 2);
    });

    test('places a weekday of Advent', () {
      final day = on(2026, 12, 7);
      expect(day.season, Season.advent);
      expect(day.week, 'advent2');
      expect(day.day, 'Monday');
      expect(day.collect, 'Second Sunday of Advent');
      expect(day.weekName, 'Week of 2 Advent');
    });

    test('places the days around Christmas by their dates', () {
      expect(on(2026, 12, 24).day, 'Dec 24');
      expect(on(2026, 12, 25).week, 'christmas');
      expect(on(2026, 12, 25).day, 'Dec 25');
      expect(on(2026, 12, 27).day, 'sun1'); // a Sunday
      expect(on(2026, 12, 29).day, 'Dec 29');
      expect(on(2027, 1, 1).collect, 'The Holy Name');
      expect(on(2027, 1, 5).day, 'Jan 5');
      expect(on(2027, 1, 6).week, 'epiphany0');
      expect(on(2027, 1, 6).collect, 'The Epiphany');
    });

    test('keeps a holy day on a weekday but not on a Sunday', () {
      expect(on(2026, 11, 30).holyDay, 'Nov 30'); // Andrew, a Monday
      expect(on(2026, 12, 26).holyDay, 'Dec 26');
      expect(on(2026, 12, 27).holyDay, isNull); // Sunday after Christmas
      // A feast of the Lord outranks a Sunday: Candlemas on Sunday, 2021.
      expect(on(2021, 2, 2).holyDay, 'Feb 2');
      expect(on(2025, 2, 2).holyDay, 'Feb 2'); // a Sunday
      expect(on(2025, 2, 1).eveOf, 'Feb 1');
      // Not in Holy Week: Joseph on Monday of Holy Week 2027? Easter Mar 28.
      expect(on(2027, 3, 22).week, 'holy');
      expect(on(2027, 3, 19).holyDay, 'Mar 19'); // a Friday in Lent
      expect(on(2027, 3, 25).holyDay, isNull); // Annunciation in Holy Week
    });

    test('Lent, Holy Week and Easter', () {
      expect(on(2027, 2, 10).week, 'ashwed');
      expect(on(2027, 2, 10).collect, 'Ash Wednesday');
      expect(on(2027, 2, 14).week, 'lent1');
      expect(on(2027, 3, 21).week, 'holy');
      expect(on(2027, 3, 21).collect, 'Sunday of the Passion: Palm Sunday');
      expect(on(2027, 3, 26).collect, 'Good Friday');
      expect(on(2027, 3, 28).week, 'easter1');
      expect(on(2027, 3, 28).collect, 'Easter Day');
      expect(on(2027, 3, 30).collect, 'Tuesday in Easter Week');
      expect(on(2027, 4, 4).week, 'easter2');
      // Ascension Day 2027: Thursday, May 6.
      expect(on(2027, 5, 6).collect, 'Ascension Day');
      expect(on(2027, 5, 8).collect, 'Ascension Day');
      expect(on(2027, 5, 9).collect, startsWith('Seventh Sunday of Easter'));
      expect(on(2027, 5, 16).week, 'pentecost');
    });

    test('the season after Pentecost goes by Propers', () {
      // Pentecost 2026: May 24. Trinity: May 31.
      expect(on(2026, 5, 24).week, 'pentecost');
      expect(on(2026, 5, 31).week, 'trinity');
      expect(on(2026, 5, 31).day, 'Sunday');
      expect(on(2026, 5, 30).eveWeek, 'trinity');
      expect(on(2026, 6, 1).week, 'proper4');
      expect(
        on(2026, 6, 1).collect,
        startsWith('First Sunday after Pentecost'),
      );
      expect(on(2026, 6, 7).week, 'proper5');
      expect(on(2026, 6, 7).collect, 'Proper 5');
      expect(on(2026, 11, 22).week, 'proper29');
      expect(on(2026, 11, 22).collect, 'Proper 29');
    });

    test('every day for years finds its readings and a collect', () {
      final end = DateTime(2032, 1, 1);
      for (
        var date = DateTime(2024, 12, 1);
        date.isBefore(end);
        date = DateTime(date.year, date.month, date.day + 1)
      ) {
        final day = prayer().churchDay(date);
        final today = prayer().appointment(day);
        final label = '$date ${day.week}/${day.day}';
        expect(today.title, isNotEmpty, reason: label);
        expect(today.morning.psalms, isNotEmpty, reason: label);
        expect(today.morning.readings, isNotEmpty, reason: label);
        expect(today.evening.psalms, isNotEmpty, reason: label);
        expect(today.evening.readings, isNotEmpty, reason: label);
        for (final traditional in [true, false]) {
          expect(
            prayer().collectOf(day, traditional: traditional),
            isNotNull,
            reason: '$label ${day.collect} ${day.holyDay}',
          );
        }
      }
    });
  });

  group('the appointed readings', () {
    test('Monday of the second week of Advent, Year One', () {
      final today = prayer().appointment(on(2026, 12, 7));
      expect(today.morning.psalms, ['25']);
      expect(today.evening.psalms, ['9', '15']);
      expect(today.morning.readings.map((r) => r.citation), [
        'Isa 5:8–12, 18–23',
        '1 Thess 5:1–11',
      ]);
      expect(today.evening.readings.single.label, 'Gospel');
      expect(today.evening.readings.single.citation, 'Luke 21:20–28');
    });

    test('Year Two reads the Gospel in the morning', () {
      final today = prayer().appointment(on(2025, 12, 8));
      expect(today.morning.readings.map((r) => r.label), [
        'First reading',
        'Gospel',
      ]);
      expect(today.evening.readings.single.label, 'Second reading');
    });

    test('a holy day has readings of its own', () {
      final today = prayer().appointment(on(2026, 11, 30));
      expect(today.title, 'Saint Andrew the Apostle');
      expect(today.morning.readings, isNotEmpty);
    });

    test('the eve of a feast reads its own evening', () {
      final eve = prayer().appointment(on(2026, 8, 5));
      expect(eve.evening.readings, isNotEmpty);
      final plain = prayer().appointment(on(2026, 8, 4));
      expect(
        eve.evening.readings.first.citation,
        isNot(plain.evening.readings.first.citation),
      );
    });

    test('Good Friday offers a second reading to choose', () {
      final friday = prayer().appointment(on(2027, 3, 26));
      expect(friday.title, 'Good Friday');
      expect(
        friday.morning.readings.map((r) => r.label),
        contains('Alternative first reading'),
      );
    });

    test('the collect of the day follows the rite', () {
      final day = on(2026, 12, 7);
      final old = prayer().collectOf(day, traditional: true)!;
      final modern = prayer().collectOf(day, traditional: false)!;
      expect(old.title, 'Second Sunday of Advent');
      expect(old.text, contains('thy messengers'));
      expect(modern.text, contains('your messengers'));
    });
  });

  group('psalms', () {
    test('reads a whole psalm', () {
      final verses = prayer().psalm(PsalmRef.parse('23')!);
      expect(verses, hasLength(6));
      expect(verses.first.text, startsWith('The LORD is my shepherd'));
      expect(verses.first.text, contains(' * '));
    });

    test('reads some verses, with those that may be left out', () {
      final ref = PsalmRef.parse('110:1–5(6–7)')!;
      expect(ref.number, 110);
      final verses = prayer().psalm(ref);
      expect(verses.map((v) => v.number), [1, 2, 3, 4, 5, 6, 7]);
      expect(verses.where((v) => v.optional).map((v) => v.number), [6, 7]);
      expect(ref.label, 'Psalm 110:1–5(6–7)');
    });

    test('a bracketed psalm may be left out', () {
      final ref = PsalmRef.parse('[100]')!;
      expect(ref.number, 100);
      expect(ref.optional, isTrue);
    });

    test('has all one hundred fifty', () {
      for (var n = 1; n <= 150; n++) {
        expect(prayer().psalmLength(n), greaterThan(0), reason: 'Psalm $n');
      }
    });

    test('every psalm the lectionary names can be read', () {
      for (
        var date = DateTime(2026, 12, 1);
        date.isBefore(DateTime(2028, 1, 1));
        date = DateTime(date.year, date.month, date.day + 1)
      ) {
        final today = prayer().appointment(prayer().churchDay(date));
        for (final text in [...today.morning.psalms, ...today.evening.psalms]) {
          final ref = PsalmRef.parse(text);
          expect(ref, isNotNull, reason: text);
          expect(prayer().psalm(ref!), isNotEmpty, reason: text);
        }
      }
    });

    test('the thirty-day psalter covers the Psalter', () {
      final seen = <int>{};
      for (var day = 1; day <= 30; day++) {
        final (am, pm) = prayer().psalmsOfMonthDay(day);
        for (final text in [...am, ...pm]) {
          seen.add(PsalmRef.parse(text)!.number);
        }
      }
      expect(seen, hasLength(150));
    });
  });

  group('the Bible readings', () {
    List<VerseRange> parse(String text) =>
        parseCitation(text, repository.books)!;

    test('reads a plain range and its parts', () {
      final ranges = parse('Isa 59:15b–21');
      expect(ranges, hasLength(1));
      expect(ranges.single.chapter, 59);
      expect(ranges.single.first, 15);
      expect(ranges.single.last, 21);
    });

    test('reads several runs, across chapters, and optional verses', () {
      final across = parse('Wis 1:16–2:1, 12–22');
      expect(across.map((r) => (r.chapter, r.first, r.last)), [
        (1, 16, VerseRange.end),
        (2, 1, 1),
        (2, 12, 22),
      ]);
      expect(parse('Gal 3:23–29; 4:4–7').map((r) => r.chapter), [3, 4]);
      expect(parse('John 17:1–11(12–26)').map((r) => (r.first, r.last)), [
        (1, 11),
        (12, 26),
      ]);
    });

    test('reads books with one chapter', () {
      final ranges = parse('Jude 1–16');
      expect(ranges.single.chapter, 1);
      expect(ranges.single.last, 16);
    });

    test('says no to what it cannot read', () {
      expect(parseCitation('Hezekiah 1:1', repository.books), isNull);
      expect(parseCitation('Luke 99:1', repository.books), isNull);
      expect(parseCitation('Luke', repository.books), isNull);
    });

    test('every reading the lectionary appoints is found', () {
      final unread = <String>{};
      final empty = <String>{};
      for (
        var date = DateTime(2026, 12, 1);
        date.isBefore(DateTime(2028, 12, 1));
        date = DateTime(date.year, date.month, date.day + 1)
      ) {
        final today = prayer().appointment(prayer().churchDay(date));
        for (final reading in [
          ...today.morning.readings,
          ...today.evening.readings,
        ]) {
          final ranges = parseCitation(reading.citation, repository.books);
          if (ranges == null) {
            unread.add(reading.citation);
          } else if (versesOf(repository, ranges).isEmpty) {
            empty.add(reading.citation);
          }
        }
      }
      expect(unread, isEmpty);
      expect(empty, isEmpty);
    });

    test('finds the verses', () {
      final verses = versesOf(repository, parse('Luke 21:20–28'));
      expect(verses.map((v) => v.number), [20, 21, 22, 23, 24, 25, 26, 27, 28]);
      expect(verses.first.text, isNotEmpty);
      expect(verses.first.passage.book, 57);
    });
  });

  group('the book', () {
    test('has the offices, the devotions and the Great Litany', () {
      expect(prayer().available, isTrue);
      expect(prayer().services('office').map((s) => s.$1), [
        'morning-rite-one',
        'evening-rite-one',
        'morning-rite-two',
        'noonday',
        'owe',
        'evening-rite-two',
        'compline',
      ]);
      expect(prayer().services('devotion'), hasLength(4));
      expect(prayer().service('litany')!.sections.single.items, hasLength(123));
    });

    test('Morning Prayer has its parts in order', () {
      final morning = prayer().service('morning-rite-two')!;
      expect(morning.sections.map((s) => s.key), [
        'opening',
        'confession',
        'invitatory',
        'psalms',
        'lessons',
        'creed',
        'prayers',
        'suffrages-a',
        'suffrages-b',
      ]);
      final confession = morning.sections[1].items
          .where((item) => item.kind == 'text')
          .first;
      expect(confession.text, startsWith('Dearly beloved'));
    });

    test('has twenty-one canticles', () {
      expect(prayer().canticles(), hasLength(21));
      final mary = prayer().canticle(15)!;
      expect(mary.title, 'The Song of Mary');
      expect(mary.lines.first, startsWith('My soul proclaims'));
    });

    test('has the collects in both rites', () {
      expect(
        prayer().collects('church-year', traditional: true),
        hasLength(76),
      );
      expect(
        prayer().collects('church-year', traditional: false),
        hasLength(76),
      );
      expect(prayer().collects('holy-days', traditional: false), isNotEmpty);
      expect(
        prayer().collects('various-occasions', traditional: false),
        isNotEmpty,
      );
    });

    test('has the rites of the print pages, in their groups', () {
      List<String> ids(String kind) => [
        for (final s in prayer().services(kind)) s.$1,
      ];
      expect(ids('prayers'), ['prayers', 'thanksgivings']);
      expect(ids('catechism'), ['catechism']);
      expect(ids('baptism'), ['baptism']);
      expect(ids('pastoral'), hasLength(12));
      expect(ids('eucharist'), hasLength(17));
      expect(ids('eucharist').take(2), ['eucharist-one', 'eucharist-two']);
      expect(ids('special'), hasLength(6));
      expect(ids('episcopal'), hasLength(8));
    });

    test('every rite reads cleanly', () {
      const kinds = {
        'text',
        'rubric',
        'heading',
        'option',
        'question',
        'answer',
      };
      final page = RegExp(
        r'^\d{3}\s+[A-Z]|^(?!Psalm)[A-Z][a-z]+( [A-Za-z]+)*\s+\d{3}$',
      );
      for (final kind in [
        'prayers',
        'catechism',
        'pastoral',
        'baptism',
        'eucharist',
        'special',
        'episcopal',
      ]) {
        for (final (id, name) in prayer().services(kind)) {
          final service = prayer().service(id)!;
          expect(service.name, name);
          final items = service.sections.single.items;
          expect(items.length, greaterThan(2), reason: id);
          for (final item in items) {
            expect(kinds, contains(item.kind), reason: id);
            expect(item.text.trim(), item.text, reason: '$id: ${item.text}');
            expect(item.text, isNotEmpty, reason: id);
            expect(
              item.text,
              isNot(contains('  ')),
              reason: '$id: ${item.text}',
            );
            expect(
              item.text,
              isNot(contains('<')),
              reason: '$id: ${item.text}',
            );
            expect(item.text, isNot(contains('&nbsp;')), reason: id);
            if (item.text.length < 40) {
              expect(
                page.hasMatch(item.text),
                isFalse,
                reason: '$id: ${item.text}',
              );
            }
          }
        }
      }
    });

    test('the catechism asks and answers', () {
      final items = prayer().service('catechism')!.sections.single.items;
      final kinds = items.map((i) => i.kind).toList();
      expect(kinds.where((k) => k == 'question'), hasLength(124));
      expect(kinds.where((k) => k == 'answer'), hasLength(134));
      for (var i = 0; i < items.length; i++) {
        if (items[i].kind == 'question') {
          expect(items[i + 1].kind, 'answer', reason: items[i].text);
        }
      }
      expect(items.where((i) => i.kind == 'heading').map((i) => i.text), [
        'Human Nature',
        'God the Father',
        'The Old Covenant',
        'The Ten Commandments',
        'Sin and Redemption',
        'God the Son',
        'The New Covenant',
        'The Creeds',
        'The Holy Spirit',
        'The Holy Scriptures',
        'The Church',
        'The Ministry',
        'Prayer and Worship',
        'The Sacraments',
        'Holy Baptism',
        'The Holy Eucharist',
        'Other Sacramental Rites',
        'The Christian Hope',
      ]);
      expect(items.first.text, 'Human Nature');
      expect(items[1].text, 'What are we by nature?');
      expect(
        items.last.text,
        endsWith('which is in Christ Jesus our Lord. Amen.'),
      );
    });

    test('the rites keep their words and their speakers', () {
      String all(String id) => prayer()
          .service(id)!
          .sections
          .single
          .items
          .map((i) => i.text)
          .join('\n');
      expect(
        all('marriage'),
        contains('Dearly beloved: We have come together'),
      );
      expect(
        all('marriage'),
        contains('Into this holy union N.N. and N.N. now'),
      );
      expect(all('baptism'), contains('I renounce them.'));
      expect(
        all('eucharist-two'),
        contains('The Gifts of God for the People of God.'),
      );
      expect(all('eucharist-two'), contains('always and everywhere'));
      expect(all('eucharist-one'), contains('Lift up your hearts'));
      expect(all('good-friday'), contains('We adore you, O Christ'));
      expect(all('thanksgivings'), contains('A General Thanksgiving'));
      expect(all('prayers'), contains('For Joy in God’s Creation'));
      final baptism = prayer().service('baptism')!.sections.single.items;
      final renounce = baptism.indexWhere(
        (i) => i.text.startsWith('Do you renounce Satan'),
      );
      expect(baptism[renounce].speaker, 'officiant');
      expect(baptism[renounce + 1].text, 'I renounce them.');
      expect(baptism[renounce + 1].speaker, 'people');
    });

    test('the credit names the book and its sources', () {
      expect(prayerBookCredit, contains('Book of Common Prayer (1979)'));
      expect(prayerBookCredit, contains('public domain'));
      expect(prayerBookCredit, contains('Lillie'));
      expect(prayerBookCredit, contains('BCP-Source'));
    });
  });

  group('on the screen', () {
    Future<void> show(WidgetTester tester, Widget screen) async {
      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(home: screen));
      await tester.pumpAndSettle();
    }

    Future<Settings> settings([Map<String, Object> values = const {}]) async {
      SharedPreferences.setMockInitialValues(values);
      return Settings(await SharedPreferences.getInstance());
    }

    Future<void> reach(WidgetTester tester, Finder finder) =>
        tester.scrollUntilVisible(
          finder,
          400,
          scrollable: find
              .descendant(
                of: find.byType(ListView),
                matching: find.byType(Scrollable),
              )
              .first,
          maxScrolls: 120,
        );

    testWidgets('the day page names the day and each office', (tester) async {
      await show(
        tester,
        DailyPrayerScreen(
          repository: repository,
          settings: await settings(),
          now: DateTime(2026, 12, 7),
        ),
      );
      expect(find.text('Monday, December 7'), findsOneWidget);
      expect(find.text('Monday in Week of 2 Advent'), findsOneWidget);
      expect(find.text('Week of 2 Advent · Year One'), findsOneWidget);
      for (final name in [
        'Morning Prayer',
        'Noonday Prayer',
        'Evening Prayer',
        'Compline',
      ]) {
        expect(find.text(name), findsOneWidget);
      }
      expect(
        find.text('Psalm 25 · Isa 5:8–12, 18–23 · 1 Thess 5:1–11'),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('Day after'));
      await tester.pumpAndSettle();
      expect(find.text('Tuesday, December 8'), findsOneWidget);
      await tester.tap(find.text('Back to today'));
      await tester.pumpAndSettle();
      expect(find.text('Monday, December 7'), findsOneWidget);
    });

    testWidgets(
      'Morning Prayer holds the psalm, the readings and the collect',
      (tester) async {
        final prefs = await settings();
        await show(
          tester,
          OfficeScreen(
            repository: repository,
            settings: prefs,
            office: Office.morning,
            date: DateTime(2026, 12, 7),
          ),
        );
        expect(find.text('Monday, December 7'), findsOneWidget);
        // The psalm, from the Psalter.
        await reach(tester, find.text('Psalm 25'));
        expect(
          find.textContaining('To you, O LORD', findRichText: true),
          findsWidgets,
        );
        // The readings, from the Bible's own text.
        await reach(tester, find.text('Isa 5:8–12, 18–23'));
        expect(find.text('First reading'), findsOneWidget);
        // The collect of the day, in modern wording.
        await reach(tester, find.text('Second Sunday of Advent'));
        expect(find.textContaining('your messengers'), findsOneWidget);
      },
    );

    testWidgets('the wording can be traditional', (tester) async {
      final prefs = await settings({'prayerTraditional': true});
      await show(
        tester,
        OfficeScreen(
          repository: repository,
          settings: prefs,
          office: Office.morning,
          date: DateTime(2026, 12, 7),
        ),
      );
      await reach(tester, find.text('Second Sunday of Advent'));
      expect(find.textContaining('thy messengers'), findsOneWidget);
      await tester.tap(find.text('Modern'));
      await tester.pumpAndSettle();
      expect(prefs.prayerTraditional, isFalse);
      await reach(tester, find.text('Second Sunday of Advent'));
      expect(find.textContaining('your messengers'), findsOneWidget);
    });

    testWidgets('a reading opens in the reader', (tester) async {
      final prefs = await settings();
      Passage? picked;
      await show(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () async =>
                picked = await Navigator.of(context).push<Passage>(
                  MaterialPageRoute(
                    builder: (_) => OfficeScreen(
                      repository: repository,
                      settings: prefs,
                      office: Office.evening,
                      date: DateTime(2026, 12, 7),
                    ),
                  ),
                ),
            child: const Text('open'),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await reach(tester, find.text('Luke 21:20–28'));
      final button = find.text('Open in the reader');
      await reach(tester, button);
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(picked?.book, 57);
      expect(picked?.chapter, 21);
      expect(picked?.verse, 20);
    });

    testWidgets('the opening sentences are those of the season', (
      tester,
    ) async {
      final prefs = await settings();
      await show(
        tester,
        OfficeScreen(
          repository: repository,
          settings: prefs,
          office: Office.morning,
          date: DateTime(2026, 12, 7),
        ),
      );
      // Advent's, not Lent's.
      expect(
        find.textContaining('Watch, for you do not know', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.textContaining('Rend your hearts', findRichText: true),
        findsNothing,
      );
      expect(find.text('Sentences for other seasons'), findsOneWidget);
    });

    testWidgets('the prayer book lists its parts and opens them', (
      tester,
    ) async {
      final prefs = await settings();
      await show(
        tester,
        PrayerBookScreen(
          repository: repository,
          settings: prefs,
          now: DateTime(2026, 12, 7),
        ),
      );
      expect(find.text('The Daily Office'), findsOneWidget);
      await reach(tester, find.text('Canticles'));
      await tester.tap(find.text('Canticles'));
      await tester.pumpAndSettle();
      await reach(tester, find.text('15. The Song of Mary'));
      await tester.tap(find.text('15. The Song of Mary'));
      await tester.pumpAndSettle();
      expect(find.textContaining('My soul proclaims'), findsOneWidget);
    });

    testWidgets('the rites of the book are listed and read', (tester) async {
      final prefs = await settings();
      await show(
        tester,
        PrayerBookScreen(
          repository: repository,
          settings: prefs,
          now: DateTime(2026, 12, 7),
        ),
      );
      // A tall screen, so that the whole list is built.
      tester.view.physicalSize = const Size(420, 20000);
      await tester.pumpAndSettle();
      for (final heading in [
        'Prayers and thanksgivings',
        'The Holy Eucharist',
        'Pastoral offices',
        'Special days',
        'The catechism',
        'Ordinations and other services of the bishop',
      ]) {
        expect(find.text(heading), findsOneWidget, reason: heading);
      }
      expect(find.text('Holy Baptism'), findsNWidgets(2));
      expect(find.text('The Burial of the Dead: Rite Two'), findsOneWidget);
      await tester.tap(find.text('Good Friday'));
      await tester.pumpAndSettle();
      expect(find.textContaining('We adore you, O Christ'), findsWidgets);
    });

    testWidgets('the catechism shows its questions in bold', (tester) async {
      await show(
        tester,
        ServiceScreen(repository: repository, id: 'catechism'),
      );
      expect(find.text('What are we by nature?'), findsOneWidget);
      final question = tester.widget<Text>(find.text('What are we by nature?'));
      expect(question.style?.fontWeight, FontWeight.w700);
      expect(
        find.text('We are part of God’s creation, made in the image of God.'),
        findsOneWidget,
      );
    });

    testWidgets('a psalm is read by its number', (tester) async {
      await show(tester, PsalterScreen(repository: repository));
      await tester.tap(find.text('23'));
      await tester.pumpAndSettle();
      expect(find.text('Psalm 23'), findsWidgets);
      expect(find.textContaining('The LORD is my shepherd'), findsOneWidget);
    });
  });
}
