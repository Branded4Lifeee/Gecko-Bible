import 'dart:async';

import 'package:flutter/material.dart';

import '../data/bible_repository.dart';
import '../settings.dart';
import '../ui/panels.dart';
import 'radio_bar.dart';
import 'radio_player.dart';
import 'station.dart';

/// Christian stations to listen to while reading.
class RadioScreen extends StatefulWidget {
  const RadioScreen({
    super.key,
    required this.radio,
    required this.settings,
    required this.repository,
    this.onKLove,
  });

  final RadioPlayer radio;
  final Settings settings;
  final BibleRepository repository;

  /// Opens K-LOVE's own player inside the app.
  final VoidCallback? onKLove;

  @override
  State<RadioScreen> createState() => _RadioScreenState();
}

class _RadioScreenState extends State<RadioScreen> {
  RadioPlayer get radio => widget.radio;
  Settings get settings => widget.settings;

  var kind = RadioKind.all;

  /// What was last played before this page opened. Held still, so the list
  /// doesn't jump about as stations are chosen.
  late final Station? last = settings.radioLast;
  List<Station>? stations;
  var loading = false;
  var failed = false;

  /// Radio is off in the United Kingdom, so nothing is asked for there.
  bool get blocked => widget.repository.inUk;

  @override
  void initState() {
    super.initState();
    // Read now, before anything is chosen here.
    last;
    stations = radio.stations;
    if (stations == null && !blocked) unawaited(_load());
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      failed = false;
    });
    try {
      final found = await radio.load();
      if (!mounted) return;
      setState(() => stations = found);
    } catch (error) {
      debugPrint('Radio list: $error');
      if (mounted) setState(() => failed = true);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  void _hide(Station station) {
    settings.radioHidden = {...settings.radioHidden, station.id};
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('${station.name} is hidden'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () =>
                settings.radioHidden = settings.radioHidden..remove(station.id),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final actions = [
      if (!blocked)
        IconButton(
          tooltip: 'Look again for stations',
          icon: const Icon(Icons.refresh),
          onPressed: loading ? null : _load,
        ),
    ];
    return BackdropScaffold(
      title: 'Christian radio',
      actions: actions,
      body: Column(
        children: [
          Expanded(
            child: blocked
                ? const _Note(
                    "Radio isn't offered in the United Kingdom for now. "
                    'Linking there to stations without a UK license can break '
                    'copyright law.',
                  )
                : ListenableBuilder(
                    listenable: Listenable.merge([radio, settings]),
                    builder: (context, _) => _list(context),
                  ),
          ),
          SafeArea(top: false, child: RadioBar(radio: radio)),
        ],
      ),
    );
  }

  Widget _list(BuildContext context) {
    final theme = Theme.of(context);
    final quiet = theme.textTheme.bodySmall;
    final hidden = settings.radioHidden;
    final favorites = settings.radioFavorites;
    final shown = [
      for (final station in stations ?? const <Station>[])
        if (!hidden.contains(station.id) &&
            station.isA(kind) &&
            (!settings.radioEnglish || station.english))
          station,
    ];

    Widget tile(Station station, List<Station> among) {
      final chosen = radio.active && radio.station?.id == station.id;
      return _Tile(
        station: station,
        state: chosen ? radio.state : RadioState.idle,
        favorite: favorites.any((each) => each.id == station.id),
        // Tapping the one playing pauses it.
        onPlay: () =>
            chosen ? radio.toggle() : radio.play(station, among: among),
        onFavorite: () => settings.toggleFavorite(station),
        onHide: () => _hide(station),
      );
    }

    // Only the styles there is something of.
    final styles = {
      RadioKind.all,
      kind,
      for (final station in stations ?? const <Station>[])
        if (!hidden.contains(station.id)) ...station.kinds,
    };

    // The rows above the long list, which is built as it is scrolled.
    final head = <Widget>[
      Text(
        'Listen while you read. It keeps playing with the screen off. Radio '
        'needs the internet and uses data; Wi-Fi is best.',
        style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
      ),
      if (widget.onKLove case final open?) ...[
        const SizedBox(height: 12),
        Panel(
          children: [
            Material(
              type: MaterialType.transparency,
              child: ListTile(
                contentPadding: const EdgeInsets.only(left: 12, right: 12),
                leading: const CircleAvatar(child: Icon(Icons.radio)),
                title: const Text('K-LOVE'),
                subtitle: const Text(
                  'Their own player, inside the app. It may stop with the '
                  'screen off.',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: open,
              ),
            ),
          ],
        ),
      ],
      if (favorites.isNotEmpty) ...[
        const SectionLabel('Favorites'),
        Panel(children: [for (final each in favorites) tile(each, favorites)]),
      ],
      if (last case final last?
          when !favorites.any((each) => each.id == last.id)) ...[
        const SectionLabel('Last played'),
        Panel(
          children: [
            tile(last, [last, ...shown.where((each) => each.id != last.id)]),
          ],
        ),
      ],
      const SectionLabel('Stations'),
      Wrap(
        spacing: 8,
        children: [
          for (final each in RadioKind.values.where(styles.contains))
            ChoiceChip(
              label: Text(each.title),
              selected: kind == each,
              showCheckmark: false,
              onSelected: (_) => setState(() => kind = each),
            ),
          FilterChip(
            label: const Text('English only'),
            selected: settings.radioEnglish,
            onSelected: (on) => settings.radioEnglish = on,
          ),
        ],
      ),
      const SizedBox(height: 8),
      if (loading)
        const Padding(
          padding: EdgeInsets.all(24),
          child: Center(child: CircularProgressIndicator()),
        )
      else if (failed) ...[
        const Text(
          "Couldn't get the station list. Check your connection and try again.",
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton(onPressed: _load, child: const Text('Try again')),
        ),
      ] else if (shown.isEmpty && stations != null)
        const Text(
          'No stations of this style. Try another, or turn off '
          '"English only".',
        ),
    ];
    final foot = <Widget>[
      const SizedBox(height: 12),
      Text(
        'Stations come from Radio Browser, a free list kept by volunteers, so '
        "the app can't vouch for what each one plays. Press and hold a "
        'station to hide it.',
        style: quiet,
      ),
      if (hidden.isNotEmpty)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () => settings.radioHidden = const {},
            child: Text('Show hidden stations (${hidden.length})'),
          ),
        ),
    ];
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      itemCount: head.length + shown.length + foot.length,
      itemBuilder: (context, index) {
        if (index < head.length) return head[index];
        final at = index - head.length;
        if (at < shown.length) return tile(shown[at], shown);
        return foot[at - shown.length];
      },
    );
  }
}

class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(24),
    child: Align(alignment: Alignment.topCenter, child: Text(text)),
  );
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.station,
    required this.state,
    required this.favorite,
    required this.onPlay,
    required this.onFavorite,
    required this.onHide,
  });

  final Station station;

  /// Idle unless this is the station chosen.
  final RadioState state;
  final bool favorite;
  final VoidCallback onPlay;
  final VoidCallback onFavorite;
  final VoidCallback onHide;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final chosen = state != RadioState.idle;
    return Material(
      type: MaterialType.transparency,
      child: ListTile(
        contentPadding: const EdgeInsets.only(left: 12, right: 4),
        selected: chosen,
        leading: CircleAvatar(
          backgroundColor: chosen
              ? scheme.primary
              : scheme.surfaceContainerHighest,
          foregroundColor: chosen ? scheme.onPrimary : scheme.onSurface,
          child: switch (state) {
            RadioState.idle => const Icon(Icons.play_arrow),
            RadioState.playing => const Icon(Icons.graphic_eq),
            RadioState.connecting => const Icon(Icons.more_horiz),
            RadioState.paused => const Icon(Icons.pause),
            RadioState.failed => const Icon(Icons.error_outline),
          },
        ),
        title: Text(station.name, maxLines: 2, overflow: TextOverflow.ellipsis),
        subtitle: station.detail.isEmpty ? null : Text(station.detail),
        trailing: IconButton(
          tooltip: favorite
              ? 'Remove ${station.name} from favorites'
              : 'Add ${station.name} to favorites',
          icon: Icon(favorite ? Icons.star : Icons.star_border),
          color: favorite ? scheme.primary : null,
          onPressed: onFavorite,
        ),
        onTap: onPlay,
        onLongPress: onHide,
      ),
    );
  }
}
