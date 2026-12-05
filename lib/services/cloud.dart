import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'package:shared_preferences/shared_preferences.dart';

import 'durar_store.dart';
import 'store.dart';
import 'use_time.dart';

const String kForumRules = '1. الكلام بأدب واحترام، فلا سبّ ولا سخرية من أحد.\n'
    '2. موضوع المنتدى القرآن وعلومه وكلام أهل العلم.\n'
    '3. لا يُنسب قول إلى عالم إلا بتثبّت، واذكر المصدر إن استطعت.\n'
    '4. لا فتوى بغير علم، ومن سأل فليُحَل إلى أهل العلم.\n'
    '5. من نشر رابطًا خارجيًّا أو رقم هاتفه حُظر.\n'
    '6. لا إعلانات، ولا يُطلب مال ولا تبرعات.\n'
    '7. لا جدال ولا خصومات، ومن اختلف مع أخيه فبالحسنى.\n'
    '8. لا تكرّر الرسالة الواحدة.\n'
    '9. لا تُنشر معلومات شخصية، لا لك ولا لغيرك.\n'
    '10. من رأى مخالفة فليضغط «بلاغ» ولا يردّ عليها بنفسه.\n'
    '11. قرار المشرف يُحترم، ومن عنده اعتراض فليراسل المطوّر.\n'
    '12. من خالف نُبّه، فإن عاد أُوقف.';

/// What a moderator may be allowed, each given or held back by the developer.
const Map<String, String> kModPerms = {'del': 'حذف رسائل المنتدى', 'ban': 'إيقاف الأعضاء ورفع الإيقاف', 'rep': 'رؤية البلاغات'};

/// The accounts and what is shared between the readers (Firebase project «tibyan-quran»).
/// Every call is safe without the internet: it fails quietly and the app goes on as it was.
class Cloud extends ChangeNotifier {
  Cloud._();
  static final Cloud I = Cloud._();

  static const ownerEmail = 'www774475437@gmail.com';
  static const ownerName = 'أبو عبد الرحمن أحمد الأثري';
  static const _key = 'AIzaSyAMdpM7sjVDEj9tjxpRjG3jANXYzbjkAsE';
  static const _sender = '1081919849981';
  static const _webClient = '1081919849981-sh0g1d7rgnec4rhs754c4bbeedk9k5gc.apps.googleusercontent.com';
  static const _iosClient = '1081919849981-bgjho9b8jor9eqdvbsiv6ii0pc7uttjj.apps.googleusercontent.com';
  static const _web = FirebaseOptions(
    apiKey: _key,
    appId: '1:1081919849981:web:c7e280651cde3a93d24594',
    messagingSenderId: _sender,
    projectId: 'tibyan-quran',
    authDomain: 'tibyan-quran.firebaseapp.com',
    storageBucket: 'tibyan-quran.firebasestorage.app',
  );
  static const _android = FirebaseOptions(
    apiKey: _key,
    appId: '1:1081919849981:android:7ae8a8d792e7d986d24594',
    messagingSenderId: _sender,
    projectId: 'tibyan-quran',
    storageBucket: 'tibyan-quran.firebasestorage.app',
  );
  static const _ios = FirebaseOptions(
    apiKey: _key,
    appId: '1:1081919849981:ios:4a7b29d2ee1efc3dd24594',
    messagingSenderId: _sender,
    projectId: 'tibyan-quran',
    storageBucket: 'tibyan-quran.firebasestorage.app',
    iosBundleId: 'com.abualathari.smartMushaf',
    iosClientId: _iosClient,
  );

  static bool get onApple => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  bool ready = false, busy = false;
  User? user;
  Future<void>? _starting;

  FirebaseFirestore get _db => FirebaseFirestore.instance;
  bool get signedIn => ready && user != null;
  String get uid => user?.uid ?? '';
  String get email => user?.email ?? '';
  bool get isOwner => signedIn && email == ownerEmail;

  /// The developer: his own verified account, and no other.
  bool get isDev => isOwner && (user?.emailVerified ?? false);

  /// What the developer set for everyone (who may write in the forum, its rules, the notice...).
  Map<String, dynamic> config = {};

  /// The moderators and what each may do, and the readers kept out.
  Map<String, Map<String, dynamic>> mods = {};
  Map<String, Map<String, dynamic>> bans = {};

  bool get isMod => isDev || mods.containsKey(uid);
  bool can(String perm) => isDev || ((mods[uid]?['perms'] as List?)?.contains(perm) ?? false);
  bool get banned => bans.containsKey(uid);

  /// 0 everyone, 1 moderators only, 2 the developer alone.
  int get forumWho => (config['who'] as num?)?.toInt() ?? 0;
  bool get forumHidden => config['hidden'] == true;
  int get forumGap => (config['gap'] as num?)?.toInt() ?? 30;
  int get forumDaily => (config['daily'] as num?)?.toInt() ?? 0;
  String get forumRules => '${config['rules'] ?? kForumRules}';
  String get forumPinned => '${config['pinned'] ?? ''}';
  String get notice => '${config['notice'] ?? ''}';
  bool get publishOn => config['publish'] != false;

  bool get canWriteForum => signedIn && !banned && (forumWho == 0 || (forumWho == 1 && isMod) || isDev);

  bool _watching = false;
  void _watch() {
    if (_watching || !ready) return;
    _watching = true;
    _db.collection('config').doc('main').snapshots().listen((d) {
      config = d.data() ?? {};
      notifyListeners();
    }, onError: (_) {});
    _db.collection('mods').snapshots().listen((q) {
      mods = {for (final d in q.docs) d.id: d.data()};
      notifyListeners();
    }, onError: (_) {});
    _db.collection('bans').snapshots().listen((q) {
      bans = {for (final d in q.docs) d.id: d.data()};
      notifyListeners();
    }, onError: (_) {});
  }

  Future<void> setConfig(Map<String, dynamic> m) async {
    if (!isDev) return;
    try {
      await _db.collection('config').doc('main').set(m, SetOptions(merge: true));
    } catch (_) {}
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> forumStream() => _db.collection('forum').orderBy('at', descending: true).limit(200).snapshots();

  /// Returns an Arabic reason when the message may not go, or null when it was sent.
  Future<String?> forumSend(String text, {String re = '', String reBy = ''}) async {
    final t = text.trim();
    if (t.isEmpty) return 'اكتب رسالتك أولًا.';
    if (t.length > 800) return 'الرسالة طويلة. اختصرها.';
    if (!signedIn) return 'ادخل بحسابك لتكتب في المنتدى.';
    if (banned) return 'حسابك موقوف عن الكتابة في المنتدى.';
    if (!canWriteForum) return 'الكتابة في المنتدى مغلقة الآن.';
    final p = await SharedPreferences.getInstance();
    final now = DateTime.now();
    if (!isMod) {
      final last = p.getInt('forumLast') ?? 0;
      final wait = forumGap - (now.millisecondsSinceEpoch - last) ~/ 1000;
      if (wait > 0) return 'انتظر $wait ثانية قبل رسالتك التالية.';
      final day = '${now.year}-${now.month}-${now.day}';
      final n = p.getString('forumDay') == day ? (p.getInt('forumDayN') ?? 0) : 0;
      if (forumDaily > 0 && n >= forumDaily) return 'بلغت حدّ اليوم من الرسائل ($forumDaily).';
      p.setString('forumDay', day);
      p.setInt('forumDayN', n + 1);
    }
    try {
      await _db.collection('forum').add({
        'uid': uid,
        'by': DurarStore.I.shownName,
        'text': t,
        'at': now.millisecondsSinceEpoch,
        if (re.isNotEmpty) 're': re.length > 120 ? re.substring(0, 120) : re,
        if (reBy.isNotEmpty) 'reBy': reBy,
        if (isMod) 'mod': true,
      });
      p.setInt('forumLast', now.millisecondsSinceEpoch);
      return null;
    } catch (_) {
      return 'تعذّر الإرسال. تحقّق من الإنترنت.';
    }
  }

  Future<void> forumDelete(String id) async {
    try {
      await _db.collection('forum').doc(id).delete();
    } catch (_) {}
  }

  Future<void> report(String msgId, String text, String by, String ofUid) async {
    if (!signedIn) return;
    try {
      await _db.collection('reports').add({'msg': msgId, 'text': text, 'by': by, 'of': ofUid, 'from': uid, 'fromName': DurarStore.I.shownName, 'at': DateTime.now().millisecondsSinceEpoch});
    } catch (_) {}
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> reportsStream() => _db.collection('reports').orderBy('at', descending: true).limit(100).snapshots();
  Future<void> dropReport(String id) async {
    try {
      await _db.collection('reports').doc(id).delete();
    } catch (_) {}
  }

  Future<void> ban(String who, String name, String why, bool on) async {
    if (!can('ban') || who.isEmpty) return;
    try {
      final ref = _db.collection('bans').doc(who);
      on ? await ref.set({'name': name, 'why': why, 'by': DurarStore.I.shownName, 'at': DateTime.now().millisecondsSinceEpoch}) : await ref.delete();
    } catch (_) {}
  }

  Future<void> setMod(String who, String name, List<String>? perms) async {
    if (!isDev || who.isEmpty) return;
    try {
      final ref = _db.collection('mods').doc(who);
      perms == null ? await ref.delete() : await ref.set({'name': name, 'perms': perms, 'at': DateTime.now().millisecondsSinceEpoch});
    } catch (_) {}
  }

  // messages between a reader and the developer
  Stream<QuerySnapshot<Map<String, dynamic>>> dmStream(String who) => _db.collection('dm').doc(who).collection('msgs').orderBy('at', descending: true).limit(150).snapshots();
  Stream<QuerySnapshot<Map<String, dynamic>>> inboxStream() => _db.collection('dm').orderBy('at', descending: true).limit(100).snapshots();

  Future<String?> dmSend(String who, String text, {String name = ''}) async {
    final t = text.trim();
    if (t.isEmpty) return 'اكتب رسالتك أولًا.';
    if (!signedIn) return 'ادخل بحسابك أولًا.';
    final mine = who == uid;
    if (!mine && !isDev) return 'لا يمكن.';
    try {
      final now = DateTime.now().millisecondsSinceEpoch;
      final ref = _db.collection('dm').doc(who);
      await ref.collection('msgs').add({'dev': !mine, 'text': t.length > 1500 ? t.substring(0, 1500) : t, 'at': now});
      await ref.set({if (mine) 'name': DurarStore.I.shownName else if (name.isNotEmpty) 'name': name, 'last': t.length > 80 ? t.substring(0, 80) : t, 'at': now, 'wait': mine}, SetOptions(merge: true));
      return null;
    } catch (_) {
      return 'تعذّر الإرسال. تحقّق من الإنترنت.';
    }
  }

  /// Called the first time «درر» is opened; nothing of Firebase is touched before that.
  Future<void> init() => _starting ??= _init();

  Future<void> _init() async {
    try {
      await Firebase.initializeApp(options: kIsWeb ? _web : (onApple ? _ios : _android));
      ready = true;
      DurarStore.onAdd = publish;
      DurarStore.onRemove = remove;
      DurarStore.onMark = mark;
      DurarStore.onSeen = viewed;
      DurarStore.onName = saveName;
      DurarStore.onFollow = follow;
      FirebaseAuth.instance.authStateChanges().listen(_onUser);
      _watch();
    } catch (_) {
      ready = false;
    }
    notifyListeners();
  }

  Future<void> _onUser(User? u) async {
    user = u;
    notifyListeners();
    if (u == null) return;
    await _profile();
    await sync();
    await autoBackup();
  }

  /// Returns an Arabic error text, or null when signed in.
  Future<String?> signIn() async {
    await init();
    if (!ready) return 'تعذّر الاتصال بالخادم. تحقّق من الإنترنت ثم أعد المحاولة.';
    busy = true;
    notifyListeners();
    try {
      if (kIsWeb) {
        await FirebaseAuth.instance.signInWithPopup(GoogleAuthProvider()..setCustomParameters({'prompt': 'select_account'}));
      } else {
        final g = GoogleSignIn(clientId: onApple ? _iosClient : null, serverClientId: _webClient, scopes: const ['email']);
        try {
          await g.signOut();
        } catch (_) {}
        final acc = await g.signIn();
        if (acc == null) return 'أُلغي الدخول.';
        final a = await acc.authentication;
        await FirebaseAuth.instance.signInWithCredential(GoogleAuthProvider.credential(idToken: a.idToken, accessToken: a.accessToken));
      }
      user = FirebaseAuth.instance.currentUser;
      return user == null ? 'لم يكتمل الدخول.' : null;
    } catch (e) {
      if ('$e'.contains('canceled') || '$e'.contains('cancelled')) return 'أُلغي الدخول.';
      return 'تعذّر الدخول بحساب جوجل.\n$e';
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> signOut() async {
    try {
      await FirebaseAuth.instance.signOut();
      if (!kIsWeb) await GoogleSignIn().signOut();
    } catch (_) {}
  }

  /// His record: the name over his quotes. The owner's account carries the owner's page.
  Future<void> _profile() async {
    final s = DurarStore.I;
    await s.load();
    try {
      final ref = _db.collection('users').doc(uid);
      final d = await ref.get();
      var name = '${d.data()?['name'] ?? ''}'.trim();
      if (name.isEmpty) {
        name = isOwner ? ownerName : (s.name.trim().isNotEmpty ? s.name.trim() : (user?.displayName ?? '').trim());
        if (name.length > 40) name = name.substring(0, 40);
        if (name.isEmpty) name = 'قارئ';
        await ref.set({'name': name, 'at': DateTime.now().millisecondsSinceEpoch}, SetOptions(merge: true));
      }
      if (name != s.name) s.setName(name, fromCloud: true);
      // the readers he follows come back with his account
      final f = await ref.collection('follows').limit(300).get();
      s.mergeFollows([for (final x in f.docs) '${x.data()['name'] ?? ''}']);
    } catch (_) {}
  }

  Future<void> saveName(String name) async {
    if (!signedIn) return;
    try {
      await _db.collection('users').doc(uid).set({'name': name.length > 40 ? name.substring(0, 40) : name}, SetOptions(merge: true));
    } catch (_) {}
  }

  static String _fid(String name) => name.replaceAll('/', ' ').trim();

  Future<void> follow(String name, bool on) async {
    if (!signedIn || name.trim().isEmpty) return;
    try {
      final ref = _db.collection('users').doc(uid).collection('follows').doc(_fid(name));
      on ? await ref.set({'name': name, 'at': DateTime.now().millisecondsSinceEpoch}) : await ref.delete();
    } catch (_) {}
  }

  Map<String, dynamic> _doc(Durra d) => {
        'uid': uid,
        'by': d.by,
        'text': d.text,
        'book': d.book,
        'title': d.title,
        'author': d.author,
        'cite': d.cite,
        'page': d.page,
        'at': d.at,
        'ayah': d.ayah,
        'g': d.g,
        'likes': 0,
        'reposts': 0,
        'views': 0,
      };

  // ------------------------------------------------------------ the quotes, a hundred to a read
  //
  // Every quote is also kept in a pack: durarPack/p{n} holds up to a hundred of them, and
  // durarPack/head says which pack is being filled. A reader brings a whole pack with one read,
  // and the next pack only when he reaches the end of what he has. The counts under a quote
  // (likes, reposts, views) and the removals live in the same pack, each changed with one write.

  DocumentReference<Map<String, dynamic>> get _head => _db.collection('durarPack').doc('head');
  DocumentReference<Map<String, dynamic>> _pack(int n) => _db.collection('durarPack').doc('p$n');

  final Map<int, Map<String, dynamic>> _packs = {};
  final Map<String, int> _packOf = {};
  int _headN = 0, _headAt = 0;

  /// True while older packs remain to be brought.
  bool get hasMore => _packs.isNotEmpty && (_packs.keys.reduce((a, b) => a < b ? a : b)) > 1;

  /// Sends one quote of his to everyone. False when it did not go (it stays on the phone and
  /// goes with the next [sync]).
  Future<bool> publish(Durra d) async {
    if (!signedIn || d.sample || d.text.length > 700 || !publishOn || banned) return false;
    try {
      final id = '${uid}_${d.at}';
      final item = {..._doc(d), 'id': id}..remove('likes')..remove('reposts')..remove('views');
      final act = _actNow();
      var into = 1;
      await _db.runTransaction((tx) async {
        final h = (await tx.get(_head)).data();
        var n = (h?['n'] as num?)?.toInt() ?? 1, c = (h?['c'] as num?)?.toInt() ?? 0;
        if (c >= 100) {
          n++;
          c = 0;
        }
        into = n;
        tx.set(_head, {'n': n, 'c': c + 1}, SetOptions(merge: true));
        tx.set(_pack(n), {
          'n': n,
          'items': FieldValue.arrayUnion([item])
        }, SetOptions(merge: true));
        tx.set(_db.collection('durar').doc(id), _doc(d));
        if (act != null) tx.set(_dayRef(arenaDay()), act, SetOptions(merge: true));
      });
      if (act != null) _actDone();
      _packOf[id] = into;
      DurarStore.I.sent(d, id, uid);
      return true;
    } catch (_) {
      // the packs are not open yet: the quote alone, as it was kept before
      try {
        final id = '${uid}_${d.at}';
        await _db.collection('durar').doc(id).set(_doc(d));
        DurarStore.I.sent(d, id, uid);
        return true;
      } catch (_) {
        return false;
      }
    }
  }

  Future<void> remove(Durra d) async {
    if (!signedIn || d.cid.isEmpty) return;
    try {
      await _db.collection('durar').doc(d.cid).delete();
      final n = _packOf[d.cid];
      if (n != null) {
        await _pack(n).set({
          'rm': {d.cid: true}
        }, SetOptions(merge: true));
      }
    } catch (_) {}
  }

  /// His mark on a quote («أعجبني» or «أعاد نشره»), and the count everyone sees: one write.
  Future<void> mark(Durra d, String kind, bool on) async {
    if (!signedIn || d.cid.isEmpty) return;
    final n = _packOf[d.cid];
    if (n == null) return;
    try {
      await _pack(n).set({
        kind == 'likes' ? 'lk' : 'rp': {d.cid: FieldValue.increment(on ? 1 : -1)}
      }, SetOptions(merge: true));
    } catch (_) {}
  }

  final Set<String> _seen = {};

  /// The views are gathered and sent together, not one write for each.
  Future<void> viewed(Durra d) async {
    if (!signedIn || d.cid.isEmpty || d.uid == uid) return;
    _seen.add(d.cid);
    if (_seen.length >= 40) await flushViews();
  }

  Future<void> flushViews() async {
    if (!signedIn || _seen.isEmpty) return;
    final by = <int, Map<String, dynamic>>{};
    for (final id in _seen) {
      final n = _packOf[id];
      if (n != null) (by[n] ??= {})[id] = FieldValue.increment(1);
    }
    _seen.clear();
    try {
      for (final e in by.entries) {
        await _pack(e.key).set({'vw': e.value}, SetOptions(merge: true));
      }
    } catch (_) {}
  }

  void _keepPack(int n, Map<String, dynamic> m, {bool full = false}) {
    _packs[n] = m;
    if (full) {
      SharedPreferences.getInstance().then((p) => p.setString('dp$n', jsonEncode(m))).catchError((_) => false);
    }
  }

  Future<bool> _bring(int n, {bool fresh = false}) async {
    if (n < 1) return false;
    if (!fresh) {
      if (_packs.containsKey(n)) return true;
      final p = await SharedPreferences.getInstance();
      final had = p.getString('dp$n');
      if (had != null && had.isNotEmpty) {
        try {
          _packs[n] = Map<String, dynamic>.from(jsonDecode(had) as Map);
          return true;
        } catch (_) {}
      }
    }
    final m = (await _pack(n).get()).data();
    if (m == null) return false;
    // a pack that is no longer being filled is kept on the phone and not read again
    _keepPack(n, _plain(m), full: n < _headN);
    return true;
  }

  /// Firestore values made plain, so a pack can be kept as text.
  Map<String, dynamic> _plain(Map<String, dynamic> m) => Map<String, dynamic>.from(jsonDecode(jsonEncode(m, toEncodable: (o) => '$o')) as Map);

  void _lay() {
    final docs = <(String, Map<String, dynamic>)>[];
    final gone = <String>{};
    for (final e in _packs.entries) {
      final m = e.value;
      final lk = m['lk'] as Map? ?? const {}, rp = m['rp'] as Map? ?? const {}, vw = m['vw'] as Map? ?? const {}, rm = m['rm'] as Map? ?? const {};
      for (final x in (m['items'] as List? ?? const [])) {
        final it = Map<String, dynamic>.from(x as Map);
        final id = '${it['id'] ?? ''}';
        if (id.isEmpty) continue;
        _packOf[id] = e.key;
        if (rm[id] == true) {
          gone.add(id);
          continue;
        }
        it['likes'] = lk[id] ?? 0;
        it['reposts'] = rp[id] ?? 0;
        it['views'] = vw[id] ?? 0;
        docs.add((id, it));
      }
    }
    DurarStore.I.merge(docs, uid, prune: false, gone: gone);
  }

  /// The next hundred, when he reaches the end of what he has: one read, or none if the phone kept it.
  Future<void> loadMore() async {
    if (!ready || _syncing || !hasMore) return;
    _syncing = true;
    try {
      final low = _packs.keys.reduce((a, b) => a < b ? a : b);
      if (await _bring(low - 1)) _lay();
    } catch (_) {}
    _syncing = false;
    notifyListeners();
  }

  /// For the developer, once: the quotes published before the packs are laid into them.
  Future<String> migratePacks() async {
    if (!isDev) return 'للمطوّر وحده';
    try {
      final h = (await _head.get()).data();
      if (h != null) return 'الحِزم موجودة من قبل';
      final q = await _db.collection('durar').orderBy('at').limit(500).get();
      var n = 1, c = 0;
      var items = <Map<String, dynamic>>[];
      Future<void> put() async {
        if (items.isEmpty) return;
        await _pack(n).set({'n': n, 'items': items});
      }

      for (final x in q.docs) {
        if (c >= 100) {
          await put();
          n++;
          c = 0;
          items = [];
        }
        items.add({...x.data(), 'id': x.id}..remove('likes')..remove('reposts')..remove('views'));
        c++;
      }
      await put();
      await _head.set({'n': n, 'c': c});
      return 'نُقلت ${q.docs.length} درّة إلى ${n} حزمة';
    } catch (e) {
      return 'تعذّر النقل';
    }
  }

  // ------------------------------------------------------------ the day: the arena and the count of the active
  //
  // day/d{n} is one document for a day: the page everyone memorizes, the best of those who
  // recited it, how many took part, and the day's totals (who opened the app, minutes read and
  // heard, recitations). A reader writes to it once a day at most.

  DocumentReference<Map<String, dynamic>> _dayRef(int d) => _db.collection('day').doc('d$d');

  /// The day's document as last read, and when.
  Map<String, dynamic> dayDoc = {};
  int _dayDocDay = 0, _dayDocAt = 0;

  /// What the day's count gains from this reader, or null when today was already sent.
  Map<String, dynamic>? _actNow() {
    final u = UseTime.I;
    if (u.todaySent) return null;
    return {
      'act': FieldValue.increment(1),
      'rd': FieldValue.increment(u.rdDay ~/ 60),
      'ls': FieldValue.increment(u.lsDay ~/ 60),
      'ts': FieldValue.increment(u.tsDay),
    };
  }

  void _actDone() {
    UseTime.I.markSent(arenaDay());
    _stats();
  }

  /// His lifetime totals on his own page, for him and for whoever opens it.
  Future<void> _stats() async {
    if (!signedIn) return;
    try {
      final p = await SharedPreferences.getInstance();
      await _db.collection('users').doc(uid).set({
        'st': {...UseTime.I.totals, 'win': p.getInt('x_arWins') ?? 0, 'pg': UserStore.I.dayPages.values.fold<int>(0, (a, b) => a + b)}
      }, SetOptions(merge: true));
    } catch (_) {}
  }

  /// On opening the app: a day that ended without being sent is sent now, once.
  Future<void> flushActivity() async {
    if (!signedIn) return;
    final u = UseTime.I;
    final pd = u.pending;
    if (pd == null) return;
    final d = (pd['d'] as num?)?.toInt() ?? 0;
    if (d <= 0) return;
    try {
      await _dayRef(d).set({
        'act': FieldValue.increment(1),
        'rd': FieldValue.increment((pd['rd'] as num?)?.toInt() ?? 0),
        'ls': FieldValue.increment((pd['ls'] as num?)?.toInt() ?? 0),
        'ts': FieldValue.increment((pd['ts'] as num?)?.toInt() ?? 0),
      }, SetOptions(merge: true));
      u.clearPending();
      _stats();
    } catch (_) {}
  }

  /// Reads today's document (one read), not more often than every three minutes.
  Future<void> arenaLoad({bool force = false}) async {
    if (!ready) return;
    final d = arenaDay(), now = DateTime.now().millisecondsSinceEpoch;
    if (!force && _dayDocDay == d && now - _dayDocAt < 180000) return;
    try {
      final m = (await _dayRef(d).get()).data();
      dayDoc = m == null ? {} : _plain(m);
      _dayDocDay = d;
      _dayDocAt = now;
      notifyListeners();
    } catch (_) {}
  }

  /// The best of today, in order: the higher share first, then the fewer tries, then who came first.
  List<Map<String, dynamic>> get arenaTop =>
      _dayDocDay == arenaDay() ? [for (final e in (dayDoc['top'] as List? ?? const [])) Map<String, dynamic>.from(e as Map)] : [];
  int get arenaCount => _dayDocDay == arenaDay() ? ((dayDoc['c'] as num?)?.toInt() ?? 0) : 0;

  static int _order(Map<String, dynamic> a, Map<String, dynamic> b) {
    int v(Map<String, dynamic> m, String k) => (m[k] as num?)?.toInt() ?? 0;
    if (v(a, 'p') != v(b, 'p')) return v(b, 'p').compareTo(v(a, 'p'));
    if (v(a, 'a') != v(b, 'a')) return v(a, 'a').compareTo(v(b, 'a'));
    return v(a, 't').compareTo(v(b, 't'));
  }

  /// Writes his result of today's page among the best. [first] when this is his first entry today.
  /// Returns an Arabic error text, or null when it went.
  Future<String?> arenaSubmit(int pct, int tries, {required bool first, required String name}) async {
    if (!signedIn) return 'ادخل بحسابك ليُكتب اسمك بين المتسابقين.';
    if (banned) return 'حسابك موقوف.';
    final d = arenaDay(), ref = _dayRef(d);
    final act = _actNow();
    try {
      await _db.runTransaction((tx) async {
        final m = (await tx.get(ref)).data() ?? {};
        final top = [for (final e in (m['top'] as List? ?? const [])) Map<String, dynamic>.from(e as Map)];
        top.removeWhere((e) => e['u'] == uid);
        top.add({'u': uid, 'n': name.length > 40 ? name.substring(0, 40) : name, 'p': pct, 'a': tries, 't': DateTime.now().millisecondsSinceEpoch});
        top.sort(_order);
        tx.set(ref, {
          'page': arenaPage(d),
          'top': top.length > 50 ? top.sublist(0, 50) : top,
          if (first) 'c': FieldValue.increment(1),
          ...?act,
        }, SetOptions(merge: true));
      });
      if (act != null) _actDone();
      await arenaLoad(force: true);
      return null;
    } on FirebaseException catch (e) {
      return e.code == 'permission-denied' ? 'الميدان لم يُفتح بعد. يُفتح قريبًا.' : 'تعذّر إرسال النتيجة. تحقّق من الإنترنت.';
    } catch (_) {
      return 'تعذّر إرسال النتيجة. تحقّق من الإنترنت.';
    }
  }

  /// For the developer: a day's totals (one read).
  Future<Map<String, int>> devDay(int d) async {
    try {
      final m = (await _dayRef(d).get()).data() ?? {};
      int v(String k) => (m[k] as num?)?.toInt() ?? 0;
      return {'act': v('act'), 'rd': v('rd'), 'ls': v('ls'), 'ts': v('ts'), 'c': v('c')};
    } catch (_) {
      return {};
    }
  }

  // ------------------------------------------------------------ his own records, kept with the account

  /// When the last copy was sent or brought (0: never on this phone).
  int backupAt = 0;

  DocumentReference<Map<String, dynamic>> get _mine => _db.collection('private').doc(uid).collection('data').doc('main');

  /// Sends what he recorded (reading, memorizing, marks, the day's items) to his account.
  /// Returns an Arabic error text, or null when it went.
  Future<String?> backup() async {
    if (!signedIn) return 'ادخل بحسابك أولًا.';
    try {
      final p = await SharedPreferences.getInstance();
      final store = UserStore.I.exportJson();
      final day = p.getString('day1') ?? '';
      if (store.length + day.length > 900000) return 'سجلّك أكبر من أن يُحفظ في نسخة واحدة.';
      final now = DateTime.now().millisecondsSinceEpoch;
      await _mine.set({'store': store, 'day': day, 'at': now});
      backupAt = now;
      p.setInt('backupAt', now);
      notifyListeners();
      return null;
    } catch (e) {
      return 'تعذّر الحفظ. تحقّق من الإنترنت.';
    }
  }

  /// When the copy kept with the account was made (0: none), to show before bringing it back.
  Future<int> remoteBackupAt() async {
    if (!signedIn) return 0;
    try {
      return ((await _mine.get()).data()?['at'] as num?)?.toInt() ?? 0;
    } catch (_) {
      return 0;
    }
  }

  /// Puts the copy kept with the account in place of what is on this phone.
  Future<String?> restore() async {
    if (!signedIn) return 'ادخل بحسابك أولًا.';
    try {
      final d = (await _mine.get()).data();
      if (d == null) return 'لا نسخة محفوظة في حسابك بعد.';
      final ok = await UserStore.I.importJson('${d['store'] ?? ''}');
      if (!ok) return 'النسخة المحفوظة غير سليمة.';
      final p = await SharedPreferences.getInstance();
      final day = '${d['day'] ?? ''}';
      if (day.isNotEmpty) await p.setString('day1', day);
      backupAt = (d['at'] as num?)?.toInt() ?? 0;
      p.setInt('backupAt', backupAt);
      notifyListeners();
      return null;
    } catch (_) {
      return 'تعذّر الاسترجاع. تحقّق من الإنترنت.';
    }
  }

  /// Once a day, quietly, while he is signed in.
  Future<void> autoBackup() async {
    if (!signedIn) return;
    final p = await SharedPreferences.getInstance();
    backupAt = p.getInt('backupAt') ?? 0;
    if (p.getBool('backupAuto') == false) return;
    if (DateTime.now().millisecondsSinceEpoch - backupAt > 20 * 3600000) await backup();
  }

  bool _syncing = false;

  /// What he wrote before signing in goes up; what the others published comes down: the pack
  /// being filled (and the one before it while that is still short), two or three reads, and not
  /// more often than every three minutes.
  Future<void> sync() async {
    if (!ready || _syncing) return;
    _syncing = true;
    final s = DurarStore.I;
    try {
      await s.load();
      if (signedIn) {
        for (final d in [...s.all]) {
          if (d.mine && !d.sample && d.cid.isEmpty) await publish(d);
        }
        await flushViews();
      }
      final now = DateTime.now().millisecondsSinceEpoch;
      if (now - _headAt > 180000) {
        Map<String, dynamic>? h;
        try {
          h = (await _head.get()).data();
        } catch (_) {}
        _headN = (h?['n'] as num?)?.toInt() ?? 0;
        _headAt = now;
        if (_headN == 0) {
          // the packs are not there yet: the quotes as they were kept before, one by one
          final q = await _db.collection('durar').orderBy('at', descending: true).limit(100).get();
          s.merge([for (final x in q.docs) (x.id, x.data())], uid, prune: false);
        }
        if (_headN > 0) {
          await _bring(_headN, fresh: true);
          final c = ((_packs[_headN]?['items'] as List?)?.length) ?? 0;
          if (c < 30 && _headN > 1) await _bring(_headN - 1);
          _lay();
        }
      }
    } catch (_) {}
    _syncing = false;
    notifyListeners();
  }
}
