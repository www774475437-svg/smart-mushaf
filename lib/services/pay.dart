import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'cloud.dart';

/// The subscriptions of «المجلس».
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
  Future<(String?, String?)> checkout({required String sheikhId, required String sheikhName, required String name}) async {
    if (!Cloud.I.signedIn) return (null, 'سجّل الدخول أولًا');
    final j = await _post('checkout', {'sheikh': sheikhId, 'sheikhName': sheikhName, 'name': name, 'email': Cloud.I.email});
    final u = j?['url'];
    if (u is String && u.startsWith('https://')) return (u, null);
    return (null, '${j?['error'] ?? 'تعذّر فتح صفحة الدفع. تأكد من الاتصال ثم أعد المحاولة.'}');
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
      await join(sheikhId: '${c['sheikh']}', via: 'stripe', sub: '${c['id']}');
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
      final d = await _db.collection('users').doc(Cloud.I.uid).get();
      mine = Map<String, dynamic>.from((d.data()?['majlis'] as Map?) ?? const {});
    } catch (_) {}
  }

  /// He joins the sheikh: from now his month runs.
  Future<void> join({required String sheikhId, required String via, String sub = ''}) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    mine = {'sheikh': sheikhId, 'via': via, 'sub': sub, 'at': now, 'until': now + const Duration(days: 30).inMilliseconds, 'state': 'on'};
    try {
      await _db.collection('users').doc(Cloud.I.uid).set({'majlis': mine}, SetOptions(merge: true));
    } catch (_) {}
    notifyListeners();
  }

  bool get subscribed => mine['state'] == 'on' && ((mine['until'] as num?)?.toInt() ?? 0) > DateTime.now().millisecondsSinceEpoch;

  /// Stops the renewal at the end of the month he paid, with the reason he chose.
  Future<bool> cancel(String reason) async {
    final j = await _post('cancel', {'reason': reason});
    final ok = j?['ok'] == true;
    if (ok || mine['via'] == 'kuraimi') {
      mine['state'] = 'cancelled';
      mine['reason'] = reason;
      try {
        await _db.collection('users').doc(Cloud.I.uid).set({'majlis': mine}, SetOptions(merge: true));
        await _db.collection('cancels').add({'uid': Cloud.I.uid, 'reason': reason, 'via': mine['via'], 'at': DateTime.now().millisecondsSinceEpoch});
      } catch (_) {}
      notifyListeners();
      return true;
    }
    return false;
  }

  // ------------------------------------------------------------ Al-Kuraimi receipts

  /// Sends the photo of his receipt (made small) to the supervisors of payments.
  Future<bool> sendReceipt({required Uint8List jpeg, required String sheikhId, required String sheikhName, required String name, String note = ''}) async {
    try {
      await _db.collection('receipts').add({
        'uid': Cloud.I.uid,
        'name': name,
        'email': Cloud.I.email,
        'sheikh': sheikhId,
        'sheikhName': sheikhName,
        'note': note,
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
      await _db.collection('users').doc('${r['uid']}').set({
        'majlis': {'sheikh': r['sheikh'], 'via': 'kuraimi', 'at': now, 'until': now + const Duration(days: 30).inMilliseconds, 'state': 'on'}
      }, SetOptions(merge: true));
    }
  }

  // ------------------------------------------------------------ for the developer

  /// Every Stripe subscription with its payments, from the server (the developer's account only).
  Future<List<Map<String, dynamic>>> all() async {
    final j = await _post('list', {});
    return [for (final x in (j?['subs'] as List? ?? const [])) Map<String, dynamic>.from(x as Map)];
  }
}
