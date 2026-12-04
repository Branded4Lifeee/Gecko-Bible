import 'dart:io';

import 'package:gecko_bible/data/bible_repository.dart';
import 'package:sqlite3/sqlite3.dart';

/// Opens the real bundled database from a temporary copy.
BibleRepository openTestRepository() {
  final directory = Directory.systemTemp.createTempSync('bible');
  final file = File('${directory.path}/bible.db')
    ..writeAsBytesSync(
      gzip.decode(File('assets/bible.db.gz').readAsBytesSync()),
    );
  return BibleRepository(sqlite3.open(file.path, mode: OpenMode.readOnly));
}
