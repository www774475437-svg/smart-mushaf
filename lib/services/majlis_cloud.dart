import 'dart:async';
import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import 'cloud.dart';
import 'supporters.dart';
import 'durar_store.dart';
import 'majlis_store.dart';

/// One sheikh (or teacher) of «المقرأة», as the developer added him and as he keeps his own page.
class Sheikh {
  final String id;
  final Map<String, dynamic> d;
  const Sheikh(this.id, this.d);

  String _s(String k) => '${d[k] ?? ''}';
  int _i(String k, [int def = 0]) => (d[k] as num?)?.toInt() ?? def;

  String get name => _s('name');
  String get email => _s('email').toLowerCase();
  int get branch => _i('branch');
  bool get women => branch == 1;
  String get bio => _s('bio');
  String get ijaza => _s('ijaza');
  String get riwaya => _s('riwaya');
  String get icon => _s('icon').isEmpty ? 'mosque' : _s('icon');
  List<String> get times => List<String>.from(d['times'] as List? ?? const []);

  /// How many students he takes at most, and how many are with him now.
  int get cap => _i('cap', 30);
  int get used => _i('used');

  /// How many must book before the circle begins (0: none asked), and when they meet before it.
  int get min => _i('min').clamp(0, cap);
  String get meet => _s('meet').trim();
  int get left => (cap - used).clamp(0, cap);
  bool get full => left <= 0;
  int get grads => _i('grads');

  /// Whether he also takes students one by one, and the weekly times he offers for it (a line each).
  /// The circle («جماعي») is always there, with its seats ([cap]) and its times ([times]).
  bool get solo => d['solo'] == true && slots.isNotEmpty;

  /// The free days he gives a new student to see how it goes (0: none).
  int get trial => _i('trial').clamp(0, 7);
  List<String> get slots => [
        for (final x in (d['slots'] as List? ?? const []))
          if ('$x'.trim().isNotEmpty) '$x'.trim()
      ];

  /// Shown to the readers only once the developer opens it.
  bool get shown => d['shown'] == true;
  int get order => _i('order', 999);

  /// His number in the app (the one on his own «مقرأة الحفاظ» page), when the page was tied to him by
  /// it, and the invitation code still waiting to be used.
  String get number => _s('num');
  String get inv => _s('inv');

  /// An example shown so the page can be seen full before the sheikhs join: nothing is kept for it.
  bool get demo => id.startsWith('demo');

  bool get mine =>
      !demo &&
      Cloud.I.signedIn &&
      (((Cloud.I.user?.email ?? '').toLowerCase() == email && email.isNotEmpty) || (number.isNotEmpty && number == MajlisStore.I.myNumber));
}

/// The examples: how a sheikh's card and page look. They are told apart by their words («مثال للعرض»),
/// and no one can subscribe to them, follow them or rate them.
const List<Sheikh> kDemoSheikhs = [
  Sheikh('demo1', {
    'name': 'الشيخ ياسر السدي',
    'branch': 0,
    'bio': 'مثال للعرض فقط: هكذا تظهر صفحة الشيخ ونبذته ومواعيد حلقته حين ينضمّ إلى المقرأة.',
    'icon': 'mosque',
    'cap': 30,
    'used': 0,
    'shown': true,
    'order': 9001,
  }),
  Sheikh('demo2', {
    'name': 'الشيخ عبد الله المقرئ',
    'branch': 0,
    'bio': 'مثال للعرض فقط: مقرئ يُقرئ القرآن ويصحّح التلاوة، ويتابع طلابه واحدًا واحدًا.',
    'ijaza': 'مثال: مجاز بالسند المتصل',
    'riwaya': 'حفص عن عاصم',
    'times': ['السبت والاثنين بعد العشاء', 'الأربعاء بعد الفجر'],
    'icon': 'mosque',
    'cap': 30,
    'used': 12,
    'grads': 4,
    'shown': true,
    'order': 9002,
  }),
  Sheikh('demo3', {
    'name': 'المعلّمة أم عبد الرحمن',
    'branch': 1,
    'bio': 'مثال للعرض فقط: هكذا تظهر صفحة المعلّمة ونبذتها ومواعيد حلقتها حين تنضمّ إلى المقرأة.',
    'ijaza': 'مثال: مجازة بالسند المتصل',
    'riwaya': 'حفص عن عاصم',
    'times': ['الأحد والثلاثاء بعد العصر'],
    'icon': 'mosque',
    'cap': 25,
    'used': 7,
    'shown': true,
    'order': 9003,
  }),
];

/// A student's booking at a sheikh: alone with him at a time he chose («فردي»), or a seat in his circle
/// («جماعي»). It waits until the sheikh starts with him; nothing is taken from his card before that.
class Booking {
  final String uid;
  final Map<String, dynamic> d;
  const Booking(this.uid, this.d);
  String _s(String k) => '${d[k] ?? ''}';
  int _i(String k) => (d[k] as num?)?.toInt() ?? 0;

  String get name => _s('name');
  bool get solo => d['kind'] == 's';
  String get slot => _s('slot');
  String get key => _s('key');

  /// 'stripe' a card kept at Stripe, 'invite' an invitation code, 'kuraimi' a receipt.
  String get via => _s('via');
  int get amt => _i('amt');
  int get at => _i('at');
  int get startAt => _i('startAt');

  /// 'wait' until the sheikh starts with him, 'on' once he has, 'ended' when the sheikh closes it.
  String get state => _s('state').isEmpty ? 'wait' : _s('state');
  bool get waiting => state == 'wait';
  bool get on => state == 'on';

  /// A free trial: its days count from when the sheikh starts, and nothing is charged.
  bool get trial => via == 'trial';
  int get trialDays => _i('days').clamp(1, 7);
  int get trialEnd => startAt + trialDays * 86400000;
  bool get trialOver => trial && on && startAt > 0 && DateTime.now().millisecondsSinceEpoch > trialEnd;
}

/// A post on a sheikh's page: a word, a benefit, a recitation's link.
class SheikhPost {
  final String id;
  final Map<String, dynamic> d;
  const SheikhPost(this.id, this.d);
  String get text => '${d['x'] ?? ''}';
  String get link => '${d['u'] ?? ''}';
  int get at => (d['at'] as num?)?.toInt() ?? 0;
}

/// «المقرأة» between the phones: the sheikhs and their pages, who follows them, the posts and their
/// likes, the stars, the waiting list, and the developer's switches. Kept in the app's Firebase,
/// beside the accounts of «درر» (the same account signs in to both).
class MajlisCloud extends ChangeNotifier {
  MajlisCloud._();
  static final MajlisCloud I = MajlisCloud._();

  FirebaseFirestore get _db => FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _sh => _db.collection('msheikhs');

  List<Sheikh> sheikhs = [];
  bool loaded = false;

  /// Whether a reader may subscribe now (the developer opens it when the sheikhs are ready).
  bool open = false;

  /// The developer hid the subscription and its prices from everyone but himself.
  bool hidePay = false;

  /// Whether this reader sees the subscription and its prices, and whether he may book now
  /// (the developer always may, to try it before it opens).
  bool get showPay => !hidePay || Cloud.I.isDev;
  bool get canBook => (open && !hidePay) || Cloud.I.isDev;

  /// Whether everyone sees the example sheikhs (the developer always sees them).
  bool demoAll = false;

  /// The seats of all the sheikhs together, so the circles grow step by step.
  int seatsCap = 0;

  /// The month's price in dollars, and the Al-Kuraimi account to pay to (empty: «قريبًا»), both set by
  /// the developer from his box.
  /// In cents, so a price like 5.99 is kept whole.
  int priceCents = 600;
  String get priceText => money(priceCents);
  String kuraimi = '';

  /// The month alone with the sheikh («فردي»), in cents; zero until the developer sets it: then it is
  /// the same as the circle's month.
  int soloCents = 0;
  int get soloPrice => soloCents > 0 ? soloCents : priceCents;

  /// The months of support offered above the plain subscription, in cents.
  List<int> tiers = kSupportTiers;

  /// What is set aside of every payment before the rest reaches the sheikh, in hundredths: for
  /// tax, and for running the app. Shown to the sheikh as they are.
  double taxPct = 6, appPct = 0;

  /// The supporters who paid by Al-Kuraimi: uid → {c: cents a month, u: until, s: sheikh, n: name}.
  Map<String, Map<String, dynamic>> sup = {};
  StreamSubscription? _a, _b;

  Future<void> start() async {
    if (_a != null) return;
    await Cloud.I.init();
    try {
      _a = _sh.orderBy('order').snapshots().listen((q) {
        sheikhs = [for (final x in q.docs) Sheikh(x.id, x.data())];
        loaded = true;
        notifyListeners();
        if (Cloud.I.isDev && sheikhs.any((x) => x.email.isEmpty && x.inv.isNotEmpty)) moveOldInvites();
      }, onError: (_) {
        loaded = true;
        notifyListeners();
      });
      _b = _db.collection('config').doc('majlis').snapshots().listen((d) {
        final m = d.data() ?? const {};
        open = m['open'] == true;
        hidePay = m['hidePay'] == true;
        demoAll = m['demo'] == true;
        seatsCap = (m['seats'] as num?)?.toInt() ?? 0;
        priceCents = (((m['price'] as num?)?.toDouble() ?? 6) * 100).round();
        soloCents = (((m['price1'] as num?)?.toDouble() ?? 0) * 100).round();
        final ts = [
          for (final x in (m['tiers'] as List? ?? const []))
            if (x is num && x * 100 > priceCents) (x * 100).round()
        ]..sort();
        tiers = ts.isEmpty ? [for (final x in kSupportTiers) if (x > priceCents) x] : ts;
        taxPct = ((m['tax'] as num?)?.toDouble() ?? 6).clamp(0, 60).toDouble();
        appPct = ((m['app'] as num?)?.toDouble() ?? 0).clamp(0, 90).toDouble();
        sup = {
          for (final e in (m['sup'] as Map? ?? const {}).entries)
            if (e.value is Map) '${e.key}': Map<String, dynamic>.from(e.value as Map)
        };
        kuraimi = '${m['kuraimi'] ?? ''}'.trim();
        notifyListeners();
      }, onError: (_) {});
    } catch (_) {
      loaded = true;
      notifyListeners();
    }
  }

  /// The sheikhs a reader sees: those the developer showed, of one branch; the developer sees all.
  List<Sheikh> visible(int branch) => [
        for (final s in sheikhs)
          if (s.branch == branch && (s.shown || Cloud.I.isDev || s.mine)) s,
        // the examples come last, for the developer, or for everyone when he shows them
        if (Cloud.I.isDev || demoAll)
          for (final s in kDemoSheikhs)
            if (s.branch == branch) s,
      ];

  Sheikh? get me => sheikhs.where((s) => s.mine).firstOrNull;

  // ---------------- the developer ----------------

  /// A new sheikh, tied to him by his email, by his number in the app, or by an invitation code he
  /// enters himself (any of the three is enough).
  Future<String?> addSheikh(String name, String email, int branch, {String number = '', String inv = ''}) async {
    try {
      final code = inv.trim();
      final now = DateTime.now().millisecondsSinceEpoch;
      final ref = _sh.doc();
      // His invitation is kept apart from the page everyone reads (mcodes, found only by one who
      // knows the digits), never on the page itself. Digits already taken by another invitation
      // are not written over.
      if (code.isNotEmpty && (await _codes.doc(code).get()).exists) return 'تعذّر إنشاء رمز الدعوة، أعد المحاولة';
      final w = _db.batch();
      w.set(ref, {
        'name': name.trim(),
        'email': email.trim().toLowerCase(),
        if (number.trim().isNotEmpty) 'num': number.trim(),
        'branch': branch,
        'cap': 30,
        'used': 0,
        'shown': false,
        'order': sheikhs.length + 1,
        'at': now,
      });
      if (code.isNotEmpty) {
        w.set(_codes.doc(code), {'kind': 'sheikh', 'sheikh': ref.id, 'sn': name.trim(), 'used': false, 'at': now});
      }
      await w.commit();
      return null;
    } catch (_) {
      return 'تعذّر الحفظ، تأكد من الإنترنت';
    }
  }

  /// The developer alone: an invitation written in the old way (on the page itself, where everyone
  /// could read it) is moved to where only its holder finds it. The digits he sent stay the same.
  bool _moving = false;
  Future<void> moveOldInvites() async {
    if (!Cloud.I.isDev || _moving) return;
    _moving = true;
    try {
      await _moveOldInvites();
    } finally {
      _moving = false;
    }
  }

  Future<void> _moveOldInvites() async {
    for (final x in sheikhs.where((x) => x.email.isEmpty && x.inv.isNotEmpty).toList()) {
      try {
        final c = _codes.doc(x.inv);
        final w = _db.batch();
        if (!(await c.get()).exists) {
          w.set(c, {'kind': 'sheikh', 'sheikh': x.id, 'sn': x.name, 'used': false, 'at': DateTime.now().millisecondsSinceEpoch});
        }
        w.update(_sh.doc(x.id), {'inv': FieldValue.delete()});
        await w.commit();
      } catch (_) {}
    }
  }

  Future<void> setDemo(bool v) => _db.collection('config').doc('majlis').set({'demo': v}, SetOptions(merge: true));

  /// The sheikh takes the page made for him: by the invitation code he was sent, or by his number.
  /// His email is written on it, so his account is its owner from then on. Null when it worked.
  Future<String?> claim({String code = ''}) async {
    final mail = (Cloud.I.user?.email ?? '').toLowerCase();
    if (!Cloud.I.signedIn || mail.isEmpty) return 'سجّل الدخول أولًا';
    final c = code.trim();
    // His invitation (mcodes, kind 'sheikh'): the page it names becomes his and the digits are spent,
    // both at once or neither.
    if (c.isNotEmpty) {
      final m = await peekCode(c);
      if (m != null && m['kind'] == 'sheikh') {
        final id = '${m['sheikh'] ?? ''}';
        if (id.isEmpty) return 'الرمز غير صحيح أو استُعمل من قبل';
        try {
          final w = _db.batch();
          w.update(_sh.doc(id), {'email': mail, 'claim': c, if (MajlisStore.I.myNumber.isNotEmpty) 'num': MajlisStore.I.myNumber});
          w.update(_codes.doc(c), {'used': true, 'uid': Cloud.I.uid, 'usedAt': DateTime.now().millisecondsSinceEpoch});
          await w.commit();
          return null;
        } catch (_) {
          return 'تعذّر الربط الآن. تأكد أن بريد حسابك موثّق، أو أرسل بريدك للمطوّر ليربط الصفحة بك';
        }
      }
    }
    final s = sheikhs
        .where((x) => x.email.isEmpty && ((c.isNotEmpty && x.inv == c) || (c.isEmpty && x.number.isNotEmpty && x.number == MajlisStore.I.myNumber)))
        .firstOrNull;
    if (s == null) return c.isEmpty ? null : 'الرمز غير صحيح أو استُعمل من قبل';
    try {
      await _sh.doc(s.id).set({'email': mail, 'num': MajlisStore.I.myNumber, 'inv': FieldValue.delete()}, SetOptions(merge: true));
      return null;
    } catch (_) {
      return 'تعذّر الربط الآن، أرسل بريدك للمطوّر ليربط الصفحة بك';
    }
  }

  // ---------------- a student's invitation ----------------

  CollectionReference<Map<String, dynamic>> get _codes => _db.collection('mcodes');

  /// The developer writes an invitation for a student: six digits that open [days] days with a sheikh
  /// (or with the one the student picks, when [sheikhId] is empty), free, or after a transfer he
  /// received. The code is the document's own name, so it is found only by one who knows it.
  Future<String?> newStudentCode({String sheikhId = '', String sheikhName = '', int days = 30, String note = ''}) async {
    final rnd = math.Random.secure();
    for (var i = 0; i < 6; i++) {
      final code = '${100000 + rnd.nextInt(900000)}';
      // never the same digits as a sheikh's own waiting invitation
      if (sheikhs.any((x) => x.inv == code)) continue;
      try {
        final r = _codes.doc(code);
        if ((await r.get()).exists) continue;
        await r.set({
          'kind': 'student',
          'sheikh': sheikhId,
          'sn': sheikhName,
          'days': days,
          'note': note.trim(),
          'used': false,
          'at': DateTime.now().millisecondsSinceEpoch,
        });
        return code;
      } catch (_) {
        return null;
      }
    }
    return null;
  }

  /// The invitations written so far, the newest first (the developer's list).
  Stream<List<(String, Map<String, dynamic>)>> studentCodes() =>
      _codes.orderBy('at', descending: true).limit(200).snapshots().map((q) => [for (final x in q.docs) (x.id, x.data())]);

  Future<void> dropCode(String code) => _codes.doc(code).delete();

  /// What a code says before it is used: null when there is no such invitation, or it was used.
  Future<Map<String, dynamic>?> peekCode(String code) async {
    final c = code.trim();
    if (c.length != 6 || int.tryParse(c) == null) return null;
    try {
      final d = await _codes.doc(c).get();
      final m = d.data();
      if (m == null || m['used'] == true) return null;
      return m;
    } catch (_) {
      return null;
    }
  }

  /// The student takes the invitation: it is marked used by his account, once. True when it worked.
  Future<bool> useCode(String code) async {
    if (!Cloud.I.signedIn) return false;
    try {
      await _codes.doc(code.trim()).update({'used': true, 'uid': Cloud.I.uid, 'usedAt': DateTime.now().millisecondsSinceEpoch});
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> setHidePay(bool v) => _db.collection('config').doc('majlis').set({'hidePay': v}, SetOptions(merge: true));
  Future<void> setOpen(bool v) => _db.collection('config').doc('majlis').set({'open': v}, SetOptions(merge: true));
  Future<void> setShown(bool v) => _db.collection('config').doc('majlis').set({'shown': v}, SetOptions(merge: true));
  /// The bar's two switches, for every phone (read with the rest of this record when the app opens).
  Future<bool> setBar({bool? majlis, bool? prizes}) async {
    try {
      await _db.collection('config').doc('majlis').set({if (majlis != null) 'barMajlis': majlis, if (prizes != null) 'barPrizes': prizes}, SetOptions(merge: true)).timeout(const Duration(seconds: 12));
      return true;
    } catch (_) {
      return false;
    }
  }

  /// The order of the bar of «سمّع» for every phone («0,1,3»: the pages shown, in their order).
  Future<bool> setSamme(String order) async {
    try {
      await _db.collection('config').doc('majlis').set({'samme': order}, SetOptions(merge: true)).timeout(const Duration(seconds: 12));
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> setPrice(double v) => _db.collection('config').doc('majlis').set({'price': v == v.roundToDouble() ? v.round() : v}, SetOptions(merge: true));
  Future<void> setSoloPrice(double v) => _db.collection('config').doc('majlis').set({'price1': v == v.roundToDouble() ? v.round() : v}, SetOptions(merge: true));
  Future<void> setTiers(List<double> v) => _db.collection('config').doc('majlis').set({'tiers': v}, SetOptions(merge: true));
  Future<void> setCuts({double? tax, double? app}) =>
      _db.collection('config').doc('majlis').set({if (tax != null) 'tax': tax, if (app != null) 'app': app}, SetOptions(merge: true));

  /// A supporter who paid by Al-Kuraimi, written when his receipt is accepted (the developer's account).
  Future<void> setSupporter(String uid, Map<String, dynamic> v) async {
    try {
      await _db.collection('config').doc('majlis').set({
        'sup': {uid: v}
      }, SetOptions(merge: true));
    } catch (_) {}
  }
  Future<void> setKuraimi(String v) => _db.collection('config').doc('majlis').set({'kuraimi': v.trim()}, SetOptions(merge: true));
  Future<void> setSeats(int v) => _db.collection('config').doc('majlis').set({'seats': v}, SetOptions(merge: true));
  Future<void> remove(Sheikh s) async {
    if (s.demo) return;
    await _sh.doc(s.id).delete();
  }

  /// The developer changes anything; the sheikh changes his own page (not who he is, nor his seats taken).
  Future<String?> save(Sheikh s, Map<String, dynamic> m) async {
    // an example is only shown: nothing of it is kept
    if (s.demo) return 'هذا مثال للعرض، لا يُعدَّل';
    try {
      await _sh.doc(s.id).set(m, SetOptions(merge: true));
      return null;
    } catch (_) {
      return 'تعذّر الحفظ، تأكد من الإنترنت';
    }
  }

  // ---------------- booking: a time alone with the sheikh, or a seat in his circle ----------------

  CollectionReference<Map<String, dynamic>> _bk(Sheikh s) => _sh.doc(s.id).collection('bookings');
  CollectionReference<Map<String, dynamic>> _tk(Sheikh s) => _sh.doc(s.id).collection('taken');
  DocumentReference<Map<String, dynamic>> get _myBook => _db.collection('users').doc(_uid).collection('majlis').doc('book');

  /// The name of a time among the taken ones: the same for the same words on every phone.
  static String slotKey(String slot) {
    var h = 0x811c9dc5;
    for (final c in slot.trim().codeUnits) {
      h ^= c;
      // h × 0x01000193 within 32 bits, written so the site (where numbers are doubles) gets the same
      // key as the phones: the prime is 2^24 + 0x193
      h = (((h & 0xff) << 24) + h * 0x193) & 0xffffffff;
    }
    return 's_${h.toRadixString(16)}';
  }

  /// His own booking at this sheikh, or null.
  Stream<Booking?> myBooking(Sheikh s) => _uid.isEmpty || s.demo
      ? Stream.value(null)
      : _bk(s).doc(_uid).snapshots().map((d) => d.exists ? Booking(d.id, d.data() ?? const {}) : null).handleError((_) {});

  /// What an example sheikh shows as booked: empty in the app; filled only where the pages are drawn
  /// to be looked at before a release (tool/peek).
  static List<Booking> demoBookings = const <Booking>[];
  static (Set<String>, int) demoTaken = (const <String>{}, 0);

  /// For the sheikh and the developer: who booked, the newest first.
  Stream<List<Booking>> bookings(Sheikh s) => s.demo
      ? Stream.value(demoBookings)
      : _bk(s).orderBy('at', descending: true).limit(300).snapshots().map((q) => [for (final x in q.docs) Booking(x.id, x.data())]);

  /// The times alone already taken, and how many seats of the circle are booked.
  Stream<(Set<String>, int)> taken(Sheikh s) => s.demo
      ? Stream.value(demoTaken)
      : _tk(s).snapshots().map((q) {
          final ids = [for (final x in q.docs) x.id];
          return ({for (final i in ids) if (i.startsWith('s_')) i}, ids.where((i) => i.startsWith('g_')).length);
        });

  /// He books: a time alone ([slot]) or a seat in the circle. The time or the seat is taken first, so two
  /// never take the same time; then his booking is written, waiting for the sheikh. Null when it worked.
  DocumentReference<Map<String, dynamic>> get _myTrial => _db.collection('users').doc(_uid).collection('majlis').doc('trial');

  /// Whether he may still take the one free trial: he never took it, or the one he asked for was
  /// refused or withdrawn before it began.
  Future<bool> trialFree() async {
    if (_uid.isEmpty) return false;
    try {
      final t = (await _myTrial.get()).data();
      if (t == null) return true;
      if (t['done'] == true) return false;
      final b = await _sh.doc('${t['sheikh']}').collection('bookings').doc(_uid).get();
      return !b.exists;
    } catch (_) {
      return false;
    }
  }

  Future<String?> book(Sheikh s, {required bool solo, String slot = '', required String via, int amt = 0}) async {
    if (s.demo) return 'هذا مثال للعرض';
    if (_uid.isEmpty) return 'سجّل الدخول أولًا';
    final key = solo ? slotKey(slot) : 'g_$_uid';
    final now = DateTime.now().millisecondsSinceEpoch;
    try {
      final old = await _bk(s).doc(_uid).get();
      final was = old.data();
      if (was != null && was['state'] == 'on') {
        return was['via'] == 'trial' ? 'تجربتك ما زالت مفتوحة عند الشيخ، تحجز بعد أن ينهيها' : 'لك اشتراك جارٍ عند هذا الشيخ';
      }
      // the trial he had here is spent, whatever becomes of the booking that takes its place
      if (was != null && was['via'] == 'trial' && was['state'] == 'ended') await _myTrial.set({'done': true}, SetOptions(merge: true));
      final wasKey = '${was?['key'] ?? ''}';
      if (wasKey.isNotEmpty && wasKey != key) {
        try {
          await _tk(s).doc(wasKey).delete();
        } catch (_) {}
      }
    } catch (_) {}
    // one booking at a time: an earlier one at another sheikh, still waiting, is let go
    try {
      final p = (await _myBook.get()).data();
      final other = '${p?['sheikh'] ?? ''}';
      if (other.isNotEmpty && other != s.id) {
        final o = _sh.doc(other).collection('bookings').doc(_uid);
        final od = (await o.get()).data();
        if (od != null && od['state'] != 'on') {
          final k = '${od['key'] ?? ''}';
          if (k.isNotEmpty) await _sh.doc(other).collection('taken').doc(k).delete();
          await o.delete();
        }
      }
    } catch (_) {}
    try {
      await _tk(s).doc(key).set({'uid': _uid, 'at': now});
    } catch (_) {
      return solo ? 'هذا الموعد حُجز قبل قليل، اختر موعدًا آخر' : 'تعذّر الحجز، تأكد من الإنترنت';
    }
    try {
      await _bk(s).doc(_uid).set({
        'uid': _uid,
        'name': DurarStore.I.shownName,
        'kind': solo ? 's' : 'g',
        'slot': solo ? slot.trim() : '',
        'key': key,
        'via': via,
        if (amt > 0) 'amt': amt,
        if (via == 'trial') 'days': s.trial,
        'at': now,
        'state': 'wait',
      });
      try {
        await _myBook.set({'sheikh': s.id, 'key': key, 'at': now});
        if (via == 'trial') await _myTrial.set({'sheikh': s.id, 'at': now});
      } catch (_) {}
      return null;
    } catch (_) {
      try {
        await _tk(s).doc(key).delete();
      } catch (_) {}
      return 'تعذّر الحجز، تأكد من الإنترنت';
    }
  }

  /// He withdraws his booking before the sheikh starts: his time or seat is free again.
  Future<bool> cancelBooking(Sheikh s) async {
    if (s.demo || _uid.isEmpty) return false;
    try {
      final d = (await _bk(s).doc(_uid).get()).data();
      final k = '${d?['key'] ?? ''}';
      if (k.isNotEmpty) {
        try {
          await _tk(s).doc(k).delete();
        } catch (_) {}
      }
      await _bk(s).doc(_uid).delete();
      try {
        await _myBook.delete();
      } catch (_) {}
      return true;
    } catch (_) {
      return false;
    }
  }

  /// The sheikh (or the developer) marks where a booking stands: 'on' when he starts with the student,
  /// 'ended' when he closes it. Ending or refusing frees the time or the seat.
  Future<bool> setBooking(Sheikh s, Booking b, String state) async {
    if (s.demo) return false;
    try {
      if (state == 'no') {
        if (b.key.isNotEmpty) {
          try {
            await _tk(s).doc(b.key).delete();
          } catch (_) {}
        }
        await _bk(s).doc(b.uid).delete();
        return true;
      }
      await _bk(s).doc(b.uid).set({'state': state, if (state == 'on') 'startAt': DateTime.now().millisecondsSinceEpoch}, SetOptions(merge: true));
      if (state == 'ended' && b.key.isNotEmpty) {
        try {
          await _tk(s).doc(b.key).delete();
        } catch (_) {}
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  // ---------------- following, posts, likes, stars, waiting ----------------

  String get _uid => Cloud.I.uid;

  Stream<bool> following(Sheikh s) =>
      _uid.isEmpty || s.demo ? Stream.value(false) : _sh.doc(s.id).collection('followers').doc(_uid).snapshots().map((d) => d.exists);

  Future<void> follow(Sheikh s, bool on) async {
    if (s.demo) return;
    if (_uid.isEmpty) return;
    final r = _sh.doc(s.id).collection('followers').doc(_uid);
    on ? await r.set({'at': DateTime.now().millisecondsSinceEpoch, 'm': DurarStore.I.shownName}) : await r.delete();
  }

  Future<int> followers(Sheikh s) async {
    if (s.demo) return 0;
    try {
      return (await _sh.doc(s.id).collection('followers').count().get()).count ?? 0;
    } catch (_) {
      return 0;
    }
  }

  Stream<List<SheikhPost>> posts(Sheikh s) => s.demo
      ? Stream.value(const <SheikhPost>[])
      : _sh
      .doc(s.id)
      .collection('posts')
      .orderBy('at', descending: true)
      .limit(60)
      .snapshots()
      .map((q) => [for (final x in q.docs) SheikhPost(x.id, x.data())]);

  Future<String?> post(Sheikh s, String text, String link) async {
    if (s.demo) return 'هذا مثال للعرض';
    try {
      await _sh.doc(s.id).collection('posts').add({'x': text.trim(), 'u': link.trim(), 'at': DateTime.now().millisecondsSinceEpoch});
      return null;
    } catch (_) {
      return 'تعذّر النشر، تأكد من الإنترنت';
    }
  }

  Future<void> dropPost(Sheikh s, SheikhPost p) => _sh.doc(s.id).collection('posts').doc(p.id).delete();

  DocumentReference<Map<String, dynamic>> _like(Sheikh s, SheikhPost p) =>
      _sh.doc(s.id).collection('posts').doc(p.id).collection('likes').doc(_uid);

  Stream<bool> liked(Sheikh s, SheikhPost p) => _uid.isEmpty ? Stream.value(false) : _like(s, p).snapshots().map((d) => d.exists);

  Future<void> like(Sheikh s, SheikhPost p, bool on) async {
    if (s.demo) return;
    if (_uid.isEmpty) return;
    on ? await _like(s, p).set({'at': DateTime.now().millisecondsSinceEpoch}) : await _like(s, p).delete();
  }

  Future<int> likes(Sheikh s, SheikhPost p) async {
    if (s.demo) return 0;
    try {
      return (await _sh.doc(s.id).collection('posts').doc(p.id).collection('likes').count().get()).count ?? 0;
    } catch (_) {
      return 0;
    }
  }

  /// The stars, as the App Store shows them: the mean of all, and how many gave them.
  Future<(double, int)> stars(Sheikh s) async {
    if (s.demo) return (0.0, 0);
    try {
      final r = await _sh.doc(s.id).collection('ratings').aggregate(average('s'), count()).get();
      return (r.getAverage('s') ?? 0.0, r.count ?? 0);
    } catch (_) {
      return (0.0, 0);
    }
  }

  Future<void> rate(Sheikh s, int stars, String text) async {
    if (s.demo) return;
    if (_uid.isEmpty) return;
    await _sh.doc(s.id).collection('ratings').doc(_uid).set({'s': stars.clamp(1, 5), 'x': text.trim(), 'at': DateTime.now().millisecondsSinceEpoch});
  }

  /// «أعلمني إذا توفّر مقعد»: kept on the sheikh's waiting list until a seat opens.
  Stream<bool> waiting(Sheikh s) =>
      _uid.isEmpty || s.demo ? Stream.value(false) : _sh.doc(s.id).collection('waiting').doc(_uid).snapshots().map((d) => d.exists);

  Future<void> wait(Sheikh s, bool on) async {
    if (s.demo) return;
    if (_uid.isEmpty) return;
    final r = _sh.doc(s.id).collection('waiting').doc(_uid);
    on ? await r.set({'at': DateTime.now().millisecondsSinceEpoch, 'm': DurarStore.I.shownName}) : await r.delete();
  }

  Future<int> waitingCount(Sheikh s) async {
    if (s.demo) return 0;
    try {
      return (await _sh.doc(s.id).collection('waiting').count().get()).count ?? 0;
    } catch (_) {
      return 0;
    }
  }
}
