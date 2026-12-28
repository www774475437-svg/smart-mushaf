import 'package:in_app_review/in_app_review.dart';
import 'settings.dart';

/// The phone's own «do you enjoy the app?» card with its five marks (drawn by Apple or Google, not
/// by the app): after a day of use, then after two weeks, then after a month, and after that
/// once a month. The phone itself decides at last whether to show it (Apple: three times a year at
/// most), and it never shows in TestFlight.
class RateAsk {
  static const _steps = [1, 14, 30];

  static Future<void> maybe() async {
    final st = AppSettings.I;
    final now = DateTime.now().millisecondsSinceEpoch;
    var first = st.numOf('rvFirst');
    if (first == 0) {
      // the first day the app is used: kept in seconds, so it fits
      st.putNum('rvFirst', now ~/ 1000);
      return;
    }
    // The first asking used to wait three days. From this version it comes after one, and whoever
    // already has the app is asked once anew, the next time he opens it.
    if (st.numOf('rvV2') == 0) {
      st.putNum('rvV2', 1);
      st.putNum('rvStep', 0);
    }
    first *= 1000;
    final step = st.numOf('rvStep');
    final days = step < _steps.length ? _steps[step] : _steps.last + 30 * (step - _steps.length + 1);
    if (now - first < days * 86400000) return;
    st.putNum('rvStep', step + 1);
    try {
      final r = InAppReview.instance;
      if (await r.isAvailable()) await r.requestReview();
    } catch (_) {}
  }
}
