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
  int get left => (cap - used).clamp(0, cap);
  bool get full => left <= 0;
  int get grads => _i('grads');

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
      }, onError: (_) {
        loaded = true;
        notifyListeners();
      });
      _b = _db.collection('config').doc('majlis').snapshots().listen((d) {
        final m = d.data() ?? const {};
        open = m['open'] == true;
        demoAll = m['demo'] == true;
        seatsCap = (m['seats'] as num?)?.toInt() ?? 0;
        priceCents = (((m['price'] as num?)?.toDouble() ?? 6) * 100).round();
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
      await _sh.add({
        'name': name.trim(),
        'email': email.trim().toLowerCase(),
        if (number.trim().isNotEmpty) 'num': number.trim(),
        if (inv.trim().isNotEmpty) 'inv': inv.trim(),
        'branch': branch,
        'cap': 30,
        'used': 0,
        'shown': false,
        'order': sheikhs.length + 1,
        'at': DateTime.now().millisecondsSinceEpoch,
      });
      return null;
    } catch (_) {
      return 'تعذّر الحفظ، تأكد من الإنترنت';
    }
  }

  Future<void> setDemo(bool v) => _db.collection('config').doc('majlis').set({'demo': v}, SetOptions(merge: true));

  /// The sheikh takes the page made for him: by the invitation code he was sent, or by his number.
  /// His email is written on it, so his account is its owner from then on. Null when it worked.
  Future<String?> claim({String code = ''}) async {
    final mail = (Cloud.I.user?.email ?? '').toLowerCase();
    if (!Cloud.I.signedIn || mail.isEmpty) return 'سجّل الدخول أولًا';
    final c = code.trim();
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

  Future<void> setOpen(bool v) => _db.collection('config').doc('majlis').set({'open': v}, SetOptions(merge: true));
  Future<void> setShown(bool v) => _db.collection('config').doc('majlis').set({'shown': v}, SetOptions(merge: true));
  Future<void> setPrice(double v) => _db.collection('config').doc('majlis').set({'price': v == v.roundToDouble() ? v.round() : v}, SetOptions(merge: true));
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
