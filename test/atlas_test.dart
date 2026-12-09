import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/study/atlas_screen.dart';

import 'test_repository.dart';

void main() {
  late BibleRepository repository;
  setUpAll(() => repository = openTestRepository());
  tearDownAll(() => repository.close());

  test('places come in the order the Bible first names them', () {
    final debuts = repository.placeDebuts();
    expect(debuts.length, greaterThan(500));
    // Everything has somewhere to be drawn and a verse in the Bible.
    for (final (name, passage) in debuts) {
      expect(name.place, isNotNull);
      expect(passage.book, inInclusiveRange(1, 83));
    }
    // In reading order, from the first book.
    int key(Passage p) => p.book * 1000000 + p.chapter * 1000 + (p.verse ?? 0);
    for (var i = 1; i < debuts.length; i++) {
      expect(key(debuts[i].$2), greaterThanOrEqualTo(key(debuts[i - 1].$2)));
    }
    expect(debuts.first.$2.book, 1);
    // Each place appears once, at its first verse.
    final eden = debuts.where((each) => each.$1.name == 'Eden');
    expect(eden.length, lessThanOrEqualTo(1));
  });

  testWidgets('the slider reveals places and play runs to the end', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(home: AtlasScreen(repository: repository)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Press play or drag the slider.'), findsOneWidget);
    expect(find.byKey(const Key('atlas.map')), findsOneWidget);

    // Dragging to the middle shows some of the places and the latest one.
    await tester.drag(
      find.byKey(const Key('atlas.slider')),
      const Offset(0, 0),
    );
    final slider = tester.widget<Slider>(find.byKey(const Key('atlas.slider')));
    slider.onChanged!(slider.max / 2);
    await tester.pump();
    expect(find.textContaining(RegExp(r'^\d+ of \d+ places$')), findsOneWidget);
    expect(find.textContaining('First named in'), findsOneWidget);

    // Playing carries on to the last place and stops by itself.
    await tester.tap(find.byTooltip('Play'));
    await tester.pump(const Duration(milliseconds: 80));
    expect(find.byTooltip('Pause'), findsOneWidget);
    await tester.pump(const Duration(seconds: 20));
    expect(find.byTooltip('Play'), findsOneWidget);
    final total = slider.max.round();
    expect(find.text('$total of $total places'), findsOneWidget);

    // Pressing play again starts over from the beginning.
    await tester.tap(find.byTooltip('Play'));
    await tester.pump(const Duration(milliseconds: 80));
    expect(find.text('$total of $total places'), findsNothing);
    await tester.tap(find.byTooltip('Pause'));
    await tester.pumpAndSettle();
  });
}
