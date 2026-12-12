import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/device/device.dart';
import 'package:gecko_bible/device/note_lock.dart';
import 'package:gecko_bible/settings.dart';
import 'package:gecko_bible/settings_scope.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    NoteLock.open.value = false;
  });

  Future<Settings> pump(
    WidgetTester tester, {
    required bool Function() answer,
    Device? device = const Device(),
  }) async {
    final settings = Settings(await SharedPreferences.getInstance());
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      Device.channel,
      (call) async => call.method == 'unlock' ? answer() : true,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: SettingsScope(
          settings: settings,
          child: DeviceScope(
            device: device,
            child: const NoteGate(child: Text('A private note')),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return settings;
  }

  testWidgets('notes show at once while the lock is off', (tester) async {
    await pump(tester, answer: () => false);
    expect(find.text('A private note'), findsOneWidget);
  });

  testWidgets('a locked note waits for the phone, and locks again on leaving', (
    tester,
  ) async {
    var ok = false;
    final settings = await pump(tester, answer: () => ok);
    settings.lockNotes = true;
    await tester.pumpWidget(Container());
    // Opened again with the lock on, the phone is asked straight away and
    // says no.
    await pump(tester, answer: () => ok);
    expect(find.text('A private note'), findsNothing);
    expect(find.text('Your notes are locked'), findsOneWidget);

    ok = true;
    await tester.tap(find.text('Unlock'));
    await tester.pumpAndSettle();
    expect(find.text('A private note'), findsOneWidget);

    NoteLock.close();
    await tester.pumpAndSettle();
    expect(find.text('A private note'), findsNothing);
  });

  testWidgets('with no phone to ask, nothing is locked', (tester) async {
    SharedPreferences.setMockInitialValues({'lockNotes': true});
    await pump(tester, answer: () => false, device: null);
    expect(find.text('A private note'), findsOneWidget);
  });
}
