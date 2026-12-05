/// The kinds of Christian music the station list can be narrowed to.
enum RadioKind {
  all('All', []),
  worship('Worship', ['worship', 'praise']),
  hymns('Hymns', ['hymn']),
  gospel('Gospel', ['gospel']),
  contemporary('Contemporary', ['contemporary', 'ccm']);

  const RadioKind(this.title, this.words);

  final String title;

  /// A station is of this kind if any of its tags holds one of these.
  final List<String> words;
}

/// One internet radio station, as the directory describes it.
class Station {
  const Station({
    required this.id,
    required this.name,
    required this.url,
    this.codec = '',
    this.bitrate = 0,
    this.country = '',
    this.language = '',
    this.tags = const [],
    this.popularity = 0,
  });

  final String id;
  final String name;
  final String url;
  final String codec;

  /// Kilobits a second; 0 when the directory doesn't know.
  final int bitrate;

  /// Two letters, or empty.
  final String country;
  final String language;
  final List<String> tags;

  /// How many chose it in the last day.
  final int popularity;

  static const _talk = {
    'talk',
    'talk radio',
    'news',
    'news talk',
    'sermon',
    'sermons',
    'preaching',
    'teaching',
    'bible teaching',
  };
  static const _music = ['music', 'worship', 'praise', 'hymn', 'song'];

  // "Worship" alone is used by other faiths too.
  static const _otherFaiths = [
    'islam',
    'quran',
    'hindu',
    'bhajan',
    'buddh',
    'sikh',
    'gurbani',
    'jewish',
  ];

  /// One entry of the directory's answer, or null if it shouldn't be listed:
  /// not secure, not working when last checked, talk with no music, or not
  /// Christian.
  static Station? fromDirectory(Object? entry) {
    if (entry is! Map) return null;
    String text(String key) => switch (entry[key]) {
      final String value => value.trim(),
      _ => '',
    };
    int number(String key) => switch (entry[key]) {
      final num value => value.toInt(),
      _ => 0,
    };
    final resolved = text('url_resolved');
    final url = resolved.isEmpty ? text('url') : resolved;
    final address = Uri.tryParse(url);
    final id = text('stationuuid');
    final name = text('name').replaceAll(RegExp(r'\s+'), ' ');
    if (id.isEmpty || name.isEmpty) return null;
    if (address == null || address.scheme != 'https' || address.host.isEmpty) {
      return null;
    }
    if (entry.containsKey('lastcheckok') && number('lastcheckok') != 1) {
      return null;
    }
    final codec = text('codec').toUpperCase();
    // A television stream.
    if (codec.contains('H.26')) return null;
    final tags = [
      for (final tag in text('tags').toLowerCase().split(','))
        if (tag.trim().isNotEmpty) tag.trim(),
    ];
    bool holds(List<String> words) =>
        tags.any((tag) => words.any(tag.contains));
    if (tags.any(_talk.contains) && !holds(_music)) return null;
    if (holds(_otherFaiths)) return null;
    return Station(
      id: id,
      name: name.length > 80 ? '${name.substring(0, 79)}…' : name,
      url: url,
      codec: codec == 'UNKNOWN' ? '' : codec,
      bitrate: number('bitrate'),
      country: text('countrycode').toUpperCase(),
      language: text('language').toLowerCase(),
      tags: tags,
      popularity: number('clickcount'),
    );
  }

  Map<String, Object> toJson() => {
    'stationuuid': id,
    'name': name,
    'url_resolved': url,
    'codec': codec,
    'bitrate': bitrate,
    'countrycode': country,
    'language': language,
    'tags': tags.join(','),
  };

  /// A station kept by [toJson].
  static Station? fromJson(Object? json) => fromDirectory(json);

  bool isA(RadioKind kind) =>
      kind == RadioKind.all || tags.any((tag) => kind.words.any(tag.contains));

  /// Many stations don't say their language, so the country stands in.
  bool get english => language.isEmpty
      ? const {'US', 'GB', 'CA', 'AU', 'NZ', 'IE'}.contains(country)
      : language.contains('english');

  /// Country, quality and what an hour costs in data.
  String get detail => [
    if (country.isNotEmpty) country,
    if (codec.isNotEmpty || bitrate > 0)
      [if (codec.isNotEmpty) codec, if (bitrate > 0) '${bitrate}k'].join(' '),
    // Kilobits a second, as megabytes an hour.
    if (bitrate > 0) '${(bitrate * 0.45).round()} MB/hour',
  ].join(' · ');
}
