import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:study_bible/main.dart';

void main() {
  testWidgets('original text can be switched off', (tester) async {
    await tester.pumpWidget(const StudyBibleApp());
    expect(find.text(sampleVerses.first.original), findsOneWidget);

    await tester.tap(find.byType(Switch));
    await tester.pump();

    expect(find.text(sampleVerses.first.original), findsNothing);
  });
}
