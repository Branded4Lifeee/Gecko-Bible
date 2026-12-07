import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/bible_repository.dart';
import 'player.dart';
import 'speech.dart';
import 'voice_store.dart';
import 'voices.dart';

/// Chooses who reads, and looks after what has been downloaded.
Future<void> showVoiceSheet(BuildContext context, ReadingPlayer player) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => VoiceSheet(player: player),
    );

class VoiceSheet extends StatefulWidget {
  const VoiceSheet({super.key, required this.player});

  final ReadingPlayer player;

  @override
  State<VoiceSheet> createState() => _VoiceSheetState();
}

/// What is known about one voice for the book being read.
class _About {
  const _About(this.note, {this.bytes = 0, this.kept = 0, this.ready = true});

  final String note;

  /// The size of the whole book, if known.
  final int bytes;

  /// Bytes of this voice on the phone.
  final int kept;

  /// False where nothing has been published to download.
  final bool ready;
}

class _VoiceSheetState extends State<VoiceSheet> {
  final _about = <String, _About>{};
  Map<String, dynamic> _sizes = const {};

  /// Chapters fetched and in all, while a book downloads.
  (int, int)? _downloading;
  var _stop = false;

  ReadingPlayer get player => widget.player;
  Book get book => player.repository.book(
    player.passage?.book ?? player.settings.lastPassage.book,
  );

  @override
  void initState() {
    super.initState();
    _learn();
  }

  @override
  void dispose() {
    _stop = true;
    super.dispose();
  }

  Future<void> _learn() async {
    try {
      _sizes =
          jsonDecode(await rootBundle.loadString('assets/voice_sizes.json'))
              as Map<String, dynamic>;
    } catch (_) {
      // Only the sizes shown are missing.
    }
    for (final voice in Voice.choices) {
      if (voice.kind != VoiceKind.phone) _learnAbout(voice);
    }
  }

  Future<void> _learnAbout(Voice voice) async {
    final store = player.store;
    if (store == null) return;
    final reads = voice.forBook(book.code);
    var note = '';
    var bytes = 0;
    var ready = true;
    var kept = 0;
    try {
      kept = await store.kept(reads);
      if (reads.kind == VoiceKind.person) {
        final megabytes = (_sizes[reads.id] as Map?)?[book.code] as num?;
        bytes = ((megabytes ?? 0) * 1024 * 1024).round();
      } else {
        if (reads != voice) {
          note = 'Not recorded: ${reads.name}, a computer voice, reads it. ';
        }
        final index = await store.index(reads);
        final size = index?.sizeOf(book.code);
        ready = size != null;
        bytes = size ?? 0;
        if (!ready) note += 'Not ready to download yet.';
      }
    } catch (_) {
      note = '${note}Needs a connection the first time.';
    }
    if (mounted) {
      setState(
        () => _about[voice.id] = _About(
          note,
          bytes: bytes,
          kept: kept,
          ready: ready,
        ),
      );
    }
  }

  static String _size(int bytes) => bytes < 1024 * 1024
      ? '${(bytes / 1024).ceil()} KB'
      : '${(bytes / (1024 * 1024)).ceil()} MB';

  void _choose(Voice voice) {
    HapticFeedback.selectionClick();
    setState(() => player.settings.voice = voice.id);
    player.changeVoice();
  }

  Future<void> _downloadBook(Voice voice) async {
    final reads = voice.forBook(book.code);
    final read = book;
    final messenger = ScaffoldMessenger.maybeOf(context);
    _stop = false;
    for (var chapter = 1; chapter <= read.chapters; chapter++) {
      if (_stop) break;
      if (mounted) setState(() => _downloading = (chapter, read.chapters));
      try {
        await player.store!.chapter(reads, read.code, chapter);
      } on VoiceProblem catch (error) {
        messenger?.showSnackBar(SnackBar(content: Text(error.message)));
        break;
      }
    }
    if (mounted) {
      setState(() => _downloading = null);
      await _learnAbout(voice);
    }
  }

  Future<void> _remove(Voice voice) async {
    await player.store!.remove(voice.forBook(book.code));
    await _learnAbout(voice);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final chosen = Voice.byId(player.settings.voice);
    final downloadable = player.store != null && player.audio != null;

    Widget heading(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 4),
      child: Text(text, style: theme.textTheme.titleSmall),
    );

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.85,
      ),
      child: ListView(
        shrinkWrap: true,
        padding: EdgeInsets.only(
          bottom: MediaQuery.paddingOf(context).bottom + 16,
        ),
        children: [
          SwitchListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 24),
            title: const Text('Read the Hebrew and Greek'),
            subtitle: Text(
              "Your phone's Hebrew or Greek voice reads the Old Testament in "
              'Hebrew and Aramaic and the New Testament and the Apocrypha in '
              'Greek, as the phone says them today. The English stays on '
              'screen. Where a verse has no original, English is read.',
              style: theme.textTheme.bodySmall,
            ),
            value: player.settings.listenOriginal,
            onChanged: (on) {
              HapticFeedback.selectionClick();
              setState(() => player.settings.listenOriginal = on);
              player.changeVoice();
            },
          ),
          const Divider(height: 24),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text('Who reads', style: theme.textTheme.titleLarge),
          ),
          _tile(Voice.phone, chosen),
          if (chosen == Voice.phone)
            Padding(
              padding: const EdgeInsets.only(left: 72, right: 24),
              child: Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (_) => _PhoneVoices(player: player),
                  ),
                  child: const Text("Choose from the phone's voices"),
                ),
              ),
            ),
          if (downloadable) ...[
            heading('Recordings of people'),
            for (final voice in Voice.choices)
              if (voice.kind == VoiceKind.person) _tile(voice, chosen),
            heading('Computer voices'),
            for (final voice in Voice.choices)
              if (voice.kind == VoiceKind.computer) _tile(voice, chosen),
          ],
          const Divider(height: 24),
          SwitchListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 24),
            title: const Text('Carry on to the next chapter'),
            value: player.settings.keepReading,
            onChanged: (on) => setState(() => player.settings.keepReading = on),
          ),
          if (downloadable)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
              child: Text(
                'A chapter is downloaded the first time you play it and kept '
                'for offline listening. Nothing is fetched otherwise.',
                style: theme.textTheme.bodySmall,
              ),
            ),
        ],
      ),
    );
  }

  Widget _tile(Voice voice, Voice chosen) {
    final theme = Theme.of(context);
    final selected = voice == chosen;
    final about = _about[voice.id];
    final downloading = _downloading;
    final note = [voice.about, ?about?.note].join(' ').trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 24),
          selected: selected,
          leading: Icon(
            selected ? Icons.radio_button_checked : Icons.radio_button_off,
          ),
          title: Text(voice.name),
          subtitle: Text(note, style: theme.textTheme.bodySmall),
          onTap: () => _choose(voice),
        ),
        if (selected && about != null && voice.kind != VoiceKind.phone)
          Padding(
            padding: const EdgeInsets.only(left: 72, right: 24),
            child: Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (downloading != null) ...[
                  Text('Chapter ${downloading.$1} of ${downloading.$2}'),
                  TextButton(
                    onPressed: () => _stop = true,
                    child: const Text('Stop'),
                  ),
                ] else if (about.ready)
                  TextButton.icon(
                    icon: const Icon(Icons.download),
                    label: Text(
                      'All of ${book.name}'
                      '${about.bytes > 0 ? ' (${_size(about.bytes)})' : ''}',
                    ),
                    onPressed: () => _downloadBook(voice),
                  ),
                if (downloading == null && about.kept > 0)
                  TextButton(
                    onPressed: () => _remove(voice),
                    child: Text('Remove downloads (${_size(about.kept)})'),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// The voices installed on the phone, each read aloud when tapped.
class _PhoneVoices extends StatefulWidget {
  const _PhoneVoices({required this.player});

  final ReadingPlayer player;

  @override
  State<_PhoneVoices> createState() => _PhoneVoicesState();
}

class _PhoneVoicesState extends State<_PhoneVoices> {
  late final Future<List<PhoneVoice>> voices = widget.player.speech.voices();

  static const _places = {
    'US': 'American',
    'GB': 'British',
    'AU': 'Australian',
    'IN': 'Indian',
    'NG': 'Nigerian',
    'ZA': 'South African',
    'IE': 'Irish',
    'SG': 'Singaporean',
  };

  static String _place(String locale) {
    final region = locale.split(RegExp('[-_]')).last.toUpperCase();
    return _places[region] ?? locale;
  }

  Future<void> _choose(PhoneVoice? voice) async {
    final player = widget.player;
    setState(
      () => player.settings.phoneVoice = voice == null
          ? null
          : '${voice.name}|${voice.locale}',
    );
    // A reading under way takes it up; otherwise let it be heard.
    if (player.active && !player.recorded) {
      await player.seekVerse(player.current);
    } else if (!player.active && voice != null) {
      await player.speech.stop();
      await player.speech.speak(
        'In the beginning was the Word.',
        speed: player.speed,
        voice: voice,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final chosen = widget.player.settings.phoneVoice;
    return AlertDialog(
      title: const Text("Phone's voices"),
      contentPadding: const EdgeInsets.symmetric(vertical: 12),
      content: SizedBox(
        width: double.maxFinite,
        child: FutureBuilder(
          future: voices,
          builder: (context, snapshot) {
            final list = snapshot.data;
            if (list == null) {
              return const SizedBox(
                height: 80,
                child: Center(child: CircularProgressIndicator()),
              );
            }
            if (list.isEmpty) {
              return const Padding(
                padding: EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                  "Your phone didn't list any voices. More can be added in "
                  "the phone's text-to-speech settings.",
                ),
              );
            }
            final counted = <String, int>{};
            return ListView(
              shrinkWrap: true,
              children: [
                ListTile(
                  selected: chosen == null,
                  title: const Text("The phone's usual voice"),
                  onTap: () => _choose(null),
                ),
                for (final voice in list)
                  ListTile(
                    selected: chosen == '${voice.name}|${voice.locale}',
                    title: Text(
                      '${_place(voice.locale)} '
                      '${counted.update(_place(voice.locale), (n) => n + 1, ifAbsent: () => 1)}',
                    ),
                    onTap: () => _choose(voice),
                  ),
              ],
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Done'),
        ),
      ],
    );
  }
}
