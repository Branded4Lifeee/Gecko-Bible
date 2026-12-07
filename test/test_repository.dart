import 'dart:io';

import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/data/merge_writings.dart';
import 'package:sqlite3/sqlite3.dart';

/// Opens the real bundled database from a temporary copy.
BibleRepository openTestRepository() {
  final directory = Directory.systemTemp.createTempSync('bible');
  File unpack(String name) => File('${directory.path}/$name')
    ..writeAsBytesSync(gzip.decode(File('assets/$name.gz').readAsBytesSync()));
  final file = unpack('bible.db');
  mergeWritings(file.path, unpack('writings.db').path, unpack('study.db').path);
  final database = sqlite3.open(file.path, mode: OpenMode.readOnly);
  final translations = sqlite3.open(
    unpack('translations.db').path,
    mode: OpenMode.readOnly,
  );
  final layout = sqlite3.open(
    unpack('layout.db').path,
    mode: OpenMode.readOnly,
  );
  final topics = sqlite3.open(
    unpack('topics.db').path,
    mode: OpenMode.readOnly,
  );
  final greek = sqlite3.open(
    unpack('greek_apocrypha.db').path,
    mode: OpenMode.readOnly,
  );
  final notes = sqlite3.open(
    unpack('tyndale.db').path,
    mode: OpenMode.readOnly,
  );
  final prayers = sqlite3.open(
    unpack('prayerbook.db').path,
    mode: OpenMode.readOnly,
  );
  final syriac = sqlite3.open(
    unpack('peshitta.db').path,
    mode: OpenMode.readOnly,
  );
  // The open file stays readable, and nothing is left behind: each copy is
  // large. Windows will not delete a file in use.
  if (!Platform.isWindows) directory.deleteSync(recursive: true);
  return BibleRepository(
    database,
    translations,
    layout,
    topics,
    greek,
    notes,
    prayers,
    syriac,
  );
}
