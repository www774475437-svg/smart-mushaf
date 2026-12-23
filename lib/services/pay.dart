import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'cloud.dart';
import 'majlis_cloud.dart';

/// The subscriptions of «المقرأة».
///
/// By card, Apple Pay or Google Pay: Stripe's own payment page, opened from the app's site
/// (tibyanalquran.com/pay), which keeps the secret key; the subscription carries the reader's account and
/// the sheikh, and renews every month until he cancels.
/// By Al-Kuraimi: he sends the photo of his receipt; the supervisors of payments accept it, and the month
/// is counted from then.
///
/// Either way the days are counted from the moment he joins the sheikh, never before.
class Pay extends ChangeNotifier {
  Pay._();
  static final Pay I = Pay._();

  static const _base = 'https://tibyanalquran.com/pay/';

  FirebaseFirestore get _db => FirebaseFirestore.instance;

  /// His subscription as the server knows it (Stripe), or null.
  Map<String, dynamic>? card;

  /// His own record in the Majlis: {sheikh, via, at, until, state}.
  Map<String, dynamic> mine = {};

  DocumentReference<Map<String, dynamic>> _state(String uid) => _db.collection('users').doc(uid).collection('majlis').doc('state');

  Future<Map<String, String>> _auth() async {
    final t = await FirebaseAuth.instance.currentUser?.getIdToken();
    return {'content-type': 'application/json', if (t != null) 'authorization': 'Bearer $t'};
  }

  Future<Map<String, dynamic>?> _post(String path, Map<String, dynamic> body) async {
    try {
      final r = await http.post(Uri.parse('$_base$path'), headers: await _auth(), body: jsonEncode(body)).timeout(const Duration(seconds: 30));
      final j = jsonDecode(utf8.decode(r.bodyBytes));
      return j is Map<String, dynamic> ? j : null;
    } catch (_) {
      return null;
    }
  }

  /// The address of Stripe's payment page for a month with this sheikh, or an error to show.
  /// [amount]: the month he chose, in cents (the plain subscription, or one of the months of support).
  Future<(String?, String?)> checkout({required String sheikhId, required String sheikhName, required String name, int amount = 0}) async {
    if (!Cloud.I.signedIn) return (null, 'سجّل الدخول أولًا');
    final j = await _post('checkout', {'sheikh': sheikhId, 'sheikhName': sheikhName, 'name': name, 'email': Cloud.I.email, if (amount > 0) 'amount': amount});
    final u = j?['url'];
    if (u is String && u.startsWith('https://')) return (u, null);
    return (null, '${j?['error'] ?? 'تعذّر فتح صفحة الدفع. تأكد من الاتصال ثم أعد المحاولة.'}');
  }

  // ------------------------------------------------------------ booking: the card is kept, nothing is charged

  /// The address of Stripe's page that keeps his card for a booking («setup»: nothing is charged), or an
  /// error to show. The month is charged only when the sheikh starts with him ([start]).
  /// [kind]: 's' alone with the sheikh, 'g' a seat in his circle.
  Future<(String?, String?)> hold({required String sheikhId, required String sheikhName, required String name, required String kind, int amount = 0}) async {
    if (!Cloud.I.signedIn) return (null, 'سجّل الدخول أولًا');
    final j = await _post('book', {'sheikh': sheikhId, 'sheikhName': sheikhName, 'name': name, 'kind': kind, 'email': Cloud.I.email, if (amount > 0) 'amount': amount});
    final u = j?['url'];
    if (u is String && u.startsWith('https://')) return (u, null);
    return (null, _say(j?['error'], 'تعذّر فتح صفحة البطاقة. تأكد من الاتصال ثم أعد المحاولة.'));
  }

  /// The server answers the booking calls with short words; this is what each says to the reader.
  static String _say(Object? code, String other) => switch ('${code ?? ''}') {
        'closed' => 'الحجز يُفتح قريبًا بإذن الله',
        'nocard' => 'الطالب لم يحفظ بطاقته بعد، فلا يبدأ اشتراكه حتى يحفظها',
        'other' => 'بطاقة الطالب محفوظة لحجز عند شيخ آخر، فليُعد الحجز عندك',
        'amount' => 'مبلغ الحجز غير معروف، فليُعد الطالب الحجز',
        'card' => 'لم تُقبل بطاقة الطالب، فليحدّثها ثم أعد المحاولة',
        'no' => 'هذا للشيخ صاحب الصفحة وحده',
        'fail' || '?' || '' => other,
        final x => x,
      };

  /// What is kept for him at Stripe: {card: bool, last4, sheikh, kind, amount}; null when it could not be asked.
  Future<Map<String, dynamic>?> held() async {
    if (!Cloud.I.signedIn) return null;
    return _post('hold', {});
  }

  /// The sheikh (or the developer) starts with a student who kept a card: only now his month is charged,
  /// and it renews every month until he cancels. Null when it worked, else what to show.
  Future<String?> start({required String sheikhId, required String uid}) async {
    final j = await _post('start', {'sheikh': sheikhId, 'uid': uid});
    if (j?['ok'] == true) return null;
    return _say(j?['error'], 'تعذّر بدء الاشتراك الآن، تأكد من الاتصال ثم أعد المحاولة');
  }

  /// The sheikh (or the developer) ends with a student who pays by card: his subscription is not
  /// renewed after the month he already paid. Null when it worked.
  Future<String?> end({required String sheikhId, required String uid}) async {
    final j = await _post('end', {'sheikh': sheikhId, 'uid': uid});
    if (j?['ok'] == true) return null;
    return _say(j?['error'], 'تعذّر إيقاف تجديد اشتراك الطالب الآن، تأكد من الاتصال ثم أعد المحاولة');
  }

  /// Days given back to a student who pays by card, for a lesson the sheikh missed: his next charge moves by them.
  Future<String?> extra({required String sheikhId, required String uid, required int days}) async {
    final j = await _post('extra', {'sheikh': sheikhId, 'uid': uid, 'days': days});
    if (j?['ok'] == true) return null;
    return _say(j?['error'], 'تعذّرت إضافة الأيام الآن، تأكد من الاتصال ثم أعد المحاولة');
  }

  /// The days the sheikh gave back in all, for one who does not pay by card: what is new of them is added here.
  Future<void> addDays(int total) async {
    if (total <= 0 || !Cloud.I.signedIn) return;
    if (mine.isEmpty) await loadMine();
    final had = (mine['extra'] as num?)?.toInt() ?? 0;
    if (total <= had || mine['via'] == 'stripe' || mine['until'] == null) return;
    mine['until'] = (mine['until'] as num).toInt() + (total - had) * 86400000;
    mine['extra'] = total;
    try {
      await _state(Cloud.I.uid).set(mine);
    } catch (_) {}
    notifyListeners();
  }

  /// He withdrew his booking before it started: his card is let go at Stripe.
  Future<void> unhold() async {
    if (!Cloud.I.signedIn) return;
    await _post('unhold', {});
  }

  /// Asks the server what Stripe says of his subscription, and keeps it.
  Future<Map<String, dynamic>?> refresh() async {
    if (!Cloud.I.signedIn) return null;
    final j = await _post('status', {});
    card = (j?['sub'] as Map?)?.cast<String, dynamic>();
    await loadMine();
    // a payment Stripe confirmed and not yet counted here: he joins the sheikh now, and his days start now
    final c = card;
    if (c != null && c['active'] == true && (mine['via'] != 'stripe' || mine['sub'] != c['id'])) {
      await join(sheikhId: '${c['sheikh']}', via: 'stripe', sub: '${c['id']}', amount: (c['amount'] as num?)?.toInt() ?? 0);
    }
    // a renewed month, or days given back by the sheikh: Stripe's own end is the one that counts
    final end = ((c?['end'] as num?)?.toInt() ?? 0) * 1000;
    if (c != null && c['active'] == true && mine['sub'] == c['id'] && end > ((mine['until'] as num?)?.toInt() ?? 0)) {
      mine['until'] = end;
      try {
        await _state(Cloud.I.uid).set(mine);
      } catch (_) {}
    }
    notifyListeners();
    return card;
  }

  bool _asked = false;

  /// Once a session: what Stripe and his record say, for «اشتراكي».
  void ensure() {
    if (_asked || !Cloud.I.signedIn) return;
    _asked = true;
    refresh();
  }

  Future<void> loadMine() async {
    if (!Cloud.I.signedIn) return;
    try {
      final d = await _state(Cloud.I.uid).get();
      mine = Map<String, dynamic>.from(d.data() ?? const {});
    } catch (_) {}
  }

  /// He joins the sheikh: from now his month runs.
  /// [days]: the days an invitation gives (a paid month is thirty).
  Future<void> join({required String sheikhId, required String via, String sub = '', int amount = 0, int days = 30}) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    mine = {'sheikh': sheikhId, 'via': via, 'sub': sub, 'at': now, 'until': now + Duration(days: days.clamp(1, 3660)).inMilliseconds, 'state': 'on', if (amount > 0) 'amt': amount};
    try {
      await _state(Cloud.I.uid).set(mine);
    } catch (_) {}
    notifyListeners();
  }

  bool get subscribed => mine['state'] == 'on' && ((mine['until'] as num?)?.toInt() ?? 0) > DateTime.now().millisecondsSinceEpoch;

  /// What he pays a month now, in cents: as Stripe says, or as his accepted receipt says.
  int get myCents {
    final c = card;
    if (c != null && c['active'] == true) {
      final a = (c['amount'] as num?)?.toInt() ?? 0;
      if (a > 0) return a;
    }
    final until = (mine['until'] as num?)?.toInt() ?? 0;
    if (until > DateTime.now().millisecondsSinceEpoch && mine['state'] != null) return (mine['amt'] as num?)?.toInt() ?? 0;
    return 0;
  }

  /// Stops the renewal at the end of the month he paid, with the reason he chose.
  Future<bool> cancel(String reason) async {
    final j = await _post('cancel', {'reason': reason});
    final ok = j?['ok'] == true;
    if (ok || mine['via'] == 'kuraimi' || mine['via'] == 'invite') {
      mine['state'] = 'cancelled';
      mine['reason'] = reason;
      try {
        await _state(Cloud.I.uid).set(mine);
        await _db.collection('cancels').add({'uid': Cloud.I.uid, 'reason': reason, 'via': mine['via'], 'at': DateTime.now().millisecondsSinceEpoch});
      } catch (_) {}
      notifyListeners();
      return true;
    }
    return false;
  }

  // ------------------------------------------------------------ Al-Kuraimi receipts

  /// Sends the photo of his receipt (made small) to the supervisors of payments.
  Future<bool> sendReceipt({required Uint8List jpeg, required String sheikhId, required String sheikhName, required String name, String note = '', int amount = 0}) async {
    try {
      await _db.collection('receipts').add({
        'uid': Cloud.I.uid,
        'name': name,
        'email': Cloud.I.email,
        'sheikh': sheikhId,
        'sheikhName': sheikhName,
        'note': note,
        if (amount > 0) 'amt': amount,
        'img': base64Encode(jpeg),
        'at': DateTime.now().millisecondsSinceEpoch,
        'state': 'new',
      });
      return true;
    } catch (_) {
      return false;
    }
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> receipts() => _db.collection('receipts').orderBy('at', descending: true).limit(100).snapshots();

  /// A supervisor accepts a receipt: the reader joins the sheikh, and his month starts now.
  Future<void> accept(String id, Map<String, dynamic> r, bool ok) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await _db.collection('receipts').doc(id).set({'state': ok ? 'ok' : 'no', 'by': Cloud.I.uid, 'done': now}, SetOptions(merge: true));
    if (ok) {
      final until = now + const Duration(days: 30).inMilliseconds;
      final amt = (r['amt'] as num?)?.toInt() ?? 0;
      await _state('${r['uid']}').set({'sheikh': r['sheikh'], 'via': 'kuraimi', 'at': now, 'until': until, 'state': 'on', if (amt > 0) 'amt': amt});
      // his month among the sheikh's subscribers, and his mark if he supports
      await MajlisCloud.I.setSupporter('${r['uid']}', {'c': amt > 0 ? amt : MajlisCloud.I.priceCents, 'u': until, 's': '${r['sheikh'] ?? ''}', 'n': '${r['name'] ?? ''}'});
    }
  }

  /// For a sheikh: who is subscribed to him by card and what each pays a month, as the server
  /// (Stripe) says. Null when it could not be asked.
  Future<List<Map<String, dynamic>>?> sheikhSubs(String sheikhId) async {
    final j = await _post('sheikh', {'sheikh': sheikhId});
    final l = j?['subs'];
    if (l is! List) return null;
    return [for (final x in l) Map<String, dynamic>.from(x as Map)];
  }

  // ------------------------------------------------------------ for the developer

  /// Every Stripe subscription with its payments, from the server (the developer's account only).
  Future<List<Map<String, dynamic>>> all() async {
    final j = await _post('list', {});
    return [for (final x in (j?['subs'] as List? ?? const [])) Map<String, dynamic>.from(x as Map)];
  }
}
