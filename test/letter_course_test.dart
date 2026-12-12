import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/data/vocab.dart';
import 'package:gecko_bible/settings.dart';
import 'package:gecko_bible/study/letter_course.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('counts how much of the letter is near a stroke', () {
    final inside = [for (var x = 0.0; x <= 100; x += 10) Offset(x, 50)];
    // A stroke along the left half of the bar.
    final half = letterCoverage(inside, [
      [const Offset(0, 50), const Offset(45, 50)],
    ], 6);
    expect(half, closeTo(6 / 11, 0.01)); // 0 to 50: 50 is within reach of 45
    expect(
      letterCoverage(inside, [
        [const Offset(0, 52), const Offset(100, 48)],
      ], 6),
      1,
    );
    expect(letterCoverage(const [], const [], 6), 0);
    // A single touch counts around itself.
    expect(
      letterCoverage(inside, [
        [const Offset(50, 50)],
      ], 6),
      closeTo(1 / 11, 0.01),
    );
  });

  test('offers the same names as the website', () {
    final names = [
      'alpha',
      'beta',
      'gamma',
      'delta',
      'epsilon',
      'zeta',
      'eta',
      'theta',
    ];
    // web/tests/letters.test.ts expects the same.
    expect(
      [
        for (final i in [0, 3, 7]) letterChoices(names, i),
      ],
      [
        ['gamma', 'alpha', 'beta', 'delta'],
        ['delta', 'alpha', 'beta', 'eta'],
        ['theta', 'zeta', 'epsilon', 'gamma'],
      ],
    );
  });

  testWidgets('a letter is traced, named and remembered', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final settings = Settings(await SharedPreferences.getInstance());
    final vocab = await Vocab.load();
    await tester.pumpWidget(
      MaterialApp(
        home: LetterCourseScreen(
          settings: settings,
          language: vocab.greek,
          hebrew: false,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Letter 1 of 24'), findsOneWidget);
    expect(find.text('alpha'), findsOneWidget);
    final pad = tester.getCenter(find.byKey(const ValueKey('trace')));
    await tester.dragFrom(pad - const Offset(60, 0), const Offset(120, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Which letter is this?'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, 'alpha'));
    await tester.pumpAndSettle();
    expect(find.text('Right.'), findsOneWidget);
    await tester.tap(find.text('Next letter'));
    await tester.pumpAndSettle();
    expect(find.text('Letter 2 of 24'), findsOneWidget);
    expect(settings.lettersMet(false), 1);
  });
}
