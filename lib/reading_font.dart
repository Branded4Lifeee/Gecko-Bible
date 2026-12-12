import 'package:flutter/widgets.dart';

import 'settings.dart';
import 'settings_scope.dart';
import 'theme.dart';

/// The typeface the text of the Bible is set in: the one the person chose,
/// or the app's own serif where nothing has been chosen.
String readingFamily(BuildContext context) =>
    switch (SettingsScope.maybeOf(context)?.readingFont) {
      ReadingFont.clear => 'AtkinsonHyperlegible',
      _ => serif,
    };

/// How much farther apart than usual the lines are set, 1 for as designed.
double readingSpacing(BuildContext context) =>
    SettingsScope.maybeOf(context)?.lineSpacing ?? 1;

/// Room added between letters and between words, as a share of the text size,
/// when the reader asked for wider letters; zero otherwise.
({double letters, double words}) readingRoom(BuildContext context) =>
    SettingsScope.maybeOf(context)?.widerLetters ?? false
    ? (letters: 0.06, words: 0.22)
    : (letters: 0, words: 0);
