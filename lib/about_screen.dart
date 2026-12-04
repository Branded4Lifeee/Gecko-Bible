import 'package:flutter/material.dart';

/// Credits required by the licenses of the bundled texts.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  static const _credits = [
    ('Berean Standard Bible', 'Old and New Testament. Public domain.'),
    (
      'World English Bible',
      'Apocrypha. Public domain. "World English Bible" is a trademark of eBible.org.',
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
      '1 Enoch',
      'Translated by R. H. Charles (1917), Project Gutenberg eBook 77935. Public domain in the US. Brackets and daggers are the translator\'s marks for textual questions. Headings omitted.',
    ),
    (
      'Jubilees',
      'Translated by R. H. Charles (1913), text from ccel.org, scanned and edited by Joshua Williams.',
    ),
    (
      'Apostolic Fathers',
      'Translated by J. B. Lightfoot (1828-1889). Public domain. Text from ccel.org; footnotes removed.',
    ),
    (
      'Apocryphal gospels, acts and revelations',
      'Ante-Nicene Fathers, volumes 8 and 9. Public domain. Text from ccel.org; footnotes and introductions removed.',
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
      'Paragraph numbers',
      'Where a source has no verse numbers, this app numbers the paragraphs. Those numbers are not standard citations.',
    ),
    (
      'Commentary and dictionary',
      "Matthew Henry's Concise Commentary and Easton's Bible Dictionary (1897), public domain, modules from CrossWire.",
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
