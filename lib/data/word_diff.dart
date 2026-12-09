/// Which words of one wording are not in another, so that two translations of
/// a verse can be read with their differences marked.
library;

/// A word with its punctuation stripped and case ignored, for matching.
String _key(String word) =>
    word.toLowerCase().replaceAll(RegExp(r"[^\p{L}\p{N}']", unicode: true), '');

/// The words of [other], each with whether it has no match in [base].
///
/// Words are matched in order (the longest common run of words), so a word
/// that appears in both texts but in a different place still counts as
/// different, and punctuation and capitals are ignored.
List<(String, bool)> differences(String base, String other) {
  final a = [for (final word in base.split(RegExp(r'\s+'))) _key(word)];
  final words = other.trim().split(RegExp(r'\s+'));
  final b = [for (final word in words) _key(word)];
  // lengths[i][j]: the longest run shared by a[i..] and b[j..].
  final lengths = List.generate(
    a.length + 1,
    (_) => List.filled(b.length + 1, 0),
  );
  for (var i = a.length - 1; i >= 0; i--) {
    for (var j = b.length - 1; j >= 0; j--) {
      lengths[i][j] = a[i] == b[j] && b[j].isNotEmpty
          ? lengths[i + 1][j + 1] + 1
          : lengths[i + 1][j] > lengths[i][j + 1]
          ? lengths[i + 1][j]
          : lengths[i][j + 1];
    }
  }
  final shared = <int>{};
  var i = 0, j = 0;
  while (i < a.length && j < b.length) {
    if (a[i] == b[j] && b[j].isNotEmpty) {
      shared.add(j);
      i++;
      j++;
    } else if (lengths[i + 1][j] >= lengths[i][j + 1]) {
      i++;
    } else {
      j++;
    }
  }
  return [
    for (var n = 0; n < words.length; n++) (words[n], !shared.contains(n)),
  ];
}
