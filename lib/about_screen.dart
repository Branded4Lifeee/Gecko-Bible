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
