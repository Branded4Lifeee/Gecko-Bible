import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/data/bible_repository.dart';
import 'package:gecko_bible/data/study_share.dart';
import 'package:gecko_bible/data/user_data.dart';
import 'package:gecko_bible/study/study_pdf.dart';
import 'package:pdf/pdf.dart';

import 'test_repository.dart';

void main() {
  late BibleRepository repository;
  setUpAll(() => repository = openTestRepository());
  tearDownAll(() => repository.close());

  Future<PdfFonts> fonts() => PdfFonts.load(
    (path) async => ByteData.sublistView(File(path).readAsBytesSync()),
  );

  test('a study becomes a PDF with its verses and notes', () async {
    final study = Study.fromMarks('Love', [
      (
        const Passage(58, 3, 16),
        const Mark(note: 'The whole gospel', highlight: 0),
      ),
      (const Passage(58, 13, 34), const Mark(note: 'A new command')),
    ]);
    final bytes = await studyPdfBytes(repository, study, fonts: await fonts());
    expect(String.fromCharCodes(bytes.sublist(0, 5)), '%PDF-');
    expect(bytes.length, greaterThan(5000));
    // The fonts travel inside the file, but only the letters used.
    expect(bytes.length, lessThan(400 * 1024));
  });

  test('a chapter is printed in full over several pages', () async {
    final psalm = repository.reference('Psalm 119')!;
    final study = Study.fromList('Psalms', [
      ListItem(psalm.book, psalm.chapter),
      const ListItem(40),
    ]);
    final bytes = await studyPdfBytes(
      repository,
      study,
      fonts: await fonts(),
      format: PdfPageFormat.letter,
    );
    expect(bytes.length, greaterThan(20000));
  });

  test('writing in Hebrew and curly quotes does not stop it', () async {
    final study = Study.fromMarks('Words', [
      (
        const Passage(58, 1, 1),
        const Mark(note: 'דָּבָר means “word” — and “thing”'),
      ),
    ]);
    final bytes = await studyPdfBytes(repository, study, fonts: await fonts());
    expect(bytes.length, greaterThan(3000));
  });

  test('paper is letter in the US and A4 elsewhere', () {
    expect(pageFormatFor('US'), PdfPageFormat.letter);
    expect(pageFormatFor('GB'), PdfPageFormat.a4);
    expect(pageFormatFor(null), PdfPageFormat.a4);
  });

  test('a booklet has half-size pages and a cover', () async {
    final study = Study.fromMarks('Love', [
      (const Passage(58, 3, 16), const Mark(note: 'The whole gospel')),
    ]);
    final sheet = await studyPdfBytes(
      repository,
      study,
      fonts: await fonts(),
      format: PdfPageFormat.letter,
    );
    final booklet = await studyPdfBytes(
      repository,
      study,
      fonts: await fonts(),
      format: PdfPageFormat.letter,
      booklet: true,
    );
    String boxes(List<int> bytes) => RegExp(
      r'/MediaBox\s*\[[^\]]*\]',
    ).allMatches(String.fromCharCodes(bytes)).map((m) => m[0]).join();
    expect(boxes(sheet), contains('612'));
    expect(boxes(sheet), contains('792'));
    expect(boxes(booklet), contains('396'));
    // A cover, then the verse.
    expect(
      RegExp('/MediaBox').allMatches(String.fromCharCodes(booklet)).length,
      2,
    );
    expect(bookletPage(PdfPageFormat.a4).width, closeTo(421, 1));
  });
}
