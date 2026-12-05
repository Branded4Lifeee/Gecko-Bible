/// One version and what changed in it.
class Release {
  const Release(this.version, this.date, this.changes);

  final String version;
  final String date;
  final List<String> changes;
}

/// Reads CHANGELOG.md: "## 1.2.3 (date)" followed by "- change" lines, newest
/// version first.
List<Release> parseChangelog(String text) {
  final releases = <Release>[];
  final heading = RegExp(r'^## (\d+(?:\.\d+)*)(?: \((.+)\))?\s*$');
  for (final line in text.split('\n')) {
    final match = heading.firstMatch(line);
    if (match != null) {
      releases.add(Release(match[1]!, match[2] ?? '', []));
    } else if (line.startsWith('- ') && releases.isNotEmpty) {
      releases.last.changes.add(line.substring(2).trim());
    }
  }
  return releases;
}

/// Whether version [a] comes after version [b].
bool isNewerVersion(String a, String b) {
  List<int> parts(String version) => [
    for (final part in version.split('.')) int.tryParse(part) ?? 0,
  ];
  final left = parts(a);
  final right = parts(b);
  for (var i = 0; i < left.length || i < right.length; i++) {
    final x = i < left.length ? left[i] : 0;
    final y = i < right.length ? right[i] : 0;
    if (x != y) return x > y;
  }
  return false;
}
