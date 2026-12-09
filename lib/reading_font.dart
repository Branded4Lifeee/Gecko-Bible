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
