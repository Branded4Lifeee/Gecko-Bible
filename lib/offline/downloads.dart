import 'package:flutter/foundation.dart';

import '../data/bible_repository.dart';
import '../stories/picture_store.dart';
import '../voice/voice_store.dart';
import '../voice/voices.dart';

/// One thing being downloaded, or waiting its turn.
class Download {
  var done = 0;
  var total = 0;
  var running = false;
  var stopped = false;

  /// Why it ended early; null while all is well.
  String? problem;

  bool get active => problem == null;

  /// How far along, or null before that is known.
  double? get share => total == 0 ? null : done / total;
}

/// Downloads asked for, done one at a time. They carry on while the reader is
/// elsewhere in the app.
class Downloads extends ChangeNotifier {
  Downloads({this.pictures, this.voices});

  /// Null where nothing can be downloaded.
  final PictureStore? pictures;
  final VoiceStore? voices;

  final _jobs = <String, Download>{};
  Future<void> _last = Future.value();

  static String picturesId(PictureSet set) => set.name;

  /// A whole group of books has an id of its own, apart from single books.
  static String voiceId(Voice voice, String what) => '${voice.id}:$what';

  Download? job(String id) => _jobs[id];

  void _start(String id, Future<void> Function(Download job) work) {
    if (_jobs[id]?.active ?? false) return;
    final job = _jobs[id] = Download();
    notifyListeners();
    _last = _last.then((_) async {
      if (job.stopped) return;
      job.running = true;
      notifyListeners();
      try {
        await work(job);
        if (_jobs[id] == job) _jobs.remove(id);
      } on PictureProblem catch (problem) {
        job.problem = problem.message;
      } on VoiceProblem catch (problem) {
        job.problem = problem.message;
      } catch (error) {
        debugPrint('Download failed: $error');
        job.problem = "Couldn't download. Check your connection.";
      }
      job.running = false;
      notifyListeners();
    });
  }

  void _report(Download job, int done, int total) {
    job
      ..done = done
      ..total = total;
    notifyListeners();
  }

  void stop(String id) {
    _jobs.remove(id)?.stopped = true;
    notifyListeners();
  }

  void fetchPictures(PictureSet set) => _start(
    picturesId(set),
    (job) => pictures!.all(
      set,
      stop: () => job.stopped,
      onProgress: (done, total) => _report(job, done, total),
    ),
  );

  /// Downloads [books] as read by [voice].
  void fetchVoice(Voice voice, String what, List<Book> books) =>
      _start(voiceId(voice, what), (job) async {
        final total = books.fold(0, (sum, book) => sum + book.chapters);
        var done = 0;
        _report(job, 0, total);
        for (final book in books) {
          for (var chapter = 1; chapter <= book.chapters; chapter++) {
            if (job.stopped) return;
            await voices!.chapter(voice.forBook(book.code), book.code, chapter);
            _report(job, ++done, total);
          }
        }
      });
}
