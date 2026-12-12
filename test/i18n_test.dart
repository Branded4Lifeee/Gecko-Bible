import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/app.dart';
import 'package:gecko_bible/data/user_data.dart';
import 'package:gecko_bible/i18n/i18n.dart';
import 'package:gecko_bible/settings.dart';
import 'package:gecko_bible/ui/backdrop.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart';

import 'test_repository.dart';

/// Every text passed to t() or msg() in the app.
Set<String> usedTexts() {
  final call = RegExp(
    r'''\b(?:t|msg)\(\s*(?:'((?:[^'\\\n]|\\.)*)'|"((?:[^"\\\n]|\\.)*)")\s*,?\s*\)''',
  );
  return {
    for (final file in Directory('lib').listSync(recursive: true))
      if (file is File && file.path.endsWith('.dart'))
        for (final m in call.allMatches(file.readAsStringSync()))
          (m[1] ?? m[2]!).replaceAll(r"\'", "'"),
  };
}

void main() {
  test('every language has every menu text, and nothing unused', () {
    final used = usedTexts();
    expect(used.length, greaterThan(100));
    for (final (code, _) in languages.skip(1)) {
      final list =
          (jsonDecode(File('assets/i18n/$code.json').readAsStringSync()) as Map)
              .cast<String, String>();
      expect(
        used.difference(list.keys.toSet()),
        isEmpty,
        reason: '$code is missing these',
      );
      expect(
        list.keys.toSet().difference(used),
        isEmpty,
        reason: '$code has these no longer used',
      );
      for (final MapEntry(:key, :value) in list.entries) {
        expect(value.trim(), isNotEmpty, reason: '$code: $key');
      }
    }
  });

  test('texts take their numbers, and a context is left out in English', () {
    Menus.debugUse('en', const {});
    expect(fill('Day {n} of {all}', {'n': 2, 'all': 7}), 'Day 2 of 7');
    expect(fill('{n} and {missing}', {'n': 1}), '1 and {missing}');
    expect(t('chapter|Read'), 'Read');
    Menus.debugUse('es', const {'chapter|Read': 'Leído'});
    expect(t('chapter|Read'), 'Leído');
    Menus.debugUse('en', const {});
  });

  test('the phone language is followed when the app has it', () {
    expect(Menus.fromPhone(const Locale('de', 'AT')), 'de');
    expect(Menus.fromPhone(const Locale('pt', 'BR')), 'en');
  });

  testWidgets('the menus switch language and keep the page', (tester) async {
    Backdrop.animate = false;
    final repository = openTestRepository();
    addTearDown(repository.close);
    SharedPreferences.setMockInitialValues({'tourSeen': true});
    final settings = Settings(await SharedPreferences.getInstance());
    await tester.pumpWidget(
      GeckoBibleApp(
        repository: repository,
        settings: settings,
        userData: UserData(sqlite3.openInMemory()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Explore'));
    await tester.pumpAndSettle();
    // In tests the list is read from the folder.
    await tester.runAsync(
      () => switchMenus('es', read: (path) => File(path).readAsString()),
    );
    await tester.pumpAndSettle();
    expect(find.text('Hoy'), findsOneWidget);
    expect(find.text('Explorar'), findsWidgets);
    expect(find.text('Lo tuyo'), findsOneWidget);
    Menus.debugUse('en', const {});
  });
}
