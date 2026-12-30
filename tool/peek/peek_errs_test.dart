import 'package:flutter_test/flutter_test.dart';
import 'package:smart_mushaf/services/err_log.dart';

void main() {
  test('the faults list keeps what matters', () {
    const then = 1798591000000, later = 1798700000000;
    const nul = 'Null check operator used on a null value', lag = 'تأخر الرسم في قسم «المصحف»';
    expect(ErrLog.over('e18d43196', '2026.12.88', then, nul), isTrue);
    expect(ErrLog.over('e18d43196', '2026.12.90', later, nul), isTrue, reason: 'mended, told by an older version');
    expect(ErrLog.over('e18d43196', '2026.12.92', later, nul), isFalse, reason: 'back again after it was mended');
    expect(ErrLog.over('e83c38d91', '2026.12.90', later, lag), isTrue, reason: 'the lag of an old version');
    expect(ErrLog.over('e83c38d91', '2026.12.92', later, lag), isFalse, reason: 'the lag of the new version stays');
    expect(ErrLog.over('eaaaaaaaa', '2026.12.90', later, nul), isFalse, reason: 'not seen yet');
    expect(ErrLog.over('eaaaaaaaa', '2027.1.1', then, nul), isFalse);
  });
}
