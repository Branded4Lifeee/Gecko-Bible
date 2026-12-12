import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/bible_repository.dart';
import '../i18n/i18n.dart';
import '../settings_scope.dart';
import '../stories/picture_store.dart';
import '../ui/gallery.dart';
import '../voice/voices.dart';
import 'downloads.dart';

/// "4 MB", "1.2 GB".
String sizeWords(num bytes) {
  if (bytes >= 1e9) return '${(bytes / 1e9).toStringAsFixed(1)} GB';
  if (bytes >= 1e6) return '${(bytes / 1e6).round()} MB';
  if (bytes > 0) return 'under 1 MB';
  return '0 MB';
}

/// Everyone whose reading takes up room: the voices to choose and the one who
/// stands in for the recordings.
const _kept = [
  Voice.barry,
  Voice.bob,
  Voice.jordan,
  Voice.hannah,
  Voice.bella,
  Voice.emma,
  Voice.michael,
];

/// Rebuilds a page when anything about the downloads changes.
mixin _Watch<T extends StatefulWidget> on State<T> {
  Downloads get downloads;
  Listenable? _watched;
  var _looking = false;
  var _again = false;

  /// Looks at what is on the phone.
  Future<void> look();

  @override
  void initState() {
    super.initState();
    _watched = Listenable.merge([
      downloads,
      ?downloads.pictures,
      ?downloads.voices,
    ])..addListener(_changed);
    _changed();
  }

  @override
  void dispose() {
    _watched?.removeListener(_changed);
    super.dispose();
  }

  Future<void> _changed() async {
    if (mounted) setState(() {});
    // One look at a time; changes meanwhile are caught by one more.
    if (_looking) {
      _again = true;
      return;
    }
    _looking = true;
    try {
      do {
        _again = false;
        await look();
      } while (_again && mounted);
    } catch (error) {
      debugPrint('Could not look over the downloads: $error');
    }
    _looking = false;
    if (mounted) setState(() {});
  }
}

/// One thing that can be downloaded: what it is, where it stands and the one
/// button that fits.
class _Row extends StatelessWidget {
  const _Row({
    required this.title,
    required this.under,
    this.job,
    this.onDownload,
    this.onStop,
    this.onRemove,
  });

  final String title;
  final String under;
  final Download? job;
  final VoidCallback? onDownload;
  final VoidCallback? onStop;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final job = this.job;
    final busy = job != null && job.active;
    final status = !busy
        ? job?.problem
        : !job.running
        ? 'Waiting its turn'
        : job.total == 0
        ? 'Starting'
        : '${job.done} of ${job.total}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GalleryRow(
          title: title,
          under: status == null ? under : '$under\n$status',
          trailing: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (busy)
                TextButton(onPressed: onStop, child: const Text('Stop'))
              else ...[
                if (onDownload != null)
                  TextButton(
                    onPressed: onDownload,
                    child: const Text('Download'),
                  ),
                if (onRemove != null)
                  TextButton(onPressed: onRemove, child: const Text('Remove')),
              ],
            ],
          ),
        ),
        if (busy && job.running)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: LinearProgressIndicator(value: job.share),
          ),
      ],
    );
  }
}

/// Asks before removing something that would take a while to fetch again.
Future<bool> _sure(BuildContext context, String what) async =>
    await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Remove from this phone?'),
        content: Text('$what You can download it again.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: const Text('Keep'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(true),
            child: const Text('Remove'),
          ),
        ],
      ),
    ) ??
    false;

Widget _heading(BuildContext context, String text) => Padding(
  padding: const EdgeInsets.fromLTRB(20, 24, 20, 6),
  child: Text(text, style: Theme.of(context).textTheme.headlineSmall),
);

/// Everything that can be kept on the phone for use without a connection.
class OfflineScreen extends StatefulWidget {
  const OfflineScreen({
    super.key,
    required this.repository,
    required this.downloads,
  });

  final BibleRepository repository;
  final Downloads downloads;

  @override
  State<OfflineScreen> createState() => _OfflineScreenState();
}

class _OfflineScreenState extends State<OfflineScreen> with _Watch {
  @override
  Downloads get downloads => widget.downloads;

  final _pictures = <PictureSet, ({int items, int bytes})>{};
  final _voices = <Voice, int>{};

  /// The books the chosen voice has whole on the phone.
  var _voiceBooks = const <String, ({int chapters, int bytes})>{};

  /// Megabytes of each book read by each person, from assets/voice_sizes.json.
  var _sizes = const <String, Map<String, num>>{};

  @override
  void initState() {
    super.initState();
    rootBundle
        .loadString('assets/voice_sizes.json')
        .then((text) {
          final all = (jsonDecode(text) as Map).map(
            (k, v) => MapEntry(k as String, (v as Map).cast<String, num>()),
          );
          if (mounted) setState(() => _sizes = all);
        })
        .catchError((Object _) {});
  }

  /// The voice chosen to read aloud.
  Voice get _voice =>
      Voice.byId(SettingsScope.maybeOf(context)?.voice ?? 'phone');

  /// The books [voice] reads in its own voice.
  List<Book> _voiceList(Voice voice) => [
    for (final book in widget.repository.books)
      if (book.chapters > 0 &&
          (voice.kind != VoiceKind.person ||
              recordedBooks.containsKey(book.code)))
        book,
  ];

  /// What is still to download for everything: the books the chosen voice has
  /// not got whole, and about how many megabytes in all (null where the
  /// voice's size is not known ahead).
  ({List<Book> books, double? megabytes, bool pictures}) _still() {
    final voice = _voice;
    var megabytes = 0.0;
    var known = true;
    var pictures = false;
    for (final (set, size) in const [
      (PictureSet.stories, 52),
      (PictureSet.art, 21),
    ]) {
      final here = _pictures[set]?.items ?? 0;
      if (here < set.items) {
        pictures = true;
        megabytes += size * (1 - here / set.items);
      }
    }
    final books = <Book>[];
    if (voice.kind != VoiceKind.phone && downloads.voices != null) {
      final sizes = _sizes[voice.id];
      for (final book in _voiceList(voice)) {
        if ((_voiceBooks[book.code]?.chapters ?? 0) >= book.chapters) continue;
        books.add(book);
        final size = sizes?[book.code];
        if (size == null) {
          known = false;
        } else {
          megabytes += size;
        }
      }
    }
    return (
      books: books,
      megabytes: known ? megabytes : null,
      pictures: pictures && downloads.pictures != null,
    );
  }

  Future<void> _everything() async {
    final still = _still();
    final megabytes = still.megabytes;
    if (megabytes == null || megabytes > 200) {
      final go = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: Text(t('A large download')),
          content: Text(
            megabytes == null
                ? t('This can be a gigabyte or more. Use Wi-Fi if you can.')
                : fill(t('This is about {size}. Use Wi-Fi if you can.'), {
                    'size': sizeWords(megabytes * 1e6),
                  }),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialog).pop(false),
              child: Text(t('Not now')),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialog).pop(true),
              child: Text(t('Download')),
            ),
          ],
        ),
      );
      if (go != true || !mounted) return;
    }
    if (downloads.pictures != null) {
      for (final set in PictureSet.values) {
        if ((_pictures[set]?.items ?? 0) < set.items) {
          downloads.fetchPictures(set);
        }
      }
    }
    if (still.books.isNotEmpty) {
      downloads.fetchVoice(_voice, 'everything', still.books);
    }
  }

  /// One tap for everything: both picture sets and the chosen voice's books.
  Widget _all(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final still = _still();
    final voice = _voice;
    final jobs = [
      for (final set in PictureSet.values)
        ?downloads.job(Downloads.picturesId(set)),
      ?downloads.job(Downloads.voiceId(voice, 'everything')),
    ].where((job) => job.active).toList();
    final busy = jobs.isNotEmpty;
    final done = !still.pictures && still.books.isEmpty;
    final megabytes = still.megabytes;
    Widget line(String text, bool here) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            here ? Icons.check_circle : Icons.radio_button_unchecked,
            size: 18,
            color: here ? scheme.primary : scheme.onSurfaceVariant,
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(text)),
        ],
      ),
    );
    final storiesHere =
        (_pictures[PictureSet.stories]?.items ?? 0) >= PictureSet.stories.items;
    final artHere =
        (_pictures[PictureSet.art]?.items ?? 0) >= PictureSet.art.items;
    final voiceSize = _sizes[voice.id] == null
        ? ''
        : sizeWords(
            _voiceList(voice).fold<num>(
                  0,
                  (sum, b) => sum + (_sizes[voice.id]![b.code] ?? 0),
                ) *
                1e6,
          );
    return Card.outlined(
      margin: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: scheme.primary),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              t('Everything at once'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            line(
              t(
                'Every book, the original languages, the maps and the dictionaries, already in the app',
              ),
              true,
            ),
            if (downloads.pictures != null) ...[
              line(
                fill(t('Story book pictures, about {size}'), {'size': '52 MB'}),
                storiesHere,
              ),
              line(
                fill(t('Art for the scriptures, about {size}'), {
                  'size': '21 MB',
                }),
                artHere,
              ),
            ],
            if (downloads.voices != null)
              voice.kind == VoiceKind.phone
                  ? line(
                      t(
                        'Reading aloud with the phone voice, which needs nothing',
                      ),
                      true,
                    )
                  : line(
                      voiceSize.isEmpty
                          ? fill(t('Every book read by {voice}'), {
                              'voice': voice.name,
                            })
                          : fill(
                              t('Every book read by {voice}, about {size}'),
                              {'voice': voice.name, 'size': voiceSize},
                            ),
                      still.books.isEmpty,
                    ),
            const SizedBox(height: 12),
            if (done)
              Text(
                t('Everything is on this phone. It works with no connection.'),
                style: TextStyle(color: scheme.primary),
              )
            else if (busy) ...[
              for (final job in jobs)
                if (job.running)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: LinearProgressIndicator(value: job.share),
                  ),
              TextButton(
                onPressed: () {
                  for (final set in PictureSet.values) {
                    downloads.stop(Downloads.picturesId(set));
                  }
                  downloads.stop(Downloads.voiceId(voice, 'everything'));
                },
                child: Text(t('Stop')),
              ),
            ] else ...[
              FilledButton(
                onPressed: _everything,
                child: Text(t('Download everything')),
              ),
              const SizedBox(height: 6),
              Text(
                megabytes == null
                    ? t('Still to download: can be a gigabyte or more.')
                    : fill(t('Still to download: about {size}.'), {
                        'size': sizeWords(megabytes * 1e6),
                      }),
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Future<void> look() async {
    if (downloads.pictures case final store?) {
      for (final set in PictureSet.values) {
        _pictures[set] = await store.onPhone(set);
      }
    }
    if (downloads.voices case final store?) {
      for (final voice in _kept) {
        _voices[voice] = await store.kept(voice);
      }
      if (mounted && _voice.kind != VoiceKind.phone) {
        _voiceBooks = await store.books(_voice);
      }
    }
  }

  int get _total =>
      _pictures.values.fold(0, (sum, each) => sum + each.bytes) +
      _voices.values.fold(0, (sum, bytes) => sum + bytes);

  Widget _set(PictureSet set, String title, String about) {
    final here = _pictures[set];
    final whole = (here?.items ?? 0) >= set.items;
    final id = Downloads.picturesId(set);
    return _Row(
      title: title,
      under: whole
          ? '${sizeWords(here!.bytes)}, all on this phone'
          : (here?.items ?? 0) > 0
          ? '$about ${here!.items} of ${set.items} on this phone.'
          : about,
      job: downloads.job(id),
      onDownload: whole ? null : () => downloads.fetchPictures(set),
      onStop: () => downloads.stop(id),
      onRemove: (here?.bytes ?? 0) == 0
          ? null
          : () async {
              if (await _sure(context, '$title will be removed.')) {
                await downloads.pictures!.remove(set);
              }
            },
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GalleryScaffold(
      title: 'Offline downloads',
      body: ListView(
        padding: EdgeInsets.only(
          bottom: MediaQuery.paddingOf(context).bottom + 24,
        ),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(sizeWords(_total), style: galleryTitle(context, 46)),
                Text(
                  'downloaded to this phone',
                  style: TextStyle(color: scheme.primary),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Every book, the original languages, the maps and the '
                  'dictionaries are in the app already.',
                ),
                const SizedBox(height: 8),
                Text(
                  t(
                    'Reading, notes, highlights and anything downloaded here work with no connection. Some things need the internet: anything shared with other people or devices, such as sync, share links and group plans, and also radio, voices not downloaded yet and the downloads themselves.',
                  ),
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
          _all(context),
          if (downloads.pictures != null) ...[
            _heading(context, 'Pictures'),
            _set(
              PictureSet.stories,
              'Story book pictures',
              'About 52 MB. The full pictures for every story.',
            ),
            _set(
              PictureSet.art,
              'Art for the scriptures',
              'About 21 MB. All 100 engravings, sharp.',
            ),
          ],
          if (downloads.voices != null) ...[
            _heading(context, 'Voices'),
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                "The phone's own voice needs nothing. Others download a "
                'chapter as you listen, or ahead of time here.',
              ),
            ),
            for (final voice in Voice.choices)
              if (voice.kind != VoiceKind.phone)
                GalleryRow(
                  title: voice.name,
                  under: [
                    voice.kind == VoiceKind.person
                        ? 'A person'
                        : 'Computer voice',
                    if ((_voices[voice] ?? 0) > 0)
                      '${sizeWords(_voices[voice]!)} on this phone',
                  ].join(', '),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => VoiceDownloadsScreen(
                        repository: widget.repository,
                        downloads: downloads,
                        voice: voice,
                      ),
                    ),
                  ),
                ),
            if ((_voices[Voice.michael] ?? 0) > 0)
              _Row(
                title: Voice.michael.name,
                under:
                    '${sizeWords(_voices[Voice.michael]!)}. Reads what the '
                    'recordings leave out.',
                onRemove: () async {
                  if (await _sure(context, 'His readings will be removed.')) {
                    await downloads.voices!.remove(Voice.michael);
                  }
                },
              ),
          ],
        ],
      ),
    );
  }
}

/// What one voice reads, to download by testament or by book.
class VoiceDownloadsScreen extends StatefulWidget {
  const VoiceDownloadsScreen({
    super.key,
    required this.repository,
    required this.downloads,
    required this.voice,
  });

  final BibleRepository repository;
  final Downloads downloads;
  final Voice voice;

  @override
  State<VoiceDownloadsScreen> createState() => _VoiceDownloadsScreenState();
}

class _VoiceDownloadsScreenState extends State<VoiceDownloadsScreen>
    with _Watch {
  @override
  Downloads get downloads => widget.downloads;

  Voice get voice => widget.voice;

  /// A person reads only the books they recorded.
  late final _books = [
    for (final book in widget.repository.books)
      if (voice.kind != VoiceKind.person ||
          recordedBooks.containsKey(book.code))
        book,
  ];

  var _here = const <String, ({int chapters, int bytes})>{};

  /// Megabytes of each book, where the app knows them.
  var _sizes = const <String, num>{};

  @override
  void initState() {
    super.initState();
    _learnSizes();
  }

  Future<void> _learnSizes() async {
    try {
      final all = jsonDecode(
        await rootBundle.loadString('assets/voice_sizes.json'),
      );
      final mine = (all as Map)[voice.id];
      if (mine != null && mounted) {
        setState(() => _sizes = (mine as Map).cast<String, num>());
      }
    } catch (_) {
      // Only the sizes shown are missing.
    }
  }

  @override
  Future<void> look() async => _here = await downloads.voices!.books(voice);

  String _size(List<Book> books) {
    var sum = 0.0;
    for (final book in books) {
      final size = _sizes[book.code];
      if (size == null) return '';
      sum += size * 1e6;
    }
    return 'About ${sizeWords(sum)}. ';
  }

  bool _whole(Book book) => (_here[book.code]?.chapters ?? 0) >= book.chapters;

  Future<void> _fetch(String what, List<Book> books) async {
    var megabytes = 0.0;
    for (final book in books) {
      if (!_whole(book)) megabytes += _sizes[book.code] ?? 0;
    }
    // Computer voices are not measured ahead; many books at once are large.
    if (megabytes > 200 || (_sizes.isEmpty && books.length > 5)) {
      final go = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: const Text('A large download'),
          content: Text(
            megabytes > 0
                ? 'This is about ${sizeWords(megabytes * 1e6)}. Use Wi-Fi if '
                      'you can.'
                : 'This can be a gigabyte or more. Use Wi-Fi if you can.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialog).pop(false),
              child: const Text('Not now'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialog).pop(true),
              child: const Text('Download'),
            ),
          ],
        ),
      );
      if (go != true) return;
    }
    downloads.fetchVoice(voice, what, books);
  }

  Widget _group(String title, List<Book> books) {
    final id = Downloads.voiceId(voice, title);
    final here = books.where(_whole).length;
    return _Row(
      title: title,
      under: '${_size(books)}$here of ${books.length} books here.',
      job: downloads.job(id),
      onDownload: here == books.length ? null : () => _fetch(title, books),
      onStop: () => downloads.stop(id),
    );
  }

  Widget _book(Book book) {
    final here = _here[book.code];
    final id = Downloads.voiceId(voice, book.code);
    return _Row(
      title: book.name,
      under: here != null
          ? '${here.chapters} of ${book.chapters} chapters, '
                '${sizeWords(here.bytes)}'
          : '${_size([book])}${book.chapters} '
                '${book.chapters == 1 ? 'chapter' : 'chapters'}',
      job: downloads.job(id),
      onDownload: _whole(book) ? null : () => _fetch(book.code, [book]),
      onStop: () => downloads.stop(id),
      onRemove: here == null
          ? null
          : () => downloads.voices!.removeBook(voice, book.code),
    );
  }

  @override
  Widget build(BuildContext context) {
    final old = [
      for (final book in _books)
        if (book.section == 'Old Testament') book,
    ];
    final later = [
      for (final book in _books)
        if (book.section == 'New Testament') book,
    ];
    return GalleryScaffold(
      title: voice.name,
      body: ListView.builder(
        padding: EdgeInsets.only(
          bottom: MediaQuery.paddingOf(context).bottom + 24,
        ),
        itemCount: _books.length + 1,
        itemBuilder: (context, index) {
          if (index > 0) return _book(_books[index - 1]);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                child: Text(voice.about),
              ),
              _group('New Testament', later),
              _group('Old Testament', old),
              if ((_here.values.fold(0, (sum, each) => sum + each.bytes)) > 0)
                Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: TextButton(
                      onPressed: () async {
                        if (await _sure(
                          context,
                          'Everything ${voice.name} reads will be removed.',
                        )) {
                          await downloads.voices!.remove(voice);
                        }
                      },
                      child: const Text('Remove everything by this voice'),
                    ),
                  ),
                ),
              _heading(context, 'Book by book'),
            ],
          );
        },
      ),
    );
  }
}
