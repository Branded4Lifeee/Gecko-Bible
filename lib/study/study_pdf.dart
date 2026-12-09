import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../data/bible_repository.dart';
import '../data/study_share.dart';

/// The type used in a PDF: the reader's own fonts, kept inside the file so it
/// looks the same on any phone or printer.
class PdfFonts {
  const PdfFonts(this.regular, this.bold, this.hebrew);

  final pw.Font regular;
  final pw.Font bold;
  final pw.Font hebrew;

  /// Reads the fonts the app carries. [load] is how a file of the app is read.
  static Future<PdfFonts> load([
    Future<ByteData> Function(String path)? read,
  ]) async {
    final load = read ?? rootBundle.load;
    return PdfFonts(
      pw.Font.ttf(await load('assets/fonts/Spectral-Regular.ttf')),
      pw.Font.ttf(await load('assets/fonts/Spectral-SemiBold.ttf')),
      pw.Font.ttf(await load('assets/fonts/NotoSerifHebrew.ttf')),
    );
  }
}

/// US letter where it is the usual paper, otherwise A4.
PdfPageFormat pageFormatFor(String? country) =>
    const {'US', 'CA', 'MX', 'PH', 'CL', 'CO', 'VE'}.contains(country)
    ? PdfPageFormat.letter
    : PdfPageFormat.a4;

/// The most chapter verses one PDF prints.
const mostVerses = 4000;

const _lapis = PdfColor.fromInt(0xff24398a);
const _gold = PdfColor.fromInt(0xffb98a2e);
const _grey = PdfColor.fromInt(0xff5b6179);
const _paper = PdfColor.fromInt(0xfff6f1e3);

// The same four colours as the highlights in the app, a little deeper so that
// they still show on paper.
const _marks = [
  PdfColor.fromInt(0xffe6b800),
  PdfColor.fromInt(0xff4caf50),
  PdfColor.fromInt(0xff2f8fe0),
  PdfColor.fromInt(0xffd8336c),
];

/// The page of a booklet: half of [sheet], so that two print on one sheet,
/// back to back, and fold into a small book.
PdfPageFormat bookletPage(PdfPageFormat sheet) =>
    PdfPageFormat(sheet.height / 2, sheet.width);

/// The study as a PDF to print or send. A chapter is printed in full, a verse
/// with its note, and a whole book by its name alone. As a [booklet] it is set
/// on half-size pages with a cover.
Future<Uint8List> studyPdfBytes(
  BibleRepository repository,
  Study study, {
  required PdfFonts fonts,
  PdfPageFormat format = PdfPageFormat.a4,
  bool booklet = false,
}) async {
  final page = booklet ? bookletPage(format) : format;
  final theme = pw.ThemeData.withFont(
    base: fonts.regular,
    bold: fonts.bold,
    fontFallback: [fonts.hebrew],
  );
  final body = pw.TextStyle(fontSize: booklet ? 10 : 11, lineSpacing: 3);
  final document = pw.Document(
    title: study.title,
    creator: 'Branded 4 Life Study Bible',
    theme: theme,
  );

  pw.Widget reference(String name) => pw.Padding(
    padding: const pw.EdgeInsets.only(top: 16, bottom: 4),
    child: pw.Text(
      name,
      style: pw.TextStyle(font: fonts.bold, fontSize: 12.5, color: _lapis),
    ),
  );

  pw.Widget verse(String label, String text, {int? highlight}) {
    final words = pw.RichText(
      text: pw.TextSpan(
        style: body,
        children: [
          if (label.isNotEmpty && label != '0')
            pw.TextSpan(
              text: '$label ',
              style: pw.TextStyle(
                font: fonts.bold,
                fontSize: 8.5,
                color: _grey,
              ),
            ),
          pw.TextSpan(text: text),
        ],
      ),
    );
    if (highlight == null) {
      return pw.Padding(
        padding: const pw.EdgeInsets.only(left: 11, bottom: 2),
        child: words,
      );
    }
    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 2),
      padding: const pw.EdgeInsets.only(left: 8),
      decoration: pw.BoxDecoration(
        border: pw.Border(
          left: pw.BorderSide(color: _marks[highlight], width: 3),
        ),
      ),
      child: words,
    );
  }

  pw.Widget note(String text) => pw.Container(
    margin: const pw.EdgeInsets.only(top: 5, left: 11),
    padding: const pw.EdgeInsets.fromLTRB(9, 6, 9, 7),
    decoration: pw.BoxDecoration(
      color: _paper,
      border: const pw.Border(left: pw.BorderSide(color: _gold, width: 2)),
    ),
    child: pw.Text(text, style: body.copyWith(fontSize: booklet ? 9.5 : 10.5)),
  );

  final parts = <pw.Widget>[];
  // A very long list is printed by name past this many verses, so that the
  // phone is not kept busy for minutes.
  var printed = 0;
  for (final entry in study.entries) {
    parts.add(reference(studyEntryName(repository, entry)));
    if (entry.chapter == 0) {
      parts.add(
        pw.Padding(
          padding: const pw.EdgeInsets.only(left: 11),
          child: pw.Text('The whole book', style: body.copyWith(color: _grey)),
        ),
      );
    } else if (entry.verse == 0) {
      final chapter = repository.chapter(Passage(entry.book, entry.chapter));
      if (printed + chapter.length > mostVerses) {
        parts.add(
          pw.Padding(
            padding: const pw.EdgeInsets.only(left: 11),
            child: pw.Text(
              'Too long to print here. Read it in the app.',
              style: body.copyWith(color: _grey),
            ),
          ),
        );
      } else {
        printed += chapter.length;
        for (final each in chapter) {
          parts.add(verse(each.label, each.english));
        }
      }
    } else {
      parts.add(
        verse(
          '',
          repository.verseText(entry.start),
          highlight: entry.highlight,
        ),
      );
    }
    if (entry.note.isNotEmpty) parts.add(note(entry.note));
  }

  final count = switch (study.entries.length) {
    1 => '1 place',
    final count => '$count places',
  };
  if (booklet) {
    document.addPage(
      pw.Page(
        pageFormat: page,
        margin: const pw.EdgeInsets.all(40),
        build: (context) => pw.Center(
          child: pw.Column(
            mainAxisSize: pw.MainAxisSize.min,
            children: [
              pw.Text(
                study.title,
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(
                  font: fonts.bold,
                  fontSize: 26,
                  color: _lapis,
                ),
              ),
              pw.SizedBox(height: 12),
              pw.Container(height: 2, width: 56, color: _gold),
              pw.SizedBox(height: 12),
              pw.Text(count, style: pw.TextStyle(fontSize: 10, color: _grey)),
              pw.SizedBox(height: 90),
              pw.Text(
                'Branded 4 Life',
                style: pw.TextStyle(fontSize: 9, color: _grey),
              ),
            ],
          ),
        ),
      ),
    );
  }
  document.addPage(
    pw.MultiPage(
      pageFormat: page,
      margin: booklet
          ? const pw.EdgeInsets.fromLTRB(30, 34, 30, 42)
          : const pw.EdgeInsets.fromLTRB(54, 54, 54, 60),
      header: (context) => booklet || context.pageNumber > 1
          ? pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 10),
              child: pw.Text(
                study.title,
                style: pw.TextStyle(fontSize: 9, color: _grey),
              ),
            )
          : pw.SizedBox(),
      footer: (context) => pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            'Branded 4 Life Study Bible',
            style: pw.TextStyle(fontSize: 8.5, color: _grey),
          ),
          pw.Text(
            '${context.pageNumber} of ${context.pagesCount}',
            style: pw.TextStyle(fontSize: 8.5, color: _grey),
          ),
        ],
      ),
      build: (context) => [
        if (!booklet) ...[
          pw.Text(
            study.title,
            style: pw.TextStyle(font: fonts.bold, fontSize: 24, color: _lapis),
          ),
          pw.SizedBox(height: 6),
          pw.Container(height: 2, width: 56, color: _gold),
          pw.SizedBox(height: 6),
          pw.Text(count, style: pw.TextStyle(fontSize: 10, color: _grey)),
        ],
        ...parts,
      ],
    ),
  );
  return document.save();
}
