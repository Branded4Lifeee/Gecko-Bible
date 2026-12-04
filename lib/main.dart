import 'package:flutter/material.dart';

void main() => runApp(const StudyBibleApp());

class Verse {
  const Verse(this.number, this.english, this.original);
  final int number;
  final String english;
  final String original;
}

// Sample only. The full texts arrive with the content database.
const sampleVerses = [
  Verse(1, 'In the beginning God created the heavens and the earth.',
      'בְּרֵאשִׁ֖ית בָּרָ֣א אֱלֹהִ֑ים אֵ֥ת הַשָּׁמַ֖יִם וְאֵ֥ת הָאָֽרֶץ׃'),
];

class StudyBibleApp extends StatelessWidget {
  const StudyBibleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Study Bible',
      theme: ThemeData(colorSchemeSeed: Colors.brown),
      darkTheme: ThemeData(
          colorSchemeSeed: Colors.brown, brightness: Brightness.dark),
      home: const ReaderScreen(title: 'Genesis 1', verses: sampleVerses),
    );
  }
}

class ReaderScreen extends StatefulWidget {
  const ReaderScreen({super.key, required this.title, required this.verses});

  final String title;
  final List<Verse> verses;

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> {
  bool showOriginal = true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          const Center(child: Text('Original')),
          Switch(
            value: showOriginal,
            onChanged: (value) => setState(() => showOriginal = value),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (final verse in widget.verses)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('${verse.number}  ${verse.english}',
                      style: const TextStyle(fontSize: 20, height: 1.5)),
                  if (showOriginal)
                    Text(verse.original,
                        textDirection: TextDirection.rtl,
                        style: const TextStyle(fontSize: 17, height: 1.8)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
