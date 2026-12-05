import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// When each character of one verse is spoken, in milliseconds.
class VerseTiming {
  VerseTiming(this.ord, this.times, this.end);

  /// The verse's place in its chapter, from zero.
  final int ord;
  final Int32List times;
  final int end;

  int get start => times.first;
  int get length => times.length;

  /// How many characters have been reached at [ms], with the fraction of the
  /// way through the one being spoken.
  double filled(int ms) {
    if (ms < start) return 0;
    if (ms >= end) return length.toDouble();
    var low = 0, high = length - 1;
    while (low < high) {
      final middle = (low + high + 1) >> 1;
      times[middle] <= ms ? low = middle : high = middle - 1;
    }
    // Characters that share a moment fill together.
    var first = low;
    while (first > 0 && times[first - 1] == times[low]) {
      first--;
    }
    final next = low + 1 < length ? times[low + 1] : end;
    final part = next > times[low]
        ? (ms - times[low]) / (next - times[low])
        : 1;
    return first + (low + 1 - first) * part.toDouble();
  }
}

/// The timings of a chapter, as made by tool/voices.
class ChapterTimings {
  ChapterTimings(this.verses);

  /// Reads the gzipped file. Throws if it is not what the tools write.
  factory ChapterTimings.read(List<int> bytes) {
    final data = jsonDecode(utf8.decode(gzip.decode(bytes))) as Map;
    if (data['v'] != 1) throw const FormatException('Unknown timings');
    final verses = <VerseTiming>[];
    for (final verse in (data['verses'] as List).cast<Map>()) {
      var at = (verse['s'] as int) * 10;
      final steps = (verse['d'] as List).cast<int>();
      if (steps.isEmpty) continue;
      final times = Int32List(steps.length);
      for (var i = 0; i < steps.length; i++) {
        at += steps[i] * 10;
        times[i] = at;
      }
      verses.add(
        VerseTiming(verse['o'] as int, times, (verse['e'] as int) * 10),
      );
    }
    return ChapterTimings(verses);
  }

  /// In the order they are read.
  final List<VerseTiming> verses;

  VerseTiming? of(int ord) {
    for (final verse in verses) {
      if (verse.ord == ord) return verse;
    }
    return null;
  }

  /// The verse being read at [ms]: the last to have started, or the first.
  VerseTiming? at(int ms) {
    if (verses.isEmpty) return null;
    var found = verses.first;
    for (final verse in verses) {
      if (verse.start > ms) break;
      found = verse;
    }
    return found;
  }
}
