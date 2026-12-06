import 'dart:convert';

import 'package:flutter/services.dart';

import '../data/bible_repository.dart';

/// One of the 50 picture stories: a picture for each piece of text.
class Story {
  const Story(this.id, this.title, this.from, this.frames);

  /// "01" to "50".
  final String id;
  final String title;

  /// Where it is told from, as the publisher words it, such as
  /// "A Bible story from: Genesis 1-2".
  final String from;
  final List<String> frames;

  String get thumbnail => 'assets/stories/kids-$id.webp';
}

/// One of Gustave Doré's engravings and the passage it pictures.
class Engraving {
  const Engraving(this.id, this.title, this.passage);

  final String id;
  final String title;

  /// Such as "Genesis 6:9-22".
  final String passage;

  String get thumbnail => 'assets/stories/art-$id.webp';
}

/// What ships inside the app: the words and the small pictures. The full
/// pictures are downloaded as they are wanted.
class Stories {
  const Stories(this.children, this.engravings);

  factory Stories.read(String text) {
    final data = jsonDecode(text) as Map;
    return Stories(
      [
        for (final each in data['kids'] as List)
          Story(
            (each as Map)['id'] as String,
            each['title'] as String,
            each['from'] as String,
            (each['frames'] as List).cast<String>(),
          ),
      ],
      [
        for (final each in data['engravings'] as List)
          Engraving(
            (each as Map)['id'] as String,
            each['title'] as String,
            each['passage'] as String,
          ),
      ],
    );
  }

  final List<Story> children;
  final List<Engraving> engravings;

  static Stories? _loaded;

  static Future<Stories> load([AssetBundle? bundle]) async =>
      _loaded ??= Stories.read(
        await (bundle ?? rootBundle).loadString('assets/stories.json'),
      );
}

/// The first chapter a story names: "…: Exodus 16-17; Numbers 10" opens at
/// Exodus 16.
Passage? firstPassage(BibleRepository repository, String from) {
  final named = from.substring(from.indexOf(':') + 1).trim();
  final match = RegExp(
    r'^((?:[123] )?[A-Za-z]+(?: of [A-Za-z]+)?) (\d+)(?::(\d+))?',
  ).firstMatch(named);
  if (match == null) return null;
  final name = match[1] == 'Psalm' ? 'Psalms' : match[1];
  final book = repository.books.where((book) => book.name == name).firstOrNull;
  if (book == null) return null;
  final chapter = int.parse(match[2]!);
  if (chapter < 1 || chapter > book.chapters) return null;
  return Passage(book.id, chapter, int.tryParse(match[3] ?? ''));
}
