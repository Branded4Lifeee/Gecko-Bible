import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/data/user_data.dart';
import 'package:gecko_bible/study/living_panel.dart';
import 'package:sqlite3/sqlite3.dart';

import 'test_repository.dart';

void main() {
  late BibleRepository repository;
  setUpAll(() => repository = openTestRepository());
  tearDownAll(() => repository.close());

  testWidgets('commentary opens in headed parts under a verse', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: LivingPanel(
              repository: repository,
              passage: const Passage(1, 1, 1),
              userData: UserData(sqlite3.openInMemory()),
              onGo: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Commentary'));
    await tester.pumpAndSettle();
    expect(find.text('About this book'), findsOneWidget);
    expect(find.text('In this chapter'), findsOneWidget);
    expect(find.text('Verses 1-2'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
