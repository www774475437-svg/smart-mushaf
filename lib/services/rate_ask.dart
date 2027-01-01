import 'dart:async';

import 'package:in_app_review/in_app_review.dart';
import 'settings.dart';

/// The phone's own «do you enjoy the app?» card with its five marks (drawn by Apple or Google, not
/// by the app). The first asking comes once two days of use have passed, at his next opening or just after
/// something he completes, whichever is first. Then after two weeks, then after a month, and after that once
/// a month: each of these waits for the first thing he completes (a page recited well, a wird, a surah
/// memorized, the remembrances), and comes a day later should nothing be completed. The phone itself decides at last
/// whether to show it (Apple: three times a year at most), and it never shows in TestFlight.
class RateAsk {
  static const _steps = [2, 14, 30];
  static const _day = 86400000;

  /// Whether the children's road holds the phone: a child is never asked.
  static bool Function() child = () => false;

  /// Something was completed: if his day of asking has come, he is asked a moment later, when the word that
  /// tells him so has been read.
  static Timer? _soon;
  static void joy() {
    if (!AppSettings.ready || !_due(DateTime.now().millisecondsSinceEpoch, false)) return;
    _soon?.cancel();
    _soon = Timer(const Duration(milliseconds: 2600), () => _ask(false));
  }

  /// A while after the app has opened: the first asking if its two days have passed, and a later one if a
  /// whole day more went by with nothing completed.
  static Future<void> maybe() async {
    final st = AppSettings.I;
    if (st.numOf('rvFirst') == 0) {
      // the first day the app is used: kept in seconds, so it fits
      st.putNum('rvFirst', DateTime.now().millisecondsSinceEpoch ~/ 1000);
      return;
    }
    // The first asking used to wait three days. It now comes after two, and whoever
    // already has the app is asked once anew, the next time he opens it.
    if (st.numOf('rvV2') == 0) {
      st.putNum('rvV2', 1);
      st.putNum('rvStep', 0);
    }
    await _ask(true);
  }

  static bool _due(int now, bool opening) {
    final st = AppSettings.I;
    final first = st.numOf('rvFirst');
    if (first == 0 || child()) return false;
    final step = st.numOf('rvStep');
    final days = step < _steps.length ? _steps[step] : _steps.last + 30 * (step - _steps.length + 1);
    return now - first * 1000 >= (days + (opening && step > 0 ? 1 : 0)) * _day;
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
