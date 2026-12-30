import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart' show InAppPurchaseAndroidPlatformAddition;
import 'package:shared_preferences/shared_preferences.dart';

import 'cloud.dart';
import 'durar_store.dart';
import 'use_time.dart' show arenaDay;

/// «ادعم التطبيق» (asked 2026-12-30): a reader who wishes helps the app's announcements with an amount of his
/// choosing, once, through his phone's own store (Apple's or Google's), the only way either of them allows. It
/// opens nothing and promises nothing: the whole app stays free for everyone.
///
/// The amounts in dollars: those that stand on the page, and those behind «مبلغ آخر». Each one is an article of
/// its own in both stores (tibyan_support_10 is ten dollars), for the stores take no number typed by hand.
const List<int> kSupportMain = [2, 5, 10, 25, 50, 100, 200];
const List<int> kSupportMore = [15, 20, 30, 75, 150, 300, 500, 700];
String supportId(int dollars) => 'tibyan_support_$dollars';
int supportOf(String id) => id.startsWith('tibyan_support_') ? int.tryParse(id.substring(15)) ?? 0 : 0;

/// Where the store can be paid through: the two phones alone.
bool get kSupportHere => !kIsWeb && (defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.android);

/// A picture or a film the developer put under the amounts, with a line of his under it. [asset]: one that came
/// inside the app; [doc]: a picture he added from his box (config/support_<id>); [link]: a film's address.
class SupportPic {
  final String id, cap, asset, link;
  const SupportPic({required this.id, this.cap = '', this.asset = '', this.link = ''});
  factory SupportPic.from(Map m) => SupportPic(id: '${m['id'] ?? ''}', cap: '${m['cap'] ?? ''}', asset: '${m['a'] ?? ''}', link: '${m['link'] ?? ''}');
  Map<String, dynamic> get map => {'id': id, 'cap': cap, if (asset.isNotEmpty) 'a': asset, if (link.isNotEmpty) 'link': link};
  bool get film => link.isNotEmpty;
  SupportPic said(String c) => SupportPic(id: id, cap: c, asset: asset, link: link);
}

/// What the page tells of the app's use: true numbers alone, from the developer's own count. [day] is the day
/// they are of, or 0 when they are of all the days.
class SupportNums {
  final int people, read, listen, recite, day, at;
  const SupportNums({this.people = 0, this.read = 0, this.listen = 0, this.recite = 0, this.day = 0, this.at = 0});
  factory SupportNums.from(Map m) {
    int n(String k) => (m[k] as num?)?.toInt() ?? 0;
    return SupportNums(people: n('u'), read: n('rd'), listen: n('ls'), recite: n('ts'), day: n('day'), at: n('at'));
  }
  Map<String, dynamic> get map => {'u': people, 'rd': read, 'ls': listen, 'ts': recite, 'day': day, 'at': at};
}

/// The day whose numbers stand until the developer's box writes newer ones: 2026-12-29, as his own page gave them
/// (1,692 readers, 181 hours 33 minutes of reading, 108 hours 17 minutes of listening, 1,526 recitations).
const SupportNums _kFirstNums = SupportNums(people: 1692, read: 181 * 60 + 33, listen: 108 * 60 + 17, recite: 1526, day: 20816);

const String kSupportLine = 'ساهم في نشر «تبيان القرآن» عبر الإعلانات.';
const String kSupportAbout =
    'بدعمك نعلن عن التطبيق فيراه من لا يعرفه، فينزّله ويقرأ ويستمع ويسمّع حفظه. وكل دعم يصلنا يُصرف على نشر التطبيق وتطويره.';

/// The words and pictures of the page, as the developer keeps them in config/support.
class SupportStore extends ChangeNotifier {
  SupportStore._();
  static final SupportStore I = SupportStore._();

  bool on = true;
  String line = kSupportLine, about = kSupportAbout;
  SupportNums nums = _kFirstNums;
  List<SupportPic> pics = const [
    SupportPic(id: 'a1', asset: 'assets/support/1.webp', cap: 'أرقام إعلانات التطبيق كما هي: 27 – 30 ديسمبر'),
    SupportPic(id: 'a2', asset: 'assets/support/2.webp', cap: 'كم مرة ظهر الإعلان للناس، وكم منهم ضغطه'),
  ];

  /// Whether the page is to be offered on this phone at all.
  bool get shown => kSupportHere && on;

  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _sub;
  static DocumentReference<Map<String, dynamic>> get _doc => FirebaseFirestore.instance.collection('config').doc('support');

  void watch() {
    if (_sub != null) return;
    try {
      _sub = _doc.snapshots().listen((d) {
        if (d.exists) take(d.data() ?? const {});
      }, onError: (_) {});
    } catch (_) {}
  }

  @visibleForTesting
  void take(Map<String, dynamic> m) {
    on = m['on'] != false;
    final l = '${m['line'] ?? ''}'.trim(), a = '${m['about'] ?? ''}'.trim();
    line = l.isEmpty ? kSupportLine : l;
    about = a.isEmpty ? kSupportAbout : a;
    if (m['nums'] is Map) nums = SupportNums.from(m['nums'] as Map);
    if (m['pics'] is List) pics = [for (final x in m['pics'] as List) if (x is Map) SupportPic.from(x)];
    notifyListeners();
  }

  Future<bool> save(Map<String, dynamic> m) async {
    try {
      await _doc.set(m, SetOptions(merge: true)).timeout(const Duration(seconds: 15));
      return true;
    } catch (_) {
      return false;
    }
  }

  final Map<String, Uint8List> _bytes = {};

  /// The bytes of a picture he added, brought once.
  Future<Uint8List?> bytesOf(SupportPic p) async {
    final had = _bytes[p.id];
    if (had != null) return had;
    try {
      final d = await FirebaseFirestore.instance.collection('config').doc('support_${p.id}').get();
      final b = d.data()?['b'];
      if (b is Blob) return _bytes[p.id] = b.bytes;
    } catch (_) {}
    return null;
  }

  /// A picture from his phone: its bytes in a paper of their own (a paper holds a million letters at most), and its
  /// place in the row.
  Future<bool> addPic(Uint8List jpeg, String cap) async {
    final id = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
    try {
      await FirebaseFirestore.instance.collection('config').doc('support_$id').set({'b': Blob(jpeg)}).timeout(const Duration(seconds: 40));
    } catch (_) {
      return false;
    }
    _bytes[id] = jpeg;
    return save({'pics': [for (final p in pics) p.map, SupportPic(id: id, cap: cap.trim()).map]});
  }

  Future<bool> addFilm(String link, String cap) =>
      save({'pics': [for (final p in pics) p.map, SupportPic(id: DateTime.now().millisecondsSinceEpoch.toRadixString(36), cap: cap.trim(), link: link.trim()).map]});

  Future<bool> setPics(List<SupportPic> l) async {
    final gone = [for (final p in pics) if (p.asset.isEmpty && !p.film && !l.any((x) => x.id == p.id)) p.id];
    final ok = await save({'pics': [for (final p in l) p.map]});
    if (ok) {
      for (final id in gone) {
        FirebaseFirestore.instance.collection('config').doc('support_$id').delete().catchError((_) {});
      }
    }
    return ok;
  }

  /// The numbers of the page, counted by the server itself from the readers' papers; written from the developer's
  /// phone when he opens his box, not more than once in six hours.
  Future<void> freshNums({bool force = false}) async {
    if (!Cloud.I.isDev) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (!force && now - nums.at < 6 * 3600000) return;
    try {
      final c = FirebaseFirestore.instance.collection('use').where('l', isGreaterThan: 0);
      final n = (await c.count().get()).count ?? 0;
      Future<int> total(String k) async => (await FirebaseFirestore.instance.collection('use').aggregate(sum(k)).get()).getSum(k)?.round() ?? 0;
      final r = await Future.wait([total('rd'), total('ls'), total('ts')]);
      // a count that came back empty never takes the place of a true one
      if (n < 1 || r[0] < 1 || r[1] < 1) return;
      await save({'nums': SupportNums(people: n, read: r[0], listen: r[1], recite: r[2], at: now).map});
    } catch (_) {}
  }
}

/// One support, as it stands in the developer's list.
class Gift {
  final String id, uid, name, os;
  final int dollars, at;

  /// Made in the store's own trial (TestFlight, a tester's account): no money in it.
  final bool trial;
  const Gift({required this.id, this.uid = '', this.name = '', this.os = '', this.dollars = 0, this.at = 0, this.trial = false});
  factory Gift.from(String id, Map m) => Gift(
      id: id,
      uid: '${m['u'] ?? ''}',
      name: '${m['n'] ?? ''}',
      os: '${m['o'] ?? ''}',
      dollars: (m['c'] as num?)?.toInt() ?? 0,
      at: (m['at'] as num?)?.toInt() ?? 0,
      trial: m['t'] == true);

  static List<Gift>? peek;

  /// All of them, the newest first; the developer alone may read them.
  static Future<List<Gift>> all() async {
    if (peek != null) return peek!;
    final q = await FirebaseFirestore.instance.collection('support').orderBy('at', descending: true).limit(1000).get();
    return [for (final d in q.docs) Gift.from(d.id, d.data())];
  }
}

enum PayStep { idle, busy, done, off, failed, waiting }

/// The payment itself. The store shows its own sheet, takes the money and says what came of it; nothing of a card
/// ever passes through the app.
class SupportPay extends ChangeNotifier {
  SupportPay._();
  static final SupportPay I = SupportPay._();

  /// For the pictures of a test: dollars and the price as the store would write it.
  static Map<int, String>? peek;

  final Map<int, ProductDetails> _goods = {};
  StreamSubscription<List<PurchaseDetails>>? _sub;
  bool loading = false, closed = false;
  PayStep step = PayStep.idle;

  bool _mended = false;

  /// The dollars of the support that has just been made.
  int made = 0;

  bool has(int d) => peek?.containsKey(d) ?? _goods.containsKey(d);

  /// The price as the reader's own store writes it, in his own money.
  String price(int d) => peek?[d] ?? _goods[d]?.price ?? '\$$d';
  bool get ready => peek != null || _goods.isNotEmpty;

  /// At the opening of the app: only for one who began a support that was not finished (the phone was shut, the bank
  /// asked for a proof), so that it is finished and written, and never taken twice.
  static Future<void> resume() async {
    if (!kSupportHere) return;
    try {
      final p = await SharedPreferences.getInstance();
      if (p.getBool('supBegan') == true) {
        I._listen();
        if (defaultTargetPlatform == TargetPlatform.android) await InAppPurchase.instance.restorePurchases();
      }
      await _flush();
    } catch (_) {}
  }

  void _listen() {
    _sub ??= InAppPurchase.instance.purchaseStream.listen(_came, onError: (_) {
      if (step == PayStep.busy) _set(PayStep.failed);
    });
  }

  Future<void> load() async {
    if (peek != null || loading || _goods.isNotEmpty || !kSupportHere) return;
    loading = true;
    closed = false;
    notifyListeners();
    try {
      _listen();
      if (await InAppPurchase.instance.isAvailable()) {
        final r = await InAppPurchase.instance.queryProductDetails({for (final d in kSupportMain) supportId(d), for (final d in kSupportMore) supportId(d)}).timeout(const Duration(seconds: 25));
        for (final g in r.productDetails) {
          final d = supportOf(g.id);
          if (d > 0) _goods[d] = g;
        }
      }
    } catch (_) {}
    loading = false;
    closed = _goods.isEmpty;
    notifyListeners();
  }

  void _set(PayStep s) {
    step = s;
    notifyListeners();
  }

  void rest() {
    if (step != PayStep.busy) _set(PayStep.idle);
  }

  /// The store's own sheet for [d] dollars. [name]: what the reader chose to be called, or nothing.
  Future<void> give(int d, String name) async {
    final g = _goods[d];
    if (g == null || step == PayStep.busy) return;
    _set(PayStep.busy);
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool('supBegan', true);
      await p.setString('supName', name.trim());
      final ok = await InAppPurchase.instance.buyConsumable(purchaseParam: PurchaseParam(productDetails: g));
      // «false»: the sheet did not come up
      if (!ok && step == PayStep.busy) _set(PayStep.failed);
    } catch (_) {
      if (step == PayStep.busy) _set(PayStep.failed);
    }
  }

  /// The store's word on it.
  Future<void> _came(List<PurchaseDetails> l) async {
    for (final x in l) {
      final d = supportOf(x.productID);
      if (d <= 0) continue;
      switch (x.status) {
        case PurchaseStatus.pending:
          // a parent's leave, or a payment that is finished later in a shop
          _set(PayStep.waiting);
          continue;
        case PurchaseStatus.canceled:
          _set(PayStep.idle);
        case PurchaseStatus.error:
          _set(PayStep.failed);
          // an earlier one of the same amount that was paid and not finished stops the next: it is finished first
          if (defaultTargetPlatform == TargetPlatform.android && !_mended) {
            _mended = true;
            unawaited(InAppPurchase.instance.restorePurchases().catchError((_) {}));
          }
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          final fresh = await _write(x, d);
          if (fresh) {
            made = d;
            _set(PayStep.done);
          }
      }
      // one found from before: Google holds it as his until it is used up, and would refuse a second of the same amount
      if (x.status == PurchaseStatus.restored && defaultTargetPlatform == TargetPlatform.android) {
        try {
          await InAppPurchase.instance.getPlatformAddition<InAppPurchaseAndroidPlatformAddition>().consumePurchase(x);
        } catch (_) {}
        continue;
      }
      if (x.pendingCompletePurchase) {
        try {
          await InAppPurchase.instance.completePurchase(x);
        } catch (_) {}
      }
      try {
        (await SharedPreferences.getInstance()).setBool('supBegan', false);
      } catch (_) {}
    }
  }

  /// Whether the money of this one is the store's trial money.
  static bool trial(PurchaseDetails x) {
    try {
      final s = x.verificationData.serverVerificationData;
      final parts = s.split('.');
      if (parts.length == 3) {
        final m = jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(parts[1])))) as Map;
        final e = '${m['environment'] ?? ''}';
        return e.isNotEmpty && e != 'Production';
      }
      // Google gives a tester's order no number
      final m = jsonDecode(x.verificationData.localVerificationData);
      if (m is Map) return '${m['orderId'] ?? ''}'.isEmpty;
    } catch (_) {}
    return false;
  }

  /// Written on the phone first, then sent; what could not be sent goes at the next opening. True for one that was
  /// not written before.
  Future<bool> _write(PurchaseDetails x, int d) async {
    final p = await SharedPreferences.getInstance();
    final raw = (x.purchaseID ?? '').isNotEmpty ? x.purchaseID! : '${x.productID}${x.transactionDate ?? ''}';
    final id = mark(raw);
    final done = p.getStringList('supDone') ?? const [];
    if (done.contains(id)) return false;
    final name = (p.getString('supName') ?? '').trim();
    final m = {
      'u': Cloud.I.signedIn ? Cloud.I.uid : '',
      'n': name.length > 40 ? String.fromCharCodes(name.runes.take(36)) : name,
      'c': d,
      'o': defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android',
      'at': DateTime.now().millisecondsSinceEpoch,
      't': trial(x),
    };
    await p.setStringList('supDone', [...done.length > 60 ? done.sublist(done.length - 60) : done, id]);
    await p.setStringList('supWait', [...p.getStringList('supWait') ?? const [], jsonEncode({'id': id, 'm': m})]);
    unawaited(_flush());
    return true;
  }

  static bool _sending = false;
  static Future<void> _flush() async {
    if (_sending) return;
    _sending = true;
    try {
      final p = await SharedPreferences.getInstance();
      final wait = p.getStringList('supWait') ?? const <String>[];
      if (wait.isEmpty || !await Cloud.core()) return;
      for (final s in wait) {
        try {
          final e = jsonDecode(s) as Map;
          final m = Map<String, dynamic>.from(e['m'] as Map);
          // his account may have changed since: a name is written only by its owner
          if (m['u'] != '' && m['u'] != (Cloud.I.signedIn ? Cloud.I.uid : '')) m['u'] = '';
          await FirebaseFirestore.instance.collection('support').doc('${e['id']}').set(m).timeout(const Duration(seconds: 15));
          await p.setStringList('supWait', [for (final x in p.getStringList('supWait') ?? const <String>[]) if (x != s) x]);
        } catch (_) {
          // one that did not go does not stop the others; it is tried again at the next opening
        }
      }
    } catch (_) {
    } finally {
      _sending = false;
    }
  }

  /// A name for the paper made from the store's own number of the payment: the same payment is never written twice,
  /// and the number itself is not kept.
  static String mark(String raw) {
    var a = 0x811c9dc5, b = 0x1b873593;
    for (final c in raw.codeUnits) {
      a = ((a ^ c) * 0x01000193) & 0xffffffff;
      b = ((b + c) * 0x85ebca6b ^ (b >> 13)) & 0xffffffff;
    }
    return 's${a.toRadixString(36).padLeft(7, '0')}${b.toRadixString(36).padLeft(7, '0')}${min(raw.length, 999)}';
  }

  /// The name offered in the field: his own as he is known in the app, or the one he wrote the last time.
  static Future<String> lastName() async {
    if (Cloud.I.signedIn && DurarStore.I.shownName.trim().isNotEmpty) return DurarStore.I.shownName.trim();
    return (await SharedPreferences.getInstance()).getString('supName') ?? '';
  }
}

/// The day [d] of the count of days as 29/12/2026.
String supportDay(int d) {
  final t = DateTime.fromMillisecondsSinceEpoch(d * 86400000, isUtc: true);
  return '${t.day}/${t.month}/${t.year}';
}

/// Today in the same count, for the developer's own list.
int get supportToday => arenaDay();
