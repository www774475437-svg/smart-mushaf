import 'dart:async';

import 'package:in_app_review/in_app_review.dart';
import 'settings.dart';

/// The phone's own «do you enjoy the app?» card with its five marks (drawn by Apple or Google, not
/// by the app). It used to come after two days of use. Since 2027-01-02 it comes late, to one who is likely
/// pleased with the app (asked: «أخّرها… بعد أسبوع إلى أسبوع ونص… خاصة الذي يدخل له يوميًا»): after a week for one who
/// opened the app on six of its days, or after ten days for one who opened it on five; and then only just after
/// something he completes (a page recited well, a wird, a surah memorized, the remembrances). One who opens it
/// every day and completes nothing is asked at an opening, after ten days. Later askings: after a month, after
/// two, and then every two months. The phone itself decides at last whether to show it (Apple: three times a
/// year at most), and it never shows in TestFlight. Beside it stands the strip's own «قيّم التطبيق», which only
/// opens the store's page for one who means to rate.
class RateAsk {
  static const _later = [30, 60];
  static const _day = 86400000;

  /// Whether the children's road holds the phone: a child is never asked.
  static bool Function() child = () => false;

  /// He has had the app three days or more: the strip's «قيّم التطبيق» is shown to him.
  static bool get settled {
    if (!AppSettings.ready || child()) return false;
    final first = AppSettings.I.numOf('rvFirst');
    return first > 0 && DateTime.now().millisecondsSinceEpoch - first * 1000 >= 3 * _day;
  }

  /// Something was completed: if his day of asking has come, he is asked a moment later, when the word that
  /// tells him so has been read.
  static Timer? _soon;
  static void joy() {
    if (!AppSettings.ready || !_due(DateTime.now().millisecondsSinceEpoch, false)) return;
    _soon?.cancel();
    _soon = Timer(const Duration(milliseconds: 2600), () => _ask(false));
  }

  /// A while after the app has opened: the day is counted among his days of use, and he is asked here only
  /// where nothing he completes has brought the asking.
  static Future<void> maybe() async {
    final st = AppSettings.I;
    final now = DateTime.now();
    final fresh = st.numOf('rvFirst') == 0;
    // the first day the app is used: kept in seconds, so it fits
    if (fresh) st.putNum('rvFirst', now.millisecondsSinceEpoch ~/ 1000);
    final day = (now.millisecondsSinceEpoch + now.timeZoneOffset.inMilliseconds) ~/ _day;
    if (st.numOf('rvDay') != day) {
      // one who had the app before its days were counted begins with three of them at most
      final since = fresh ? 0 : (now.millisecondsSinceEpoch - st.numOf('rvFirst') * 1000) ~/ _day;
      final seed = st.numOf('rvDay') == 0 ? (since > 3 ? 3 : since) : 0;
      st.putNum('rvDays', st.numOf('rvDays') + 1 + seed);
      st.putNum('rvDay', day);
    }
    if (fresh) return;
    await _ask(true);
  }

  static bool _due(int now, bool opening) => due(
      now: now, first: AppSettings.I.numOf('rvFirst'), step: AppSettings.I.numOf('rvStep'), days: AppSettings.I.numOf('rvDays'), opening: opening, child: child());

  /// Whether the asking is due. [first] in seconds, [days] the days he opened the app on, [step] the askings made.
  static bool due({required int now, required int first, required int step, required int days, required bool opening, bool child = false}) {
    if (first == 0 || child) return false;
    final since = (now - first * 1000) ~/ _day;
    if (step == 0) {
      if (opening) return since >= 10 && days >= 8;
      return (since >= 7 && days >= 6) || (since >= 10 && days >= 5);
    }
    final after = step - 1 < _later.length ? _later[step - 1] : _later.last + 60 * (step - _later.length);
    return since >= after + (opening ? 2 : 0);
  }

  static Future<void> _ask(bool opening) async {
    if (!_due(DateTime.now().millisecondsSinceEpoch, opening)) return;
    final st = AppSettings.I;
    st.putNum('rvStep', st.numOf('rvStep') + 1);
    try {
      final r = InAppReview.instance;
      if (await r.isAvailable()) await r.requestReview();
    } catch (_) {}
  }
}
