import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'cloud.dart';
import 'majlis_cloud.dart';
import 'pay.dart';

/// The months of support a reader may choose above the plain subscription, in cents; the developer
/// may set others from his box.
const List<int> kSupportTiers = [1099, 2099, 4999, 9999];

/// The mark a supporter carries beside his name, by what he pays a month (in cents):
/// 0 none, 1 silver, 2 gold, 3 diamond, 4 legendary.
int supportLevel(int cents) => cents >= 9900 ? 4 : (cents >= 4900 ? 3 : (cents >= 2000 ? 2 : (cents >= 1000 ? 1 : 0)));

const List<String> kSupportNames = ['', 'الفضية', 'الذهبية', 'الماسية', 'الأسطورية'];

/// Dollars written plainly: $6, $5.99.
// the unseen left-to-right mark keeps the sign before its number when the price comes after Arabic words
String money(int cents) => '\u200E\$${(cents / 100).toStringAsFixed(cents % 100 == 0 ? 0 : 2)}';

/// What reaches the sheikh of one month's payment, and what is taken on the way; shown to him as it is.
class Cut {
  final int paid, stripe, tax, app;
  const Cut(this.paid, this.stripe, this.tax, this.app);
  int get net => paid - stripe - tax - app;

  /// [card]: paid by card through Stripe, which keeps 2.9% and 30 cents of each payment (cards from
  /// outside the United States cost 1.5% more); a transfer to Al-Kuraimi carries no such fee.
  factory Cut.of(int cents, {required bool card, required double taxPct, required double appPct}) =>
      Cut(cents, card ? (cents * 0.029).round() + 30 : 0, (cents * taxPct / 100).round(), (cents * appPct / 100).round());

  Cut operator +(Cut o) => Cut(paid + o.paid, stripe + o.stripe, tax + o.tax, app + o.app);
}

/// Who supports the sheikhs, and how much a month: for the marks beside the names in «درر»,
/// on a person's page and in «المقرأة».
///
/// The card payments are known to the app's site alone (it asks Stripe), so no one can give himself
/// a mark; the transfers to Al-Kuraimi are written by the developer when a receipt is accepted.
class Supporters extends ChangeNotifier {
  Supporters._();
  static final Supporters I = Supporters._();

  Map<String, int> _card = {};
  DateTime _at = DateTime(2000);
  bool _busy = false, _bound = false;

  /// What [uid] pays a month now, in cents (0: nothing, or nothing known).
  int centsOf(String uid) {
    if (uid.isEmpty) return 0;
    ensure();
    var c = _card[uid] ?? 0;
    final k = MajlisCloud.I.sup[uid];
    if (k != null && ((k['u'] as num?)?.toInt() ?? 0) > DateTime.now().millisecondsSinceEpoch) {
      final x = (k['c'] as num?)?.toInt() ?? 0;
      if (x > c) c = x;
    }
    // his own month shows at once, before the lists are brought again
    if (uid == Cloud.I.uid) {
      final x = Pay.I.myCents;
      if (x > c) c = x;
    }
    return c;
  }

  int levelOf(String uid) => supportLevel(centsOf(uid));

  /// Brings the list again when it is older than ten minutes; never more often.
  void ensure() {
    if (!_bound) {
      _bound = true;
      MajlisCloud.I.addListener(notifyListeners);
      Pay.I.addListener(notifyListeners);
      MajlisCloud.I.start();
    }
    if (_busy || DateTime.now().difference(_at).inMinutes < 10) return;
    _load();
  }

  Future<void> _load() async {
    _busy = true;
    _at = DateTime.now();
    try {
      final r = await http.get(Uri.parse('https://tibyanalquran.com/pay/tiers')).timeout(const Duration(seconds: 20));
      if (r.statusCode == 200) {
        final j = jsonDecode(utf8.decode(r.bodyBytes));
        if (j is Map && j['t'] is Map) {
          _card = {for (final e in (j['t'] as Map).entries) '${e.key}': (e.value as num).toInt()};
          notifyListeners();
        }
      }
    } catch (_) {}
    _busy = false;
  }
}
