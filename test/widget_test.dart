import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/app.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_repository.dart';

void main() {
  late BibleRepository repository;
  setUpAll(() => repository = openTestRepository());
  tearDownAll(() => repository.close());

  Future<Settings> pump(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final settings = Settings(await SharedPreferences.getInstance());
    await tester.pumpWidget(
      GeckoBibleApp(repository: repository, settings: settings),
    );
    return settings;
  }

  testWidgets('original text can be switched off and back on', (tester) async {
    final settings = await pump(tester);
    final english = find.textContaining('In the beginning God created');
    final original = find.text(
      repository.chapter(const Passage(1, 1)).first.original!,
    );
    expect(original, findsOneWidget);

    settings.showOriginal = false;
    await tester.pump();
    expect(original, findsNothing);
    expect(english, findsOneWidget);

    settings.showOriginal = true;
    await tester.pump();
    expect(original, findsOneWidget);
  });

  testWidgets('next chapter is shown and remembered', (tester) async {
    final settings = await pump(tester);
    await tester.tap(find.byTooltip('Next chapter'));
    await tester.pumpAndSettle();
    expect(find.text('Genesis 2'), findsOneWidget);
    expect(settings.lastPassage.chapter, 2);
  });

  testWidgets('tapping a verse opens study tools and a word entry', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.textContaining('In the beginning God created'));
    await tester.pumpAndSettle();
    expect(find.text('Genesis 1:1'), findsOneWidget);

    await tester.tap(find.text('Words'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('he created'));
    await tester.pumpAndSettle();
    expect(find.textContaining('used in'), findsOneWidget);
  });
}
