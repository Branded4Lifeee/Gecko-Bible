import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/data/backup.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/data/user_data.dart';
import 'package:gecko_bible/mine/your_year_screen.dart';
import 'package:gecko_bible/prayer/prayer_journal_screen.dart';
import 'package:gecko_bible/settings.dart';
import 'package:gecko_bible/sync/sync_merge.dart';
import 'package:gecko_bible/ui/backdrop.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart';

import 'test_repository.dart';

void main() {
  late BibleRepository repository;
  setUpAll(() {
    Backdrop.animate = false;
    repository = openTestRepository();
  });
  tearDownAll(() => repository.close());

  Future<Settings> newSettings() async {
    SharedPreferences.setMockInitialValues({});
    return Settings(await SharedPreferences.getInstance());
  }

  testWidgets('a prayer is written, answered and kept in the backup', (
    tester,
  ) async {
    final settings = await newSettings();
    await tester.pumpWidget(
      MaterialApp(
        home: PrayerJournalScreen(repository: repository, settings: settings),
      ),
    );
    expect(find.text('Nothing waiting. Add a prayer above.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'For peace, John 3:16');
    await tester.pump();
    await tester.tap(find.text('Add to the journal'));
    await tester.pumpAndSettle();
    expect(find.text('For peace, John 3:16'), findsOneWidget);
    expect(find.text('Waiting (1)'), findsOneWidget);
    // The verse opens out under the prayer.
    expect(find.text('John 3:16'), findsOneWidget);

    final answered = find.widgetWithText(TextButton, 'Answered');
    await tester.ensureVisible(answered);
    await tester.pumpAndSettle();
    await tester.tap(answered);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Calm came');
    await tester.tap(find.text('Mark answered'));
    await tester.pumpAndSettle();
    expect(find.text('Answered (1)'), findsOneWidget);
    expect(find.text('For peace, John 3:16'), findsNothing);
    await tester.ensureVisible(find.text('Answered (1)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Answered (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Calm came'), findsOneWidget);

    // In the website's shape, in backups and so in sync.
    final userData = UserData(sqlite3.openInMemory());
    final backup = readBackup(makeBackup(userData, settings));
    expect(backup.prayers.single['note'], 'Calm came');
    expect(backup.prayers.single['answered'], isNotEmpty);

    final other = await newSettings();
    restoreBackup(makeBackup(userData, settings), userData, other);
    expect(prayersIn(other).single.text, 'For peace, John 3:16');
    userData.close();
  });

  test('the year counts chapters, days, months and finished books', () async {
    final settings = await newSettings();
    final userData = UserData(sqlite3.openInMemory());
    final jude = repository.books.firstWhere((b) => b.name == 'Jude');
    userData.markRead(jude.id, 1, at: DateTime(2026, 3, 2, 9));
    userData.markRead(43, 1, at: DateTime(2026, 3, 2, 21));
    userData.markRead(43, 2, at: DateTime(2026, 5, 9));
    userData.markRead(43, 3, at: DateTime(2025, 5, 9));
    final y = YearInBible(2026, repository, userData, settings);
    expect(y.chapters, 3);
    expect(y.days, hasLength(2));
    expect(y.perMonth[2], 2);
    expect(y.busiest, 2);
    expect(y.finished, contains('Jude'));
    expect(y.summary(), contains('3 chapters read on 2 days'));
    userData.close();
  });
}
