import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState, WidgetsBinding;
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart' show InAppPurchaseAndroidPlatformAddition;
import 'package:shared_preferences/shared_preferences.dart';

import 'cloud.dart';
import 'durar_store.dart';
import 'readers.dart' show DayUse;
import 'settings.dart' show AppSettings;
import 'use_time.dart' show useDay;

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

  /// How many times people came to the app over the span (each phone counts its own openings and sends the count
  /// with its day's numbers), and how many different people opened it in the last thirty days. 0: not known.
  final int visits, month;

  /// Which of [kSupportSpans] they are of.
  final String span;
  const SupportNums({this.people = 0, this.read = 0, this.listen = 0, this.recite = 0, this.day = 0, this.at = 0, this.span = 'y', this.visits = 0, this.month = 0});
  factory SupportNums.from(Map m) {
    int n(String k) => (m[k] as num?)?.toInt() ?? 0;
    final s = '${m['span'] ?? ''}';
    return SupportNums(
        people: n('u'), read: n('rd'), listen: n('ls'), recite: n('ts'), day: n('day'), at: n('at'), visits: n('vs'), month: n('mo'), span: kSupportSpans.contains(s) ? s : (n('day') > 0 ? 'y' : 'all'));
  }
  Map<String, dynamic> get map => {'u': people, 'rd': read, 'ls': listen, 'ts': recite, 'day': day, 'at': at, 'span': span, if (visits > 0) 'vs': visits, if (month > 0) 'mo': month};

  /// The comings are shown only where they are whole: no fewer than the people themselves (the copies of the app
  /// from before the count began send none, so a span they fill would show less than the truth).
  bool get showVisits => visits > 0 && visits >= people;

  /// For the pictures of a test: what each choice would give.
  static Map<String, SupportNums>? peek;

  /// The app's numbers over [span], counted by the server itself from the readers' papers; the developer alone can
  /// ask. Null where any part of them could not be brought: a half is never shown for a whole.
  static Future<SupportNums?> count(String span) async {
    if (peek != null) return peek![span];
    if (!Cloud.I.isDev) return null;
    final today = useDay(), now = DateTime.now().millisecondsSinceEpoch;
    final c = FirebaseFirestore.instance.collection('use');
    try {
      await DayUse.load();
      // the different people of the last thirty days: each is counted once, however often he came
      Future<int> monthOf() async {
        try {
          return (await c.where('l', isGreaterThan: today - 30).count().get()).count ?? 0;
        } catch (_) {
          return 0;
        }
      }

      int v(DayUse? u) => u == null || u.visit < 0 ? 0 : u.visit;
      if (span == 'all') {
        Future<int> total(String k) async => (await c.aggregate(sum(k)).get()).getSum(k)?.round() ?? 0;
        final n = (await c.where('l', isGreaterThan: 0).count().get()).count ?? 0;
        final r = await Future.wait([total('rd'), total('ls'), total('ts')]);
        if (n < 1 || r[0] < 1 || r[1] < 1) return null;
        // the comings of every day that was kept (the count of them began on 2026-12-31)
        await DayUse.of(today);
        final all = DayUse.kept.values.fold<int>(0, (a, u) => a + v(u));
        return SupportNums(people: n, read: r[0], listen: r[1], recite: r[2], at: now, span: span, visits: all, month: await monthOf());
      }
      if (span == 'now' || span == 'y') {
        final d = span == 'now' ? today : today - 1;
        final u = await DayUse.of(d);
        return u == null || u.count < 1 || u.read < 0 || u.listen < 0 || u.recite < 0
            ? null
            : SupportNums(people: u.count, read: u.read, listen: u.listen, recite: u.recite, day: d, at: now, span: span, visits: v(u), month: await monthOf());
      }
      final len = span == 'm' ? 30 : 7;
      if (DayUse.first(today) > today - len + 1) return null;
      var r = 0, l = 0, t = 0, vs = 0;
      for (final u in await Future.wait([for (var i = 0; i < len; i++) DayUse.of(today - i)])) {
        if (u == null || u.read < 0 || u.listen < 0 || u.recite < 0) return null;
        r += u.read;
        l += u.listen;
        t += u.recite;
        vs += v(u);
      }
      // who opened it on any of these days: his last day is among them
      final n = (await c.where('l', isGreaterThan: today - len).count().get()).count ?? 0;
      return n < 1 ? null : SupportNums(people: n, read: r, listen: l, recite: t, day: today, at: now, span: span, visits: vs, month: span == 'm' ? n : await monthOf());
    } catch (_) {
      return null;
    }
  }
}

/// What the numbers of the page may be of, as the developer chooses: today as it goes, yesterday, the last seven days,
/// the last thirty, or all since the counting began.
const List<String> kSupportSpans = ['now', 'y', 'w', 'm', 'all'];

/// The day whose numbers stand until the developer's box writes newer ones: 2026-12-29, as his own page gave them
/// (1,692 readers, 181 hours 33 minutes of reading, 108 hours 17 minutes of listening, 1,526 recitations).
const SupportNums _kFirstNums = SupportNums(people: 1692, read: 181 * 60 + 33, listen: 108 * 60 + 17, recite: 1526, day: 20816);

const String kSupportLine = 'ساهم في نشر تبيان القرآن';

/// The words under the line.
const String kSupportSub = 'تُستخدم مشاركتكم بإذن الله في إعلانات جوجل، ليصل التطبيق إلى أكبر عدد من الناس وينتفعوا به.\nوالدالُّ على الخير كفاعله، وجزاكم الله خيرًا.';

/// The same in a few words, for the card that turns at the head of «تصفح».
const String kSupportShort = 'ليصل إلى أكبر عدد من الناس، والدالُّ على الخير كفاعله.';
const String kSupportBtn = 'ساهم الآن';

/// The words of the page and of its card by their keys in the developer's settings: he changes any of them, and one
/// left empty goes back to the app's own.
const Map<String, String> kSupportWords = {
  'line': kSupportLine,
  'sub': kSupportSub,
  'short': kSupportShort,
  'btn': kSupportBtn,
  's1': 'تساهم بما تيسّر لك',
  's2': 'فنعلن عن التطبيق لمن لا يعرفه',
  's3': 'فينزّله ويقرأ ويستمع ويحفظ، ولك مثل أجره بإذن الله',
  'about': kSupportAbout,
};
const String kSupportAbout = 'كل ما يصلنا يُصرف على نشر التطبيق وتطويره.';

/// The words and pictures of the page, as the developer keeps them in config/support.
class SupportStore extends ChangeNotifier {
  SupportStore._();
  static final SupportStore I = SupportStore._();

  bool on = true;
  Map<String, String> _words = const {};

  /// The words of [k] as he wrote them, or the app's own.
  String raw(String k) => _words[k] ?? kSupportWords[k]!;

  /// The same as the reader sees them: on the iPhone the ads are not called by another company's name.
  String word(String k) => defaultTargetPlatform == TargetPlatform.android ? raw(k) : raw(k).replaceAll('إعلانات جوجل', 'الإعلانات').replaceAll('جوجل', 'الإعلانات');
  SupportNums nums = _kFirstNums;

  /// Which numbers he chose to be shown.
  String span = 'w';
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
    _words = {
      for (final k in kSupportWords.keys)
        if ('${m[k] ?? ''}'.trim().isNotEmpty) k: '${m[k]}'.trim(),
    };
    if (kSupportSpans.contains(m['span'])) span = '${m['span']}';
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

  // The numbers stand in a paper of their own (config/support_now), which the page alone listens to: they change
  // every few minutes, and the words are read by all.
  static DocumentReference<Map<String, dynamic>> get _nowDoc => FirebaseFirestore.instance.collection('config').doc('support_now');
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _numSub;

  void watchNums() {
    if (_numSub != null) return;
    try {
      _numSub = _nowDoc.snapshots().listen((d) {
        if (d.exists) takeNums(d.data() ?? const {});
      }, onError: (_) {});
    } catch (_) {}
  }

  void restNums() {
    _numSub?.cancel();
    _numSub = null;
  }

  @visibleForTesting
  void takeNums(Map<String, dynamic> m) {
    final n = SupportNums.from(m);
    if (n.people < 1 || n.at < nums.at) return;
    nums = n;
    notifyListeners();
  }

  /// Writes [n] for all to see.
  Future<bool> _show(SupportNums n) async {
    try {
      await _nowDoc.set(n.map).timeout(const Duration(seconds: 15));
      nums = n;
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// He chose which numbers are shown: they are counted and shown at once.
  Future<bool> choose(String s, {SupportNums? had}) async {
    final n = had ?? await SupportNums.count(s);
    if (n == null) return false;
    if (!await save({'span': s})) return false;
    span = s;
    return _show(n);
  }

  bool _busyNums = false;

  /// How long the numbers stand before they are counted anew: today's half an hour (the readers' phones themselves
  /// tell of their minutes no oftener), the others an hour. A minute less, so a round of the timer is not missed.
  static int restOf(String span) => (span == 'now' ? 29 : 59) * 60000;

  /// New numbers from the developer's phone, for everyone: one count, and one paper that all read.
  Future<void> freshNums({bool force = false}) async {
    if (!Cloud.I.isDev || _busyNums) return;
    int age() => DateTime.now().millisecondsSinceEpoch - nums.at;
    // known here to be new enough: nothing is asked for
    if (!force && nums.span == span && nums.at > 0 && age() >= 0 && age() < restOf(span)) return;
    _busyNums = true;
    try {
      final r = await Future.wait([_doc.get(), _nowDoc.get()]).timeout(const Duration(seconds: 20));
      take(r[0].data() ?? const {});
      if (r[1].exists) takeNums(r[1].data() ?? const {});
      if (!force && nums.span == span && age() >= 0 && age() < restOf(span)) return;
      final n = await SupportNums.count(span);
      if (n != null) await _show(n);
    } catch (_) {
    } finally {
      _busyNums = false;
    }
  }

  Timer? _keep;

  /// From the start of the app, on the developer's own phone alone.
  void keepNums() {
    if (_keep != null || !Cloud.I.isDev || AppSettings.shots) return;
    _keep = Timer.periodic(const Duration(minutes: 5), (_) {
      if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) freshNums();
    });
    freshNums();
  }
}

/// One support, as it stands in the developer's list.
class Gift {
  final String id, uid, name, os;

  /// What he wrote with it, if he wrote.
  final String note;
  final int dollars, at;

  /// Made in the store's own trial (TestFlight, a tester's account): no money in it.
  final bool trial;
  const Gift({required this.id, this.uid = '', this.name = '', this.note = '', this.os = '', this.dollars = 0, this.at = 0, this.trial = false});
  factory Gift.from(String id, Map m) => Gift(
      id: id,
      uid: '${m['u'] ?? ''}',
      name: '${m['n'] ?? ''}',
      note: '${m['w'] ?? ''}',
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
  String price(int d) => (peek?[d] ?? _goods[d]?.price ?? '\$$d').replaceFirst(RegExp(r'[.,٫]00(?![0-9])'), '');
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

  /// The store's own sheet for [d] dollars. [name]: what the reader chose to be called; [note]: what he wrote with
  /// it; both may be empty.
  Future<void> give(int d, String name, [String note = '']) async {
    final g = _goods[d];
    if (g == null || step == PayStep.busy) return;
    _set(PayStep.busy);
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool('supBegan', true);
      await p.setString('supName', name.trim());
      await p.setString('supNote', note.trim());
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
    final name = (p.getString('supName') ?? '').trim(), note = (p.getString('supNote') ?? '').trim();
    final m = {
      'u': Cloud.I.signedIn ? Cloud.I.uid : '',
      'n': name.length > 40 ? String.fromCharCodes(name.runes.take(36)) : name,
      if (note.isNotEmpty) 'w': note.length > 500 ? String.fromCharCodes(note.runes.take(240)) : note,
      'c': d,
      'o': defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android',
      'at': DateTime.now().millisecondsSinceEpoch,
      't': trial(x),
    };
    await p.setStringList('supDone', [...done.length > 60 ? done.sublist(done.length - 60) : done, id]);
    await p.setStringList('supWait', [...p.getStringList('supWait') ?? const [], jsonEncode({'id': id, 'm': m})]);
    await p.remove('supNote');
    unawaited(_flush());
    return true;
  }

  /// The supports made on this phone that have not reached the developer's list yet.
  static Future<int> waiting() async {
    try {
      return ((await SharedPreferences.getInstance()).getStringList('supWait') ?? const <String>[]).length;
    } catch (_) {
      return 0;
    }
  }

  /// Sends them now; the count of those still waiting after it.
  static Future<int> sendWaiting() async {
    await _flush();
    return waiting();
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
          final doc = FirebaseFirestore.instance.collection('support').doc('${e['id']}');
          try {
            await doc.set(m).timeout(const Duration(seconds: 15));
          } on FirebaseException catch (x) {
            // A support with words written to it was refused whole while the store's rule did not know the words
            // (his own real one, 2026-12-31): the payment itself must never wait on its words. Refused three
            // openings in a row, it goes without them, so that the developer sees who paid and how much.
            final tries = (e['tries'] as num?)?.toInt() ?? 0;
            if (x.code != 'permission-denied' || !m.containsKey('w')) rethrow;
            if (tries < 2) {
              final l = p.getStringList('supWait') ?? const <String>[];
              await p.setStringList('supWait', [for (final y in l) y == s ? jsonEncode({...e, 'tries': tries + 1}) : y]);
              continue;
            }
            await doc.set({...m}..remove('w')).timeout(const Duration(seconds: 15));
          }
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
int get supportToday => useDay();
