/// Menus in other languages, as on the website: Spanish, German, French,
/// Italian and Vietnamese besides English. The Bible text is not translated.
///
/// Interface text is written in English where it is shown and passed through
/// [t], which looks it up in the chosen language's list
/// (assets/i18n/<code>.json, keyed by the English text, many of them the
/// website's own). Anything missing stays in English. test/i18n_test.dart
/// checks that every list has every text passed to [t], and nothing else.
library;

import 'dart:convert';
import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// The languages of the menus: code and own name.
const languages = [
  ('en', 'English'),
  ('es', 'Español'),
  ('de', 'Deutsch'),
  ('fr', 'Français'),
  ('it', 'Italiano'),
  ('vi', 'Tiếng Việt'),
];

/// The language being shown, and its list.
abstract final class Menus {
  static var code = 'en';
  static var _list = const <String, String>{};

  /// The phone's language if the app has it, else English.
  static String fromPhone([Locale? locale]) {
    final phone = (locale ?? PlatformDispatcher.instance.locale).languageCode;
    return languages.any((l) => l.$1 == phone) ? phone : 'en';
  }

  /// Shows [chosen], or the phone's language when it is empty. [read] is how
  /// a file of the app is read.
  static Future<void> use(
    String chosen, {
    Future<String> Function(String path)? read,
  }) async {
    final next = chosen.isEmpty ? fromPhone() : chosen;
    if (next == 'en') {
      code = 'en';
      _list = const {};
      return;
    }
    try {
      final text = await (read ?? rootBundle.loadString)(
        'assets/i18n/$next.json',
      );
      _list = (jsonDecode(text) as Map).cast<String, String>();
      code = next;
    } on Object {
      // Stays as it was.
    }
  }

  /// Sets a list directly, as tests do.
  static void debugUse(String code, Map<String, String> list) {
    Menus.code = code;
    _list = list;
  }
}

/// [english] in the language being shown. Use one plain string literal, so
/// that the test can find it. The same English used two ways gets a context
/// before a bar, `t('chapter|Read')`, which English leaves out.
String t(String english) =>
    Menus._list[english] ??
    (english.contains('|') ? english.split('|').last : english);

/// Puts [vars] into the {name} places of [text], as in
/// `fill(t(text), {'n': 3})` for a text holding {n}.
String fill(String text, Map<String, Object> vars) => text.replaceAllMapped(
  RegExp(r'\{(\w+)\}'),
  (m) => vars.containsKey(m[1]) ? '${vars[m[1]]}' : m[0]!,
);

/// Marks text kept in a table, for [t] to translate where it is shown.
String msg(String english) => english;

/// Shows [chosen] (empty for the phone's language), then builds every page
/// again, keeping where each one is.
Future<void> switchMenus(
  String chosen, {
  Future<String> Function(String path)? read,
}) async {
  await Menus.use(chosen, read: read);
  void rebuild(Element element) {
    element.markNeedsBuild();
    element.visitChildren(rebuild);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(rebuild);
}
