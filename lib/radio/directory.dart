import 'dart:convert';
import 'dart:io';

import 'station.dart';

/// Radio Browser (radio-browser.info), a free directory of stations run by
/// volunteers. It is only asked when the radio is opened or a station chosen.
class RadioDirectory {
  RadioDirectory({
    this.agent = 'Branded4Life',
    Future<String> Function(Uri address)? get,
    Future<List<String>> Function()? servers,
  }) : _given = get,
       _find = servers ?? _lookUp;

  /// Names the app to the directory, as it asks.
  final String agent;

  final Future<String> Function(Uri address)? _given;
  final Future<List<String>> Function() _find;
  List<String>? _servers;

  static const _home = 'api.radio-browser.info';

  /// The tags asked for, and how many stations of each. A tag also finds the
  /// longer ones that hold it, so "christian" brings in Christian rock, rap,
  /// metal and the rest; the limits are high so that no style is crowded out.
  static const _asked = {
    'christian': 3000,
    'gospel': 1000,
    'worship': 500,
    'praise': 300,
    'hymn': 200,
    'ccm': 200,
    'jesus': 200,
    'holy hip': 100,
  };

  /// The servers there are today, in a random order to share the load.
  static Future<List<String>> _lookUp() async {
    const patience = Duration(seconds: 5);
    final names = <String>{};
    try {
      final addresses = await InternetAddress.lookup(
        'all.$_home',
      ).timeout(patience);
      for (final address in addresses) {
        try {
          final host = (await address.reverse().timeout(patience)).host;
          if (host.endsWith('.$_home')) names.add(host);
        } on Exception {
          // The others will do.
        }
      }
    } on Exception {
      // Fall back on the known names.
    }
    return [...names.toList()..shuffle(), 'all.$_home', 'de1.$_home'];
  }

  Future<String> _get(Uri address) async {
    if (_given case final given?) return given(address);
    final client = HttpClient()
      ..userAgent = agent
      ..connectionTimeout = const Duration(seconds: 8);
    try {
      final request = await client.getUrl(address);
      final response = await request.close().timeout(
        const Duration(seconds: 12),
      );
      if (response.statusCode != 200) {
        throw HttpException('${response.statusCode}', uri: address);
      }
      return await response
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 30));
    } finally {
      client.close(force: true);
    }
  }

  /// Christian stations, the most chosen first. Throws when no server answers.
  Future<List<Station>> christianStations() async {
    final servers = _servers ??= await _find();
    Object? last;
    for (final server in List.of(servers)) {
      try {
        final answers = await Future.wait([
          for (final MapEntry(key: tag, value: limit) in _asked.entries)
            _get(
              Uri.https(server, '/json/stations/search', {
                'tag': tag,
                'hidebroken': 'true',
                'order': 'clickcount',
                'reverse': 'true',
                'limit': '$limit',
              }),
            ),
        ]);
        return _merge([
          for (final answer in answers) ...jsonDecode(answer) as List,
        ]);
      } catch (error) {
        last = error;
        // Ask another first next time.
        servers
          ..remove(server)
          ..add(server);
      }
    }
    throw last ?? const HttpException('No directory server');
  }

  /// One of each: the same stream is often entered more than once.
  static List<Station> _merge(List<Object?> entries) {
    final stations = [
      for (final entry in entries) ?Station.fromDirectory(entry),
    ]..sort((a, b) => b.popularity.compareTo(a.popularity));
    final seen = <String>{};
    final kept = <Station>[];
    for (final station in stations) {
      final marks = [station.id, station.url, station.name.toLowerCase()];
      if (marks.any(seen.contains)) continue;
      seen.addAll(marks);
      kept.add(station);
    }
    return kept;
  }

  /// Tells the directory a station was chosen, which is how it ranks them.
  Future<void> chosen(Station station) async {
    try {
      final servers = _servers ??= await _find();
      await _get(Uri.https(servers.first, '/json/url/${station.id}'));
    } catch (_) {
      // The station plays without it.
    }
  }
}
