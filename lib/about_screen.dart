import 'package:flutter/material.dart';

/// Credits required by the licenses of the bundled texts.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  static const _credits = [
    ('Berean Standard Bible', 'Old and New Testament. Public domain.'),
    (
      'King James Version',
      'Old and New Testament, shown beside the main text. Public domain, except in the United Kingdom, where the rights are the Crown\'s. It isn\'t offered there while permission is sought. ebible.org',
    ),
    (
      'American Standard Version (1901)',
      'Old and New Testament, shown beside the main text. Public domain. ebible.org',
    ),
    (
      'Bibles in other languages',
      'Shown beside the main text, from ebible.org, all public domain: Spanish, Reina-Valera 1909; German, Luther 1912; French, Louis Segond 1910; Italian, Riveduta 1927; Vietnamese, William Cadman (1923 to 1925). They follow the main text\'s verse numbers; a chapter they number another way is left out rather than shown under the wrong verses.',
    ),
    (
      'World English Bible',
      'Apocrypha. Public domain. "World English Bible" is a trademark of eBible.org.',
    ),
    (
      'Greek of the Apocrypha',
      'The Septuagint as compiled by Sir Lancelot C. L. Brenton, from ebible.org. Public domain. Each Greek verse is set beside the English verse it renders; where the numbering differs they are paired by what they say, and a verse with no sure match stays in English alone. 2 Esdras has no Greek.',
    ),
    (
      'Tyndale Open Study Notes',
      'Adapted from Tyndale Open Study Notes. The original work by Tyndale House Publishers is available for free at tyndaleopenresources.com. © 2022 Tyndale House Publishers, CC BY-SA 4.0. Study notes on the verses, an introduction to each book, and articles on people and themes. Formatting changed to suit small screens; the words are as published.',
    ),
    (
      'Book of Common Prayer and daily readings',
      'The Book of Common Prayer (1979), public domain. Text from the E-text edition of 1993, as corrected for the bcp reader by Vittv (MIT license). The Daily Office lectionary tables are from Reuben L. Lillie\'s daily-office project (MIT license). The prayers, the catechism, the pastoral offices, Holy Baptism, the Holy Eucharist, the liturgies for special days and the episcopal services are read from the print pages of the bcponline BCP-Source project. Daily Morning, Noonday, Evening and Compline services, the Psalter, canticles and collects. The readings are shown from the Bible text in this app.',
    ),
    (
      'Open Scriptures Hebrew Bible',
      'Westminster Leningrad Codex text, public domain; OSHB work licensed CC BY 4.0. github.com/openscriptures/morphhb. Word separators removed and verses renumbered to English numbering.',
    ),
    (
      'SBL Greek New Testament',
      'Copyright 2010 Society of Biblical Literature and Logos Bible Software. CC BY 4.0. sblgnt.com. Apparatus markers removed.',
    ),
    (
      'STEPBible data',
      'Word tagging and lexicons (TAHOT, TAGNT, TBESH, TBESG) from STEP Bible, www.STEPBible.org, CC BY 4.0. Greek limited to words in the SBL edition; markup removed.',
    ),
    (
      'Links in the ancient writings',
      'Scripture references in the footnotes of the Ante-Nicene Fathers (text from ccel.org) and of M. R. James and M. S. Terry (text from Wikisource). Public domain.',
    ),
    (
      "Translators' notes",
      'Footnotes of the Ante-Nicene Fathers, M. R. James (1924), M. S. Terry (1899) and the World English Bible Apocrypha, public domain. Bracketed remarks are the editors\'.',
    ),
    (
      'Second commentary and dictionary',
      "Jamieson, Fausset and Brown (1871) and Smith's Bible Dictionary, public domain, modules from CrossWire.",
    ),
    (
      'Maps',
      'Coastlines, rivers and lakes from Natural Earth, public domain. Place locations from STEPBible TIPNR, CC BY 4.0.',
    ),
    (
      'Story books',
      'unfoldingWord® Open Bible Stories, openbiblestories.org, licensed CC BY-SA 4.0; the words are unchanged. Pictures © Sweet Publishing, sweetpublishing.com, CC BY-SA 3.0; made smaller for phones.',
    ),
    (
      'Art',
      "Gustave Doré (1832-1883), from The Doré Gallery of Bible Illustrations, Project Gutenberg eBook 8710. Public domain. Contrast adjusted; titles and references are this app's.",
    ),
    (
      'Recorded voices',
      'Barry Hays, Bob Souer and Jordan Gilbert reading the Berean Standard Bible. Public domain. openbible.com/audio',
    ),
    (
      'Computer voices',
      'Hannah, Bella, Emma and Michael are made with Kokoro-82M, Apache License 2.0. github.com/hexgrad/kokoro',
    ),
    (
      'Christian radio',
      "Stations are found through Radio Browser (radio-browser.info), a free list kept by volunteers, and played from the broadcasters' own streams. Playing one tells Radio Browser it was chosen, and it and the station see your internet address, as any website does. Not offered in the United Kingdom.",
    ),
    (
      'K-LOVE',
      "Shown as K-LOVE's own web player (listen.klove.com) in a window inside the app. The page, its music and its name belong to K-LOVE; their terms and privacy rules apply there, and the page may keep cookies. The app is not connected with K-LOVE.",
    ),
    (
      'Letter timings',
      'Matched with torchaudio (BSD license) and the wav2vec 2.0 English weights (MIT license).',
    ),
    (
      'Hebrew calendar',
      'The fixed rules of the Hebrew calendar as set out in Calendrical Calculations by Nachum Dershowitz and Edward Reingold; Easter by the Gregorian reckoning.',
    ),
    (
      'Fonts',
      'Spectral, Noto Serif Hebrew, Atkinson Hyperlegible (Braille Institute of America), Zilla Slab (Mozilla Foundation) and a few bracket marks from Cardo, SIL Open Font License 1.1.',
    ),
    (
      'People and places',
      'STEPBible proper names data (TIPNR), www.STEPBible.org, CC BY 4.0. Short descriptions only, with markup removed.',
    ),
    (
      '1 Enoch',
      'Translated by R. H. Charles (1917), Project Gutenberg eBook 77935. Public domain in the US. Brackets and daggers are the translator\'s marks for textual questions. Section headings and editors\' remarks are from the same edition.',
    ),
    (
      'Jubilees',
      'Translated by R. H. Charles (1913), text from ccel.org, scanned and edited by Joshua Williams. Headings and Bible references come from the chapter outlines printed with it.',
    ),
    (
      'Apostolic Fathers',
      'Translated by J. B. Lightfoot (1828-1889). Public domain. Text from ccel.org; footnotes removed.',
    ),
    (
      'Apocryphal gospels, acts and revelations',
      'Ante-Nicene Fathers, volumes 8 and 9. Public domain in the US. Text from ccel.org; footnotes and introductions removed.',
    ),
    (
      'Sayings and Gnostic gospels',
      'Translations from gospels.net by Mark M. Mattison and, for the Secret Gospel of Mark, Samuel Zinner. Committed to the public domain.',
    ),
    (
      'Letters of Paul, Seneca and Abgar',
      "From Hone's Apocryphal New Testament, Project Gutenberg eBook 6516. Public domain in the US.",
    ),
    (
      'Epistle of the Apostles, 3 Corinthians, fragment gospels',
      'M. R. James, The Apocryphal New Testament (1924). Public domain in the US. Typed text from Wikisource; most footnotes removed.',
    ),
    (
      'Acts of John, Sibylline Oracles',
      'Bernhard Pick (1909) and Milton S. Terry (1899). Public domain in the US. Typed text from Wikisource; footnotes removed.',
    ),
    (
      '2 Enoch and Psalms of Solomon',
      'As printed in R. H. Platt, The Forgotten Books of Eden. Public domain in the US. Typed text from Wikisource.',
    ),
    (
      'Odes of Solomon',
      'Samuel Zinner and Mark M. Mattison, committed to the public domain. othergospels.com.',
    ),
    (
      'Apocalypse of Abraham',
      'Translated by G. H. Box with J. I. Landsman (1918). Public domain in the US. Text from the copy of the printed book at Marquette University; notes removed.',
    ),
    (
      '2 Baruch',
      'Translated by R. H. Charles (1918). Public domain in the US. Read from a scan of the printed book at the Internet Archive and corrected by hand; notes and headings removed.',
    ),
    (
      'Ascension of Isaiah',
      'Translated by R. H. Charles (1900). Public domain in the US. Typed text from Early Christian Writings; notes removed.',
    ),
    (
      'Acts of Peter',
      'Translated by M. R. James, The Apocryphal New Testament (1924). Public domain in the US. Typed text from Early Christian Writings; his remarks on the sources removed.',
    ),
    (
      'Pistis Sophia',
      'Translated literally from the Coptic by G. Horner, with an introduction by F. Legge (1924). Public domain in the US. Typed text from Project Gutenberg eBook 76266; folio numbers and footnotes removed.',
    ),
    (
      'Testaments of the Twelve Patriarchs',
      'Translated by R. H. Charles (1908), as reprinted in 1917 by the Society for Promoting Christian Knowledge, edited by W. O. E. Oesterley and G. H. Box. Public domain in the US and the UK. Read from a scan of the printed book and corrected by hand; notes, introductions and parallel columns removed.',
    ),
    (
      '3 Enoch',
      'Translated by Hugo Odeberg (1928). Public domain in the US. Typed copy of the printed book, corrected by hand; notes removed.',
    ),
    (
      'Acts of Andrew (Gregory of Tours)',
      'Translated by M. R. James, The Apocryphal New Testament (1924). Public domain. Read from a scan of the printed book and corrected by hand; margin labels and footnotes removed.',
    ),
    (
      'Josephus',
      "Translated by William Whiston (1737). Public domain. Text from Project Gutenberg eBooks 2846, 2848, 2849 and 2850, produced by David Reed and David Widger; the translator's notes are kept and their Bible references linked.",
    ),
    (
      'Syriac New Testament (Peshitta)',
      'The Peshitta as printed by the British and Foreign Bible Society in 1905, public domain, from the CrossWire Bible Society (courtesy John Richards). The English beside it is James Murdock\'s translation of the Syriac (1852), public domain. The Syriac letters are set in Noto Sans Syriac, SIL Open Font License.',
    ),
    (
      'Search by meaning',
      'The word vectors are potion-base-8M from the Model2Vec project (MinishLab), MIT license, github.com/MinishLab/model2vec. It was made from BAAI bge-base-en-v1.5, MIT license. The index of verses was made from the texts in this app, and every search is worked out on the phone.',
    ),
    (
      'PDF files',
      'Made with the pdf package for Dart and Flutter (David PHAM-VAN), Apache License 2.0, with the fonts above.',
    ),
    (
      'Paragraph numbers',
      'Where a source has no verse numbers, this app numbers the paragraphs or sentences. Those numbers are not standard citations.',
    ),
    (
      'Commentary and dictionary',
      "Matthew Henry's Concise Commentary and Easton's Bible Dictionary (1897), public domain, modules from CrossWire.",
    ),
    (
      'Topics',
      "Nave's Topical Bible (1896), public domain, module from CrossWire. A few references that did not match the text were repaired or left out.",
    ),
    (
      'Reading guides',
      "M'Cheyne's calendar of Bible readings (1842) and Samuel Bagster's Daily Light on the Daily Path, both public domain. The calendar table is David Haslam's; the Daily Light text is from the Christian Classics Ethereal Library.",
    ),
    (
      'Cross-references',
      'OpenBible.info, CC BY. Entries with fewer than 3 votes removed.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Sources and credits')),
      body: ListView(
        children: [
          for (final (name, detail) in _credits)
            ListTile(title: Text(name), subtitle: Text(detail)),
        ],
      ),
    );
  }
}
