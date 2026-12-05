import 'package:flutter_test/flutter_test.dart';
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
}
