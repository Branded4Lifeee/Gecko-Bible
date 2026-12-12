import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/bible_repository.dart';
import 'data/reading_plan.dart';
import 'home_widgets/widget_look.dart';
import 'radio/station.dart';

enum Appearance { system, light, sepia, dark, woodsy }

/// The typeface for the text of the Bible: the app's serif, or Atkinson
/// Hyperlegible, drawn so that letters are not mistaken for one another.
enum ReadingFont { classic, clear }

/// Reader preferences and last position, saved on the device.
class Settings extends ChangeNotifier {
  Settings(this._store);

  static const minTextSize = 14.0;
  static const maxTextSize = 40.0;

  final SharedPreferences _store;

  Appearance get appearance =>
      Appearance.values.asNameMap()[_store.getString('appearance')] ??
      Appearance.dark;

  double get textSize =>
      (_store.getDouble('textSize') ?? 19).clamp(minTextSize, maxTextSize);

  bool get showOriginal => _store.getBool('showOriginal') ?? true;

  /// The older translation shown under each verse, or null.
  Translation? get beside =>
      Translation.values.asNameMap()[_store.getString('beside')];

  set beside(Translation? value) => _save(
    value == null
        ? _store.remove('beside')
        : _store.setString('beside', value.name),
  );

  /// Whether the map of the chapter's places is docked above the text.
  bool get showMap => _store.getBool('showMap') ?? false;

  /// Whether the reader shows only the words: no original-language line, no
  /// other translation, no engravings, no footnote marks and no map.
  bool get focusReading => _store.getBool('focusReading') ?? false;

  /// How many letters of the Hebrew or Greek course have been met. With
  /// [value], sets it.
  int lettersMet(bool hebrew, [int? value]) {
    final key = hebrew ? 'lettersHebrew' : 'lettersGreek';
    if (value != null) _store.setInt(key, value);
    return value ?? _store.getInt(key) ?? 0;
  }

  /// How far the reader has followed a topic through the Bible.
  int themeStep(int topic) => _store.getInt('themeStep.$topic') ?? 0;

  void setThemeStep(int topic, int step) =>
      _store.setInt('themeStep.$topic', step);

  /// Notes, prayers and sermon notes ask for the phone's lock first.
  bool get lockNotes => _store.getBool('lockNotes') ?? false;

  set lockNotes(bool value) => _save(_store.setBool('lockNotes', value));

  /// More room between letters and words, for easier reading.
  bool get widerLetters => _store.getBool('widerLetters') ?? false;

  set widerLetters(bool value) => _save(_store.setBool('widerLetters', value));

  /// A band across the line being read, dimming the lines around it.
  bool get readingRuler => _store.getBool('readingRuler') ?? false;

  set readingRuler(bool value) => _save(_store.setBool('readingRuler', value));

  set focusReading(bool value) => _save(_store.setBool('focusReading', value));

  /// Whether engravings stand beside the scripture they picture.
  bool get showArt => _store.getBool('showArt') ?? true;

  set showArt(bool value) => _save(_store.setBool('showArt', value));

  /// Whether small marks in the text open the translators' footnotes.
  bool get showNotes => _store.getBool('showNotes') ?? true;

  set showNotes(bool value) => _save(_store.setBool('showNotes', value));

  set showMap(bool value) => _save(_store.setBool('showMap', value));

  /// Whether the prayer book is read in the older language of Rite One ("thee")
  /// rather than the modern language of Rite Two.
  bool get prayerTraditional => _store.getBool('prayerTraditional') ?? false;

  set prayerTraditional(bool value) =>
      _save(_store.setBool('prayerTraditional', value));

  /// Whether the Library shows its books on shelves, as books, rather than as
  /// a list of names.
  bool get shelfLook => _store.getBool('shelfLook') ?? false;

  set shelfLook(bool value) => _save(_store.setBool('shelfLook', value));

  /// Who reads aloud: a Voice's id.
  String get voice => _store.getString('voice') ?? 'phone';

  set voice(String id) => _save(_store.setString('voice', id));

  /// Whether a voice has been picked, so the choice is offered once.
  bool get voiceChosen => _store.containsKey('voice');

  /// Which of the phone's voices reads, as "name|locale"; null for its usual.
  String? get phoneVoice => _store.getString('phoneVoice');

  set phoneVoice(String? value) => _save(
    value == null
        ? _store.remove('phoneVoice')
        : _store.setString('phoneVoice', value),
  );

  static const speeds = [0.75, 1.0, 1.25, 1.5, 1.75, 2.0];

  double get voiceSpeed =>
      (_store.getDouble('voiceSpeed') ?? 1).clamp(speeds.first, speeds.last);

  set voiceSpeed(double value) => _save(_store.setDouble('voiceSpeed', value));

  /// Whether reading carries on into the next chapter.
  /// Whether listening reads the Hebrew, Aramaic and Greek rather than English.
  bool get listenOriginal => _store.getBool('listenOriginal') ?? false;

  set listenOriginal(bool value) =>
      _save(_store.setBool('listenOriginal', value));

  /// How well each Hebrew and Greek word is known, as written by
  /// [Flashcards.save].
  String get vocabCards => _store.getString('vocabCards') ?? '';

  set vocabCards(String value) => _save(_store.setString('vocabCards', value));

  /// Sermon and teaching notes, as written by saveSermons
  /// (lib/study/sermons_screen.dart).
  String get sermons => _store.getString('sermons') ?? '';

  set sermons(String value) => _save(_store.setString('sermons', value));

  /// The edit key of a share link this phone made (lib/share/share_links.dart).
  String? shareKey(String id) => _store.getString('shareKey.$id');

  void setShareKey(String id, String? key) => _save(
    key == null
        ? _store.remove('shareKey.$id')
        : _store.setString('shareKey.$id', key),
  );

  /// Studies made here or followed from a share link, as JSON in the website's
  /// shape (lib/study/my_studies.dart).
  String get studies => _store.getString('studies') ?? '';

  set studies(String value) => _save(_store.setString('studies', value));

  ReadingFont get readingFont =>
      ReadingFont.values.asNameMap()[_store.getString('readingFont')] ??
      ReadingFont.classic;

  set readingFont(ReadingFont value) =>
      _save(_store.setString('readingFont', value.name));

  /// How much farther apart than designed the lines of the Bible are set.
  static const lineSpacings = [1.0, 1.15, 1.3];

  double get lineSpacing =>
      (_store.getDouble('lineSpacing') ?? 1).clamp(1, 1.3);

  set lineSpacing(double value) =>
      _save(_store.setDouble('lineSpacing', value));

  bool get keepReading => _store.getBool('keepReading') ?? true;

  set keepReading(bool value) => _save(_store.setBool('keepReading', value));

  /// Finished days of a reading plan, counting from zero.
  Set<int> daysRead(String plan) => {
    for (final day in _store.getStringList('plan.$plan') ?? const <String>[])
      int.parse(day),
  };

  /// Told when a day of a plan is ticked or unticked, so that a plan shared
  /// with a group can count it (lib/plans/group_plans.dart).
  void Function(String plan, int day, bool read)? onDayRead;

  void setDayRead(String plan, int day, bool read) {
    final days = daysRead(plan);
    read ? days.add(day) : days.remove(day);
    _save(_store.setStringList('plan.$plan', [for (final day in days) '$day']));
    onDayRead?.call(plan, day, read);
  }

  /// The address of the group a plan is shared with, or null.
  String? groupOf(String plan) => _store.getString('groupOf.$plan');

  void setGroupOf(String plan, String id) =>
      _save(_store.setString('groupOf.$plan', id));

  /// The first name this phone shows a group beside finished days, or ''.
  /// The name shown to friends when reading together.
  String get togetherName => _store.getString('togetherName') ?? '';

  set togetherName(String value) =>
      _save(_store.setString('togetherName', value));

  String groupName(String id) => _store.getString('groupName.$id') ?? '';

  void setGroupName(String id, String name) =>
      _save(_store.setString('groupName.$id', name));

  /// A random code for this device, sent with a day ticked in a group plan. It
  /// names no one: it only stops one person being counted twice.
  String get groupToken {
    final saved = _store.getString('groupWho');
    if (saved != null) return saved;
    final random = Random.secure();
    final made = List.generate(
      16,
      (_) => random.nextInt(36).toRadixString(36),
    ).join();
    _store.setString('groupWho', made);
    return made;
  }

  void addDaysRead(String plan, Iterable<int> days) {
    final all = daysRead(plan)..addAll(days);
    _save(_store.setStringList('plan.$plan', [for (final day in all) '$day']));
  }

  /// The language of the menus; empty to follow the phone.
  String get language => _store.getString('language') ?? '';
  set language(String value) => _save(_store.setString('language', value));

  // Sync between devices (lib/sync). These are written without telling
  // listeners, so that keeping track of a sync does not start another.

  /// The sync code, or empty when sync is off.
  String get syncCode => _store.getString('sync.code') ?? '';
  set syncCode(String value) => _store.setString('sync.code', value);

  /// The copy both sides last agreed on, as backup text; empty for none.
  String get syncBase => _store.getString('sync.base') ?? '';
  set syncBase(String value) => _store.setString('sync.base', value);

  /// What the synced copy holds that this version cannot keep elsewhere, such
  /// as days of a plan it does not have, so that it is not lost.
  String get syncExtra => _store.getString('sync.extra') ?? '';
  set syncExtra(String value) => _store.setString('sync.extra', value);

  /// When the last sync finished, in milliseconds; 0 for never.
  int get syncLast => _store.getInt('sync.last') ?? 0;
  set syncLast(int value) => _store.setInt('sync.last', value);

  /// The prayer journal, as JSON: a list of {id, text, date, answered, note,
  /// at}, the shape the website keeps.
  String get prayers => _store.getString('prayers') ?? '';
  set prayers(String value) => _save(_store.setString('prayers', value));

  /// Makes the plans exactly what a sync joined: the days read of each plan,
  /// the reader's own plans, those followed and the one last worked on, the
  /// learning cards, the sermon notes and the prayers. Listeners hear once.
  void replaceSynced({
    required Map<String, List<int>> days,
    required List<ReadingPlan> own,
    required List<String> following,
    required String? active,
    required String vocab,
    required String sermons,
    required String prayers,
  }) {
    final keep = {for (final plan in own) plan.key};
    for (final plan in ownPlans) {
      if (!keep.contains(plan.key)) {
        _store.remove('plan.${plan.key}');
        _store.remove('planStart.${plan.key}');
      }
    }
    _store.setStringList('ownPlans', [
      for (final plan in own) jsonEncode(planData(plan)),
    ]);
    for (final plan in plans) {
      final read = days[plan.key] ?? const <int>[];
      if (read.isEmpty) {
        _store.remove('plan.${plan.key}');
      } else {
        _store.setStringList('plan.${plan.key}', [for (final d in read) '$d']);
      }
    }
    final known = {for (final plan in plans) plan.key};
    final keys = [
      for (final key in following)
        if (known.contains(key)) key,
    ];
    for (final key in keys) {
      if (!_store.containsKey('planStart.$key') && daysRead(key).isEmpty) {
        _store.setInt('planStart.$key', DateTime.now().millisecondsSinceEpoch);
      }
    }
    _store.setStringList('following', keys);
    if (active != null && known.contains(active)) {
      _store.setString('activePlan', active);
    } else {
      _store.remove('activePlan');
    }
    _store.setString('vocabCards', vocab);
    _store.setString('sermons', sermons);
    _store.setString('prayers', prayers);
    notifyListeners();
  }

  WidgetLook widgetLook(WidgetKind kind) =>
      WidgetLook.values.asNameMap()[_store.getString('look.${kind.id}')] ??
      WidgetLook.art;

  void setWidgetLook(WidgetKind kind, WidgetLook look) =>
      _save(_store.setString('look.${kind.id}', look.name));

  /// Whether the tour of the app has been seen or skipped.
  bool get tourSeen => _store.getBool('tourSeen') ?? false;

  set tourSeen(bool value) => _save(_store.setBool('tourSeen', value));

  /// When the daily reminder comes, in minutes after midnight; null when off.
  int? get reminderMinutes {
    final minutes = _store.getInt('reminder');
    return minutes != null && minutes >= 0 && minutes < 24 * 60
        ? minutes
        : null;
  }

  set reminderMinutes(int? minutes) => _save(
    minutes == null
        ? _store.remove('reminder')
        : _store.setInt('reminder', minutes),
  );

  /// The reading plan last worked on, or null.
  String? get activePlan => _store.getString('activePlan');

  /// Choosing a plan also follows it.
  set activePlan(String? key) {
    if (key == null) return;
    follow(key);
    if (key == activePlan) return;
    _save(_store.setString('activePlan', key));
  }

  /// The plan last worked on, or else any being followed.
  ReadingPlan? get currentPlan => plan(activePlan) ?? followed.firstOrNull;

  /// The ready-made plans and the reader's own.
  List<ReadingPlan> get plans => [...ReadingPlan.all, ...ownPlans];

  ReadingPlan? plan(String? key) =>
      plans.where((plan) => plan.key == key).firstOrNull;

  List<ReadingPlan> get ownPlans => [
    for (final text in _store.getStringList('ownPlans') ?? const <String>[])
      ?_ownPlan(text),
  ];

  static ReadingPlan? _ownPlan(String text) {
    try {
      if (jsonDecode(text) case {
        'key': String key,
        'title': String title,
        'days': int days,
        'chapters': List<Object?> chapters,
      } when key.startsWith('own.') && days > 0) {
        return ReadingPlan.own(key, title, [
          for (final each in chapters)
            if (each case [int book, int chapter]) Passage(book, chapter),
        ], days);
      }
    } on FormatException {
      // A damaged plan is left out.
    }
    return null;
  }

  /// A plan as it is stored and backed up.
  static Map<String, Object> planData(ReadingPlan plan) => {
    'key': plan.key,
    'title': plan.title,
    'days': plan.days,
    'chapters': [
      for (final each in plan.chapters!) [each.book, each.chapter],
    ],
  };

  /// Keeps a plan the reader made, replacing any with the same key.
  void saveOwnPlan(ReadingPlan plan) => _save(
    _store.setStringList('ownPlans', [
      for (final each in ownPlans)
        if (each.key != plan.key) jsonEncode(planData(each)),
      jsonEncode(planData(plan)),
    ]),
  );

  void deleteOwnPlan(String key) {
    unfollow(key);
    _store.remove('plan.$key');
    _store.remove('planStart.$key');
    _save(
      _store.setStringList('ownPlans', [
        for (final each in ownPlans)
          if (each.key != key) jsonEncode(planData(each)),
      ]),
    );
  }

  /// The plans shown on Today, in the order they were taken up.
  List<ReadingPlan> get followed {
    // Before there was a choice, a plan was followed by working on it.
    final keys =
        _store.getStringList('following') ??
        {
          ?activePlan,
          for (final plan in plans)
            if (daysRead(plan.key).isNotEmpty) plan.key,
        }.toList();
    return [for (final key in keys) ?plan(key)];
  }

  bool follows(String key) => followed.any((plan) => plan.key == key);

  void follow(String key, {DateTime? now}) {
    if (follows(key)) return;
    final keys = [for (final plan in followed) plan.key, key];
    // Chapters read before this day do not count towards a new plan.
    if (daysRead(key).isEmpty) {
      _store.setInt(
        'planStart.$key',
        (now ?? DateTime.now()).millisecondsSinceEpoch,
      );
    }
    _save(_store.setStringList('following', keys));
  }

  void unfollow(String key) {
    final keys = [
      for (final plan in followed)
        if (plan.key != key) plan.key,
    ];
    if (activePlan == key) {
      keys.isEmpty
          ? _store.remove('activePlan')
          : _store.setString('activePlan', keys.first);
    }
    _save(_store.setStringList('following', keys));
  }

  /// When a plan was taken up, in milliseconds.
  int planStart(String key) => _store.getInt('planStart.$key') ?? 0;

  /// Whether reading a chapter ticks it off.
  bool get autoRead => _store.getBool('autoRead') ?? true;

  set autoRead(bool value) => _save(_store.setBool('autoRead', value));

  static const _places = 8;

  /// Chapters read lately, newest first, one for each book.
  List<Passage> get recentPlaces => [
    for (final each in _store.getStringList('recent') ?? const <String>[])
      if (each.split('.').map(int.tryParse).toList() case [
        final book?,
        final chapter?,
      ])
        Passage(book, chapter),
  ];

  void addRecent(Passage passage) {
    final places = [
      passage,
      for (final each in recentPlaces)
        if (each.book != passage.book) each,
    ];
    _save(
      _store.setStringList('recent', [
        for (final each in places.take(_places)) '${each.book}.${each.chapter}',
      ]),
    );
  }

  /// The day, as a day number, of the last backup; null if never.
  int? get backedUp => _store.getInt('backedUp');

  set backedUp(int? day) => _save(
    day == null ? _store.remove('backedUp') : _store.setInt('backedUp', day),
  );

  /// The day until which the reminder to back up stays quiet.
  int get backupQuiet => _store.getInt('backupQuiet') ?? 0;

  set backupQuiet(int day) => _save(_store.setInt('backupQuiet', day));

  /// The study path last opened, or null.
  String? get activePath => _store.getString('activePath');

  set activePath(String? key) => _save(
    key == null
        ? _store.remove('activePath')
        : _store.setString('activePath', key),
  );

  /// The first day not yet ticked; equal to [ReadingPlan.days] when finished.
  int nextDay(ReadingPlan plan) {
    final read = daysRead(plan.key);
    var next = 0;
    while (next < plan.days && read.contains(next)) {
      next++;
    }
    return next;
  }

  Passage get lastPassage =>
      Passage(_store.getInt('book') ?? 1, _store.getInt('chapter') ?? 1);

  set appearance(Appearance value) =>
      _save(_store.setString('appearance', value.name));

  set textSize(double value) => _save(_store.setDouble('textSize', value));

  set showOriginal(bool value) => _save(_store.setBool('showOriginal', value));

  /// Remembers the position without rebuilding listeners.
  void rememberPassage(Passage passage) {
    _store.setInt('book', passage.book);
    _store.setInt('chapter', passage.chapter);
  }

  // The new value is readable immediately; the write finishes on its own.
  void _save(Future<bool> write) => notifyListeners();

  /// Radio stations marked to be found again.
  List<Station> get radioFavorites => [
    for (final each
        in _store.getStringList('radioFavorites') ?? const <String>[])
      ?Station.fromJson(jsonDecode(each)),
  ];

  bool isFavorite(Station station) =>
      radioFavorites.any((each) => each.id == station.id);

  void toggleFavorite(Station station) {
    final kept = radioFavorites;
    final next = [
      for (final each in kept)
        if (each.id != station.id) each,
    ];
    if (next.length == kept.length) next.add(station);
    _store.setStringList('radioFavorites', [
      for (final each in next) jsonEncode(each.toJson()),
    ]);
    notifyListeners();
  }

  /// Stations not to be listed again.
  Set<String> get radioHidden => {...?_store.getStringList('radioHidden')};

  set radioHidden(Set<String> ids) {
    _store.setStringList('radioHidden', ids.toList());
    notifyListeners();
  }

  /// Whether only stations in English are listed.
  bool get radioEnglish => _store.getBool('radioEnglish') ?? true;
  set radioEnglish(bool value) {
    _store.setBool('radioEnglish', value);
    notifyListeners();
  }

  Station? get radioLast => switch (_store.getString('radioLast')) {
    final kept? => Station.fromJson(jsonDecode(kept)),
    null => null,
  };

  set radioLast(Station? station) {
    if (station == null) return;
    _store.setString('radioLast', jsonEncode(station.toJson()));
    notifyListeners();
  }
}
