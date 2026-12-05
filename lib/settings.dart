import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/bible_repository.dart';
import 'data/reading_plan.dart';
import 'home_widgets/widget_look.dart';

enum Appearance { system, light, sepia, dark }

/// Reader preferences and last position, saved on the device.
class Settings extends ChangeNotifier {
  Settings(this._store);

  static const minTextSize = 14.0;
  static const maxTextSize = 34.0;

  final SharedPreferences _store;

  Appearance get appearance =>
      Appearance.values.asNameMap()[_store.getString('appearance')] ??
      Appearance.dark;

  double get textSize =>
      (_store.getDouble('textSize') ?? 19).clamp(minTextSize, maxTextSize);

  bool get showOriginal => _store.getBool('showOriginal') ?? true;

  /// Whether the map of the chapter's places is docked above the text.
  bool get showMap => _store.getBool('showMap') ?? false;

  set showMap(bool value) => _save(_store.setBool('showMap', value));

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
  bool get keepReading => _store.getBool('keepReading') ?? true;

  set keepReading(bool value) => _save(_store.setBool('keepReading', value));

  /// Finished days of a reading plan, counting from zero.
  Set<int> daysRead(String plan) => {
    for (final day in _store.getStringList('plan.$plan') ?? const <String>[])
      int.parse(day),
  };

  void setDayRead(String plan, int day, bool read) {
    final days = daysRead(plan);
    read ? days.add(day) : days.remove(day);
    _save(_store.setStringList('plan.$plan', [for (final day in days) '$day']));
  }

  void addDaysRead(String plan, Iterable<int> days) {
    final all = daysRead(plan)..addAll(days);
    _save(_store.setStringList('plan.$plan', [for (final day in all) '$day']));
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

  set activePlan(String? key) {
    if (key == null || key == activePlan) return;
    _save(_store.setString('activePlan', key));
  }

  /// The plan last worked on, or else any with a day ticked.
  ReadingPlan? get currentPlan =>
      ReadingPlan.all.where((plan) => plan.key == activePlan).firstOrNull ??
      ReadingPlan.all
          .where((plan) => daysRead(plan.key).isNotEmpty)
          .firstOrNull;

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
}
