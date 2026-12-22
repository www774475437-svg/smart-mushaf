import 'package:in_app_review/in_app_review.dart';
import 'settings.dart';

/// The phone's own «do you enjoy the app?» card with its five marks (drawn by Apple or Google, not
/// by the app): after three days of use, then after two weeks, then after a month, and after that
/// once a month. The phone itself decides at last whether to show it (Apple: three times a year at
/// most), and it never shows in TestFlight.
class RateAsk {
  static const _steps = [3, 14, 30];

  static Future<void> maybe() async {
    final st = AppSettings.I;
    final now = DateTime.now().millisecondsSinceEpoch;
    var first = st.numOf('rvFirst');
    if (first == 0) {
      // the first day the app is used: kept in seconds, so it fits
      st.putNum('rvFirst', now ~/ 1000);
      return;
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
