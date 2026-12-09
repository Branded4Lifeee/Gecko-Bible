import 'package:flutter/material.dart';

import '../settings.dart';

/// The three colour schemes a home screen widget, and so a shared verse
/// picture, is drawn in. "System" widgets are light by day and dark by night.
enum PictureTheme {
  dark,
  light,
  sepia,
  woodsy;

  /// The scheme for the app's appearance, where the phone is [platform].
  static PictureTheme of(Appearance appearance, Brightness platform) =>
      switch (appearance) {
        Appearance.dark => dark,
        Appearance.light => light,
        Appearance.sepia => sepia,
        Appearance.woodsy => woodsy,
        Appearance.system => platform == Brightness.dark ? dark : light,
      };
}

/// The colours of one scheme, named as tool/make_widgets.py names them.
/// test/picture_test.dart fails if the two drift apart.
class PicturePalette {
  const PicturePalette(this.colours);

  /// Every colour by its role in tool/make_widgets.py.
  final Map<String, Color> colours;

  Color _of(String role) => colours[role]!;

  Color get start => _of('start');
  Color get end => _of('end');
  Color get edge => _of('edge');
  Color get text => _of('text');
  Color get muted => _of('muted');
  Color get accent => _of('accent');
  Color get rubric => _of('rubric');
  Color get frame => _of('frame');
  Color get initial => _of('initial');
  Color get gold => _of('gold');
  Color get stoneStart => _of('stonestart');
  Color get stoneEnd => _of('stoneend');
  Color get glow => _of('glow');
  Color get engravingPage => _of('eng_page');
  Color get engravingRule => _of('eng_rule');
  Color get engravingText => _of('eng_text');
  Color get engravingMuted => _of('eng_muted');
  Color get engravingAccent => _of('eng_accent');

  static PicturePalette of(PictureTheme theme) => switch (theme) {
    PictureTheme.dark => dark,
    PictureTheme.light => light,
    PictureTheme.sepia => sepia,
    PictureTheme.woodsy => woodsy,
  };

  static const dark = PicturePalette({
    'start': Color(0xFF1E2D60),
    'end': Color(0xFF15214A),
    'edge': Color(0x59E2B65C),
    'text': Color(0xFFF4F0E4),
    'muted': Color(0xFFB3BCD9),
    'accent': Color(0xFFE2B65C),
    'rubric': Color(0xFFE2B65C),
    'frame': Color(0xFFC99A45),
    'initial': Color(0xFF14204A),
    'gold': Color(0xFFF0CC7D),
    'stonestart': Color(0xFF22232E),
    'stoneend': Color(0xFF10111A),
    'glow': Color(0x33E9C06A),
    'eng_page': Color(0xFF090E22),
    'eng_rule': Color(0xFF28325A),
    'eng_text': Color(0xFFF4F0E4),
    'eng_muted': Color(0xFFA7B1D3),
    'eng_accent': Color(0xFFE2B65C),
  });

  static const woodsy = PicturePalette({
    'start': Color(0xFF3A2B1E),
    'end': Color(0xFF241A12),
    'edge': Color(0x59E48B45),
    'text': Color(0xFFF1E7D3),
    'muted': Color(0xFFCDBD9F),
    'accent': Color(0xFFE48B45),
    'rubric': Color(0xFFE48B45),
    'frame': Color(0xFFB9743A),
    'initial': Color(0xFF241A12),
    'gold': Color(0xFFF2B676),
    'stonestart': Color(0xFF2B241C),
    'stoneend': Color(0xFF15110D),
    'glow': Color(0x33E48B45),
    'eng_page': Color(0xFF1B1510),
    'eng_rule': Color(0xFF4A3A2A),
    'eng_text': Color(0xFFF1E7D3),
    'eng_muted': Color(0xFFBFAE92),
    'eng_accent': Color(0xFFE48B45),
  });

  static const light = PicturePalette({
    'start': Color(0xFFDDE1F9),
    'end': Color(0xFFF4F3FA),
    'edge': Color(0x594B5C92),
    'text': Color(0xFF1A1B21),
    'muted': Color(0xFF45464F),
    'accent': Color(0xFF4B5C92),
    'rubric': Color(0xFF9B2D1F),
    'frame': Color(0xFFA97C2C),
    'initial': Color(0xFF7D1F14),
    'gold': Color(0xFF765008),
    'stonestart': Color(0xFFFBF7EC),
    'stoneend': Color(0xFFEDE6D3),
    'glow': Color(0x2EC99A45),
    'eng_page': Color(0xFFFBF9F4),
    'eng_rule': Color(0xFFDCD7C9),
    'eng_text': Color(0xFF161B30),
    'eng_muted': Color(0xFF565D78),
    'eng_accent': Color(0xFF24398A),
  });

  static const sepia = PicturePalette({
    'start': Color(0xFFF4ECD8),
    'end': Color(0xFFF4ECD8),
    'edge': Color(0x594B5C92),
    'text': Color(0xFF1A1B21),
    'muted': Color(0xFF45464F),
    'accent': Color(0xFF4B5C92),
    'rubric': Color(0xFF9B2D1F),
    'frame': Color(0xFFA97C2C),
    'initial': Color(0xFF7D1F14),
    'gold': Color(0xFF765008),
    'stonestart': Color(0xFFF7EFDC),
    'stoneend': Color(0xFFE9DCBC),
    'glow': Color(0x2EC99A45),
    'eng_page': Color(0xFFF4ECD8),
    'eng_rule': Color(0xFFD6C9A8),
    'eng_text': Color(0xFF161B30),
    'eng_muted': Color(0xFF565D78),
    'eng_accent': Color(0xFF24398A),
  });
}
