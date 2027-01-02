import 'package:flutter_test/flutter_test.dart';
import 'package:smart_mushaf/services/err_log.dart';

void main() {
  test('the faults list keeps what matters', () {
    // gone over on 2027-01-02: what 2027.1.20 and the versions before it told until then
    const then = 1798902000000, after = 1798903600000 + 90000000;
    const nul = 'Null check operator used on a null value', lag = 'تأخر الرسم في قسم «المصحف»', range = 'RangeError (length): Invalid value: Not in inclusive range 0..6235: 6236';
    expect(ErrLog.over('e18d43196', '2026.12.88', then, nul), isTrue);
    expect(ErrLog.over('eaaaaaaaa', '2027.1.20', then, nul), isTrue, reason: 'gone over on 2027-01-02');
    expect(ErrLog.over('e5ab571c4', '2026.12.95', after, range), isTrue, reason: 'mended, told by an older version');
    expect(ErrLog.over('e33917e17', '2027.1.20', after, nul), isTrue, reason: 'the arena, mended, told again by the version that had it');
    expect(ErrLog.over('e33917e17', '2027.1.21', after, nul), isFalse, reason: 'back again after it was mended');
    expect(ErrLog.over('e83c38d91', '2027.1.20', after, lag), isTrue, reason: 'the lag of an old version');
    expect(ErrLog.over('eb7dc1b2c', '2027.1.1', after, 'توقف التطبيق وهو مفتوح'), isTrue, reason: 'a full memory, mended, told by an older version');
    expect(ErrLog.over('e83c38d91', '2027.1.21', after, lag), isFalse, reason: 'the lag of the new version stays');
    expect(ErrLog.over('eaaaaaaaa', '2027.1.20', after, nul), isFalse, reason: 'not seen yet');
    expect(ErrLog.over('eaaaaaaaa', '2027.1.21', then, nul), isFalse);
    expect(ErrLog.over('eaaaaaaaa', '2027.2.1', then, nul), isFalse);
  });
}
