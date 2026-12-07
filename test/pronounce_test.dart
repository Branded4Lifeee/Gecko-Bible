import 'package:flutter_test/flutter_test.dart';
import 'package:gecko_bible/study/greek_sound.dart';
import 'package:gecko_bible/study/pronounce.dart';

void main() {
  test('Hebrew spellings are written as they sound', () {
    expect(sayIt('be.re.Shit'), 'beh-reh-SHEET');
    expect(sayIt("'E.lo.Him"), 'eh-loh-HEEM');
    expect(sayIt('ha.sha.Ma.yim'), 'hah-shah-MAH-yeem');
    expect(sayIt('che.sed'), 'kheh-sed');
    expect(sayIt("'al-pe.Nei"), 'ahl peh-NAY');
    expect(sayIt('Shit'), 'sheet');
    expect(sayIt('[ ]'), '');
  });

  test('Greek words are respelled with the stress in capitals', () {
    expect(sayGreek('οὕτως'), 'OO-tos');
    expect(sayGreek('ἠγάπησεν'), 'ee-GAH-pee-sen');
    expect(sayGreek('ὁ'), 'oh');
    expect(sayGreek('γὰρ'), 'gahr');
    expect(sayGreek('λόγος'), 'LOH-gos');
    expect(sayGreek('θεός'), 'theh-OS');
    expect(sayGreek('Ἰησοῦς'), 'ee-ee-SOOS');
    expect(sayGreek('Χριστός'), 'khrees-TOS');
    expect(sayGreek('ἄνθρωπος'), 'AHN-throh-pos');
    expect(sayGreek('πνεῦμα'), 'PNEV-mah');
    expect(sayGreek('Παῦλος'), 'PAV-los');
    expect(sayGreek('κόσμος'), 'KOS-mos');
    expect(sayGreek('ἐστίν'), 'es-TEEN');
    expect(sayGreek('ἀγάπη'), 'ah-GAH-pee');
    expect(sayGreek('Μωϋσῆς'), 'moh-ee-SEES');
    expect(sayGreek('καὶ'), 'keh');
    expect(sayGreek('ἄγγελος'), 'AHN-yeh-los');
    expect(sayGreek('ἔργον'), 'ER-gon');
    expect(sayGreek('ἁμαρτία'), 'ah-mahr-TEE-ah');
    expect(sayGreek('ἐκκλησία'), 'ek-klee-SEE-ah');
    expect(sayGreek('ἐμπρός'), 'em-BROS');
    expect(sayGreek('ἀπὸ τοῦ'), 'ah-POH too');
  });

  test('Greek letters with no sound of their own are left out', () {
    expect(sayGreek(''), '');
    expect(sayGreek('·;'), '');
    expect(sayGreek('Θεὸς,'), 'theh-OS');
  });

  test('a tagged word is shown with its guide', () {
    expect(
      soundOf(hebrew: true, text: 'בְּרֵאשִׁ֖ית', translit: 'be.re.Shit'),
      'beh-reh-SHEET',
    );
    expect(
      soundOf(hebrew: false, text: 'οὕτως', translit: 'houtōs'),
      'OO-tos  (houtōs)',
    );
    expect(soundOf(hebrew: false, text: 'ὁ', translit: ''), 'oh');
  });

  test('Greek is made ready for a phone voice', () {
    expect(speakableGreek('οὕτως γὰρ'), 'ούτως γάρ');
    expect(speakableGreek('Ἰησοῦς'), 'ιησούς');
    expect(speakableGreek('ἠγάπησεν'), 'ηγάπησεν');
    expect(speakableGreek('Μωϋσῆς'), 'μωϋσής');
    expect(speakableGreek('τῷ θεῷ'), 'τώ θεώ');
  });
}
