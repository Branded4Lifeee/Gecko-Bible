import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/app.dart';
import 'package:gecko_bible/app_info_screen.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/data/user_data.dart';
import 'package:gecko_bible/reader/display_sheet.dart';
import 'package:gecko_bible/settings.dart';
import 'package:gecko_bible/theme.dart';
import 'package:gecko_bible/ui/backdrop.dart';
import 'package:gecko_bible/ui/wood_grain.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart';

import 'test_repository.dart';

double _light(Color c) {
  double part(double v) =>
      v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * part(c.r) + 0.7152 * part(c.g) + 0.0722 * part(c.b);
}

double contrast(Color a, Color b) {
  final (hi, lo) = (max(_light(a), _light(b)), min(_light(a), _light(b)));
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  late BibleRepository repository;
  setUpAll(() {
    Backdrop.animate = false;
    repository = openTestRepository();
  });
  tearDownAll(() => repository.close());

  Future<Settings> open(WidgetTester tester, Map<String, Object> saved) async {
    SharedPreferences.setMockInitialValues(saved);
    final settings = Settings(await SharedPreferences.getInstance());
    await tester.pumpWidget(
      GeckoBibleApp(
        repository: repository,
        settings: settings,
        userData: UserData(sqlite3.openInMemory()),
      ),
    );
    await tester.pumpAndSettle();
    return settings;
  }

  ColorScheme shown(WidgetTester tester) =>
      Theme.of(tester.element(find.byType(Scaffold).first)).colorScheme;

  test('the woodsy colours are readable on every surface they sit on', () {
    final scheme = appTheme(Brightness.dark, woodsy: true).colorScheme;
    expect(scheme.brightness, Brightness.dark);
    expect(scheme.primary, Woodsy.ember);
    expect(scheme.surface, Woodsy.bark);
    for (final surface in [
      scheme.surface,
      scheme.surfaceContainerLow,
      scheme.surfaceContainerHigh,
    ]) {
      expect(contrast(scheme.onSurface, surface), greaterThan(7));
      expect(contrast(scheme.onSurfaceVariant, surface), greaterThan(4.5));
      expect(contrast(scheme.primary, surface), greaterThan(4.5));
      expect(contrast(scheme.secondary, surface), greaterThan(4.5));
      expect(contrast(scheme.tertiary, surface), greaterThan(4.5));
    }
    expect(contrast(scheme.onPrimary, scheme.primary), greaterThan(4.5));
    // The other looks are left as they were.
    expect(appTheme(Brightness.dark).colorScheme.primary, isNot(Woodsy.ember));
    expect(appTheme(Brightness.dark).colorScheme.surface, Night.deep);
  });

  test('headings are set in a slab serif only in the woodsy look', () {
    expect(
      appTheme(Brightness.dark, woodsy: true).textTheme.titleLarge?.fontFamily,
      woodsyHeadings,
    );
    expect(appTheme(Brightness.dark).textTheme.titleLarge?.fontFamily, serif);
    for (final file in [
      'assets/fonts/ZillaSlab-Regular.ttf',
      'assets/fonts/ZillaSlab-SemiBold.ttf',
      'assets/fonts/ZillaSlab-OFL.txt',
    ]) {
      expect(File(file).existsSync(), isTrue, reason: file);
    }
    expect(File('pubspec.yaml').readAsStringSync(), contains('ZillaSlab'));
  });

  test('the grain paints and always looks the same', () async {
    Future<List<int>> picture() async {
      final recorder = ui.PictureRecorder();
      const GrainPainter().paint(Canvas(recorder), const Size(300, 600));
      final image = await recorder.endRecording().toImage(300, 600);
      return (await image.toByteData())!.buffer.asUint8List();
    }

    final first = await picture();
    expect(first.any((byte) => byte != 0), isTrue);
    expect(await picture(), first);
    expect(const GrainPainter().shouldRepaint(const GrainPainter()), isFalse);
  });

  testWidgets('the look stays as it is until Woodsy is chosen', (tester) async {
    final settings = await open(tester, {});
    expect(settings.appearance, Appearance.dark);
    expect(shown(tester).surface, Night.deep);
    expect(find.byType(WoodGrain), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is GrainPainter,
      ),
      findsNothing,
    );

    settings.appearance = Appearance.woodsy;
    await tester.pumpAndSettle();
    expect(shown(tester).surface, Woodsy.bark);
    expect(shown(tester).primary, Woodsy.ember);
    expect(
      find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is GrainPainter,
      ),
      findsOneWidget,
    );

    // Going back brings the old look back untouched.
    settings.appearance = Appearance.dark;
    await tester.pumpAndSettle();
    expect(shown(tester).surface, Night.deep);
  });

  testWidgets('Woodsy is saved and offered with the other looks', (
    tester,
  ) async {
    final settings = await open(tester, {'appearance': 'woodsy'});
    expect(settings.appearance, Appearance.woodsy);
    expect(shown(tester).primary, Woodsy.ember);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: DisplaySheet(settings: settings)),
      ),
    );
    for (final name in ['system', 'light', 'sepia', 'dark', 'woodsy']) {
      await tester.scrollUntilVisible(
        find.widgetWithText(ChoiceChip, name),
        200,
        scrollable: find.byType(Scrollable).first,
      );
    }
    await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'dark'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'dark'));
    await tester.pump();
    expect(settings.appearance, Appearance.dark);
  });

  testWidgets('the app goes by its new name', (tester) async {
    await open(tester, {});
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).title,
      'Branded 4 Life Study Bible',
    );
    await tester.pumpWidget(const MaterialApp(home: AppInfoScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Branded 4 Life Study Bible'), findsOneWidget);
    expect(find.text('Gecko Bible'), findsNothing);
    expect(find.byType(Image), findsWidgets);
    expect(File('assets/brand/mark.webp').existsSync(), isTrue);
  });
}
