import 'package:flutter_test/flutter_test.dart';
import 'package:smart_mushaf/services/err_log.dart';

void main() {
  test('the faults list keeps what matters', () {
    const then = 1798591000000, later = 1798700000000;
    expect(ErrLog.over('e18d43196', '2026.12.88', then), isTrue);
    expect(ErrLog.over('e18d43196', '2026.12.90', later), isTrue, reason: 'mended, told by an older version');
    expect(ErrLog.over('e18d43196', '2026.12.91', later), isFalse, reason: 'back again after it was mended');
    expect(ErrLog.over('e83c38d91', '2026.12.90', then), isFalse, reason: 'the lag of the mushaf stays');
    expect(ErrLog.over('eb2c76a5a', '2026.12.88', then), isFalse);
    expect(ErrLog.over('e068f6f2d', '2026.12.75', then), isTrue);
    expect(ErrLog.over('eaaaaaaaa', '2026.12.90', later), isFalse, reason: 'not seen yet');
    expect(ErrLog.over('eaaaaaaaa', '2027.1.1', then), isFalse);
  });
}
