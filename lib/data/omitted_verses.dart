/// Verses that the King James Bible and the Syriac Peshitta have, but the
/// oldest Greek manuscripts do not. The main text follows those manuscripts,
/// so it skips their numbers; the reader marks each place, and the verse can
/// be read from there.
library;

/// Book code, then chapter, then the verse numbers the main text skips.
const omittedVerses = <String, Map<int, List<int>>>{
  'MAT': {
    17: [21],
    18: [11],
    23: [14],
  },
  'MRK': {
    7: [16],
    9: [44, 46],
    11: [26],
    15: [28],
  },
  'LUK': {
    17: [36],
    23: [17],
  },
  'JHN': {
    5: [4],
  },
  'ACT': {
    8: [37],
    15: [34],
    24: [7],
    28: [29],
  },
  'ROM': {
    16: [24],
  },
};

/// A skipped verse as one of the older texts gives it.
class OmittedText {
  const OmittedText(this.text, this.source);

  final String text;

  /// Which text it is, for the line under the verse.
  final String source;
}
