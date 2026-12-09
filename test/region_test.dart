import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/data/region.dart';
import 'package:gecko_bible/reader/display_sheet.dart';
import 'package:gecko_bible/settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_repository.dart';

void main() {
  late BibleRepository repository;
  setUpAll(() => repository = openTestRepository());
  tearDownAll(() => repository.close());
  tearDown(() => repository.inUk = false);

  test('any sign of the United Kingdom counts', () {
    bool uk({
      String network = '',
      String sim = '',
      String zone = 'America/Denver',
      String locale = 'US',
    }) => seemsInUk({
      'network': network,
      'sim': sim,
      'zone': zone,
      'locale': locale,
    });

    expect(uk(network: 'gb'), true);
    expect(uk(sim: 'gb', network: 'us'), true);
    expect(uk(zone: 'Europe/London'), true);
    expect(uk(network: 'je'), true);
    // A tablet with no network or SIM is judged by its language region too.
    expect(uk(locale: 'GB'), true);
    // British English on an American phone is not being in Britain.
    expect(uk(network: 'us', sim: 'us', locale: 'GB'), false);
    expect(uk(network: 'ie', sim: 'ie', zone: 'Europe/Dublin'), false);
    expect(uk(), false);
  });

  test('only the King James is held in the United Kingdom', () {
    const john = Passage(58, 3, 16);
    expect(repository.translations, Translation.values);
    expect(repository.translated(Translation.kjv, john), isNotEmpty);

    repository.inUk = true;

    expect(repository.translations, [
      for (final each in Translation.values)
        if (each != Translation.kjv) each,
    ]);
    expect(repository.translated(Translation.kjv, john), isEmpty);
    expect(repository.translated(Translation.asv, john), isNotEmpty);
    // Every book and the main text are there as anywhere else.
    expect(repository.books, hasLength(232));
    expect(repository.verseText(john), isNotEmpty);
  });

  testWidgets('the King James is not offered there, and the sheet says why', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'beside': 'kjv'});
    final settings = Settings(await SharedPreferences.getInstance());
    repository.inUk = true;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DisplaySheet(
            settings: settings,
            translations: repository.translations,
          ),
        ),
      ),
    );
    expect(find.widgetWithText(ChoiceChip, 'King James'), findsNothing);
    expect(
      find.widgetWithText(ChoiceChip, 'American Standard'),
      findsOneWidget,
    );
    expect(find.textContaining('United Kingdom'), findsOneWidget);
    expect(
      tester
          .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'None'))
          .selected,
      true,
    );
  });
}
