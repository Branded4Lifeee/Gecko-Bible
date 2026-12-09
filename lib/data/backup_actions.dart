import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../device/device.dart';
import '../settings.dart';
import 'backup.dart';
import 'user_data.dart';

enum BackupWay {
  save('Save a backup file'),
  open('Restore from a file'),
  copy('Copy a backup as text'),
  paste('Restore from copied text');

  const BackupWay(this.title);

  final String title;

  bool get needsDevice => this == save || this == open;
}

/// Saves or restores a backup the chosen way, and says how it went.
Future<void> runBackup(
  ScaffoldMessengerState messenger,
  BackupWay how,
  UserData userData,
  Settings settings,
  Device? device, {
  DateTime? now,
}) async {
  void say(String message) =>
      messenger.showSnackBar(SnackBar(content: Text(message)));
  void saved() => settings.backedUp = dayNumber(now ?? DateTime.now());
  String restore(String text) {
    final got = restoreBackup(text, userData, settings);
    String many(int count, String name) =>
        '$count $name${count == 1 ? '' : 's'}';
    return 'Restored ${[many(got.marks, 'mark'), if (got.plans > 0) many(got.plans, 'reading plan'), if (got.lists > 0) many(got.lists, 'reading list')].join(', ')}.';
  }

  try {
    switch (how) {
      case BackupWay.copy:
        final text = makeBackup(userData, settings);
        await Clipboard.setData(ClipboardData(text: text));
        saved();
        say('Backup copied. Paste it somewhere safe, such as email.');
      case BackupWay.save:
        final day = (now ?? DateTime.now()).toIso8601String().substring(0, 10);
        if (await device!.saveFile(
          'branded-4-life-backup-$day.json',
          makeBackup(userData, settings),
        )) {
          saved();
          say('Backup saved.');
        }
      case BackupWay.paste:
        final copied = await Clipboard.getData(Clipboard.kTextPlain);
        say(restore(copied?.text ?? ''));
      case BackupWay.open:
        final text = await device!.openFile();
        if (text != null) say(restore(text));
    }
  } on FormatException {
    say(
      how == BackupWay.open
          ? 'That file is not a Branded 4 Life backup.'
          : 'Copy a Branded 4 Life backup first, then restore.',
    );
  } on PlatformException {
    say('The phone could not use that file.');
  }
}
