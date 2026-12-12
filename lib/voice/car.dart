/// Reading aloud and radio in the car, through Android Auto
/// (android_kotlin/Car.kt). The car lists Continue reading, the day's plan
/// reading and the stations kept in the radio; choosing one plays it here.
library;

import 'dart:convert';

import '../data/bible_repository.dart';
import '../i18n/i18n.dart';
import '../radio/radio_player.dart';
import '../radio/station.dart';
import '../settings.dart';
import 'audio.dart';
import 'player.dart';

/// The day's reading of the plan heading Today, if one is under way.
List<Passage>? planReading(BibleRepository repository, Settings settings) {
  final plan = settings.currentPlan;
  if (plan == null || !settings.follows(plan.key)) return null;
  final next = settings.nextDay(plan);
  if (next >= plan.days) return null;
  final chapters = plan.schedule(
    repository.books,
    repository.chapterLengths,
  )[next];
  return chapters.isEmpty ? null : chapters;
}

/// The stations the car offers: the kept ones, then the last one played.
List<Station> carStations(Settings settings) {
  final kept = settings.radioFavorites;
  final last = settings.radioLast;
  return [
    ...kept,
    if (last != null && !kept.any((each) => each.id == last.id)) last,
  ];
}

/// What the car lists.
List<CarItem> carItems(
  BibleRepository repository,
  Settings settings, {
  required bool radio,
}) {
  String place(Passage passage) =>
      '${repository.book(passage.book).name} ${passage.chapter}';
  final plan = settings.currentPlan;
  final today = planReading(repository, settings);
  return [
    CarItem('resume', t('Continue reading aloud'), place(settings.lastPassage)),
    if (plan != null && today != null)
      CarItem(
        'today',
        t('Today’s reading'),
        '${plan.title}: ${today.map(place).join(', ')}',
      ),
    if (radio)
      for (final station in carStations(settings))
        CarItem('station:${station.id}', station.name, t('Christian radio')),
  ];
}

/// Plays what [id] names in the car's list.
Future<void> playFromCar(
  String id, {
  required BibleRepository repository,
  required Settings settings,
  required ReadingPlayer player,
  RadioPlayer? radio,
}) async {
  if (id.startsWith('station:')) {
    final stations = carStations(settings);
    final key = id.substring('station:'.length);
    for (final station in stations) {
      if (station.id == key) {
        await radio?.play(station, among: stations);
        return;
      }
    }
    return;
  }
  if (radio?.active ?? false) await radio!.stop();
  if (id == 'today') {
    final today = planReading(repository, settings);
    if (today != null) return player.playAll(today);
  }
  await player.start(settings.lastPassage);
}

/// Sends the car's list when it changes.
class CarMenu {
  CarMenu(this.audio);

  final AudioOut audio;
  String? _sent;

  Future<void> send(List<CarItem> items) async {
    final next = jsonEncode([for (final item in items) item.toJson()]);
    if (next == _sent) return;
    _sent = next;
    try {
      await audio.carMenu(
        items,
        closed: t('Open Branded 4 Life on your phone first.'),
      );
    } catch (_) {
      // The car is extra; the app works without it.
    }
  }
}
