import 'dart:convert';

import 'package:flutter/services.dart';

import '../data/bible_repository.dart';

/// One of the 50 stories: a picture for each piece of text.
class Story {
  const Story(this.id, this.title, this.from, this.frames);

  /// "01" to "50".
  final String id;
  final String title;

  /// Where it is told from, as the publisher words it, such as
  /// "A Bible story from: Genesis 1-2".
  final String from;
  final List<String> frames;

  String get thumbnail => 'assets/stories/story-$id.webp';
}

/// A volume of stories, from [first] to [last], counting from 1.
class StoryBook {
  const StoryBook(this.number, this.title, this.first, this.last);

  /// 1 to 7, which also names its cover.
  final int number;
  final String title;
  final int first;
  final int last;

  int get length => last - first + 1;

  String get cover => 'assets/stories/book-$number.webp';

  List<Story> of(List<Story> stories) => stories.sublist(first - 1, last);
}

const storyBooks = [
  StoryBook(1, 'In the Beginning', 1, 8),
  StoryBook(2, 'Out of Egypt', 9, 15),
  StoryBook(3, 'Kings and Prophets', 16, 20),
  StoryBook(4, 'Jesus Comes', 21, 26),
  StoryBook(5, 'Jesus Teaches and Heals', 27, 37),
  StoryBook(6, 'The Cross and the Empty Tomb', 38, 42),
  StoryBook(7, 'The Good News Spreads', 43, 50),
];

/// The words of the stories, which ship inside the app with a small picture
/// for each. The full pictures are downloaded as they are wanted.
class Stories {
  const Stories(this.all);

  factory Stories.read(String text) {
    final data = jsonDecode(text) as Map;
    return Stories([
      for (final each in data['stories'] as List)
        Story(
          (each as Map)['id'] as String,
          each['title'] as String,
          each['from'] as String,
          (each['frames'] as List).cast<String>(),
        ),
    ]);
  }

  final List<Story> all;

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
