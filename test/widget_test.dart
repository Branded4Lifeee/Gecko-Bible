import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:study_bible/main.dart';

void main() {
  testWidgets('original text can be switched off', (tester) async {
    await tester.pumpWidget(const StudyBibleApp());
    final english = find.textContaining(sampleVerses.first.english);
    final original = find.text(sampleVerses.first.original);
    expect(english, findsOneWidget);
    expect(original, findsOneWidget);

    await tester.tap(find.byType(Switch));
    await tester.pump();

    expect(original, findsNothing);
    expect(english, findsOneWidget);

    await tester.tap(find.byType(Switch));
    await tester.pump();

    expect(original, findsOneWidget);
  });
}
