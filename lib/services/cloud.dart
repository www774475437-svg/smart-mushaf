import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;

import 'package:shared_preferences/shared_preferences.dart';

import 'push.dart';
import 'dev_waits.dart';
import 'durar_store.dart';
import 'store.dart';
import 'refs.dart';
import 'umrah_list.dart';
import 'readers.dart';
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
const Map<String, String> kModPerms = {'del': 'حذف رسائل المنتدى', 'ban': 'إيقاف الأعضاء ورفع الإيقاف', 'rep': 'رؤية البلاغات', 'face': 'مراجعة صور الحسابات'};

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

  static bool get onApple => !kIsWeb && (defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.macOS);

  bool ready = false, busy = false;
  User? user;
  Future<void>? _starting;

  FirebaseFirestore get _db => FirebaseFirestore.instance;
  bool get signedIn => ready && user != null;
  String get uid => user?.uid ?? '';
  String get email => user?.email ?? '';

  /// One who joined the contest by one press and has no account: the service gives his copy of the app a
  /// place of its own, with no name and no mail. Everywhere but in the contest he is as one not signed in.
  User? guest;

  /// Whose place in the contest is it: his account's, or that of his copy of the app.
  String get part => signedIn ? uid : (ready ? guest?.uid ?? '' : '');

  /// Makes the place of one who has no account, once. False when it could not be made.
  Future<bool> asGuest() async {
    await init();
    if (!ready) return false;
    final now = FirebaseAuth.instance.currentUser;
    if (now != null) {
      if (now.isAnonymous) guest = now;
      return true;
    }
    try {
      final c = await FirebaseAuth.instance.signInAnonymously().timeout(const Duration(seconds: 20));
      guest = c.user;
      notifyListeners();
      return guest != null;
    } catch (_) {
      return false;
    }
  }

  /// One who joined without an account enters with one now: the account is tied to the place he has, so
  /// nothing of his is lost. False when that account has a place of its own already (then he enters with it).
  Future<bool> _tie(Future<UserCredential> Function(User u) link) async {
    final u = FirebaseAuth.instance.currentUser;
    if (u == null || !u.isAnonymous) return false;
    try {
      await link(u);
      await FirebaseAuth.instance.currentUser?.reload();
      final n = FirebaseAuth.instance.currentUser;
      if (n == null || n.isAnonymous) return false;
      await n.getIdToken(true);
      guest = null;
      // the service says nothing of itself when an account is tied to a place
      unawaited(_onUser(n));
      return true;
    } on FirebaseAuthException catch (e) {
      if (const {'credential-already-in-use', 'email-already-in-use', 'account-exists-with-different-credential', 'provider-already-linked'}.contains(e.code)) {
        _taken = e.credential;
        return false;
      }
      rethrow;
    }
  }

  AuthCredential? _taken;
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
  /// The forum is hidden from the readers until the developer shows it (he asked that this be its first state).
  bool get forumHidden => config['forumOn'] != true;

  /// Shows the forum to the readers or hides it ('hidden' is what the older versions read).
  Future<void> showForum(bool on) => setConfig({'forumOn': on, 'hidden': !on});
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
      _arenaFrom(config);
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

  // ------------------------------------------------ «ميدان الحفظ» begun anew by the developer
  /// What the developer set: the day the arena began anew and the name of that beginning. Kept on the
  /// phone as well, so that the day's page is right before the internet answers.
  void _arenaFrom(Map<String, dynamic> c) {
    final st = (c['arStart'] as num?)?.toInt() ?? 0, gen = (c['arGen'] as num?)?.toInt() ?? 0;
    final on = gen > 0 && st > kArenaStart && st <= arenaDay() + 1;
    final s = on ? st : kArenaStart, g = on ? gen : 0;
    if (s == arenaStart && g == arenaGen) return;
    arenaStart = s;
    arenaGen = g;
    _dayDocAt = 0;
    SharedPreferences.getInstance().then((p) {
      p.setInt('arStart', s);
      p.setInt('arGen', g);
    }).catchError((_) {});
    arenaLoad(force: true);
  }

  /// Called once as the app opens: what this phone was last told about the arena's beginning.
  static Future<void> arenaRecall() async {
    try {
      final p = await SharedPreferences.getInstance();
      final s = p.getInt('arStart') ?? kArenaStart, g = p.getInt('arGen') ?? 0;
      if (g > 0 && s > kArenaStart && s <= arenaDay() + 1) {
        arenaStart = s;
        arenaGen = g;
      }
    } catch (_) {}
  }

  /// The developer's word to those who took part before, shown once after the arena begins anew (empty: none).
  String get arenaMsg => '${config['arMsg'] ?? ''}'.trim();

  /// A field of the day's document as this beginning of the arena names it: the first beginning keeps
  /// the plain names, which the older versions go on reading and writing; a new one has its own.
  String _ak(String k) => arenaGen == 0 ? k : '$k$arenaGen';

  /// The developer begins the arena anew: today's page is page 1, and the best of the day are counted afresh.
  Future<bool> arenaRestart(String msg) async {
    if (!isDev) return false;
    try {
      final c = {'arStart': arenaDay(), 'arGen': DateTime.now().millisecondsSinceEpoch ~/ 1000, 'arMsg': msg.trim()};
      await _db.collection('config').doc('main').set(c, SetOptions(merge: true));
      return true;
    } catch (_) {
      return false;
    }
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
    final place = !signedIn && part.isNotEmpty && who == part;
    if (!signedIn && !place) return 'ادخل بحسابك أولًا.';
    final mine = place || who == uid;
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

  /// Firebase alone, without the accounts and the watching of «درر»: for the count of «الأجر بالنشر».
  static Future<bool>? _core;
  static Future<bool> core() => _core ??= () async {
        try {
          if (Firebase.apps.isEmpty) await Firebase.initializeApp(options: kIsWeb ? _web : (onApple ? _ios : _android));
          return true;
        } catch (_) {
          return false;
        }
      }();

  Future<void> _init() async {
    try {
      if (!await core()) throw Exception('firebase');
      ready = true;
      facesLocal();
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
    if (u != null && u.isAnonymous) {
      guest = u;
      user = null;
      notifyListeners();
      return;
    }
    guest = null;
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
        if (!await _tie((u) => u.linkWithPopup(GoogleAuthProvider()..setCustomParameters({'prompt': 'select_account'})))) {
          final t = _taken;
          _taken = null;
          t != null ? await FirebaseAuth.instance.signInWithCredential(t) : await FirebaseAuth.instance.signInWithPopup(GoogleAuthProvider()..setCustomParameters({'prompt': 'select_account'}));
        }
      } else {
        final g = GoogleSignIn(clientId: onApple ? _iosClient : null, serverClientId: _webClient, scopes: const ['email']);
        try {
          await g.signOut();
        } catch (_) {}
        final acc = await g.signIn();
        if (acc == null) return 'أُلغي الدخول.';
        final a = await acc.authentication;
        final cred = GoogleAuthProvider.credential(idToken: a.idToken, accessToken: a.accessToken);
        if (!await _tie((u) => u.linkWithCredential(cred))) {
          _taken = null;
          await FirebaseAuth.instance.signInWithCredential(cred);
        }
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

  /// Entry with the Apple account (iPhone, iPad, Mac). Returns an Arabic error text, or null when signed in.
  Future<String?> signInApple() async {
    await init();
    if (!ready) return 'تعذّر الاتصال بالخادم. تحقّق من الإنترنت ثم أعد المحاولة.';
    busy = true;
    notifyListeners();
    try {
      AppleAuthProvider apple() => AppleAuthProvider()
        ..addScope('email')
        ..addScope('name');
      if (!await _tie((u) => u.linkWithProvider(apple()))) {
        final t = _taken;
        _taken = null;
        var inn = false;
        if (t != null) {
          try {
            await FirebaseAuth.instance.signInWithCredential(t);
            inn = true;
          } catch (_) {}
        }
        if (!inn) await FirebaseAuth.instance.signInWithProvider(apple());
      }
      user = FirebaseAuth.instance.currentUser;
      return user == null ? 'لم يكتمل الدخول.' : null;
    } catch (e) {
      final t = '$e'.toLowerCase();
      if (t.contains('cancel') || t.contains('1001')) return 'أُلغي الدخول.';
      return 'تعذّر الدخول بحساب أبل.\n$e';
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  bool get _viaApple => user?.providerData.any((x) => x.providerId == 'apple.com') ?? false;

  /// Tells the moderators about a quote that should not be in «درر».
  Future<void> reportDurra(Durra d, String why) async {
    if (!signedIn) return;
    try {
      await _db.collection('reports').add({
        'msg': 'durra:${d.cid.isNotEmpty ? d.cid : d.id}',
        'text': '${why.isEmpty ? '' : '[$why] '}${d.text}',
        'by': d.by,
        'of': d.uid,
        'from': uid,
        'fromName': DurarStore.I.shownName,
        'at': DateTime.now().millisecondsSinceEpoch
      });
    } catch (_) {}
  }

  /// Deletes his account and what it holds: his quotes, his name and picture, his backup.
  /// Returns an Arabic error text, or null when the account is gone.
  Future<String?> deleteAccount() async {
    final u = user;
    if (u == null) return 'لست داخلًا بحساب.';
    busy = true;
    notifyListeners();
    try {
      // Apple and Google both ask that he proves it is him just before the account goes
      String? code;
      try {
        if (_viaApple) {
          final c = await u.reauthenticateWithProvider(AppleAuthProvider());
          code = c.additionalUserInfo?.authorizationCode;
        } else if (kIsWeb) {
          await u.reauthenticateWithPopup(GoogleAuthProvider());
        } else {
          final g = GoogleSignIn(clientId: onApple ? _iosClient : null, serverClientId: _webClient, scopes: const ['email']);
          final acc = await g.signIn();
          if (acc == null) return 'أُلغي الحذف.';
          final a = await acc.authentication;
          await u.reauthenticateWithCredential(GoogleAuthProvider.credential(idToken: a.idToken, accessToken: a.accessToken));
        }
      } catch (e) {
        final t = '$e'.toLowerCase();
        if (t.contains('cancel') || t.contains('1001')) return 'أُلغي الحذف.';
        return 'تعذّر التحقق من حسابك، فلم يُحذف شيء.\n$e';
      }
      final id = u.uid;
      for (final d in [...DurarStore.I.all.where((d) => d.mine && d.cid.isNotEmpty)]) {
        await remove(d);
      }
      // his line leaves the list of names all read, while his place is still his
      await UmrahList.left(id).timeout(const Duration(seconds: 10), onTimeout: () {});
      for (final ref in [
        _db.collection('faceReq').doc(id),
        _db.collection('private').doc(id).collection('data').doc('main'),
        _db.collection('inbox').doc(id),
        _db.collection('users').doc(id),
        // his place in the contest goes with his account
        _db.collection('umrah').doc(id),
        _db.collection('umrahPts').doc(id),
        _db.collection('umrahSeat').doc(id),
      ]) {
        try {
          await ref.delete();
        } catch (_) {}
      }
      if (code != null) {
        try {
          await FirebaseAuth.instance.revokeTokenWithAuthorizationCode(code);
        } catch (_) {}
      }
      await Refs.forget();
      await Readers.forget();
      await u.delete();
      try {
        if (!kIsWeb) await GoogleSignIn().signOut();
      } catch (_) {}
      user = null;
      DurarStore.I.forgetAccount();
      return null;
    } catch (e) {
      return 'تعذّر حذف الحساب. تحقّق من الإنترنت ثم أعد المحاولة.\n$e';
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  /// «القرآن كروما» inside this app: the reader who is signed in here enters there with the same account.
  /// The proof of his account goes to Chroma's own server only, which checks it and answers with an entry to his
  /// account in Chroma; the editor's page is given that entry and nothing of the account here.
  /// [have] is the account the page is already in: the same one is not entered again.
  static const _chromaSso = 'https://quran-align.www774475437.workers.dev/v/sso';
  Future<Map<String, Object>> chromaEntry({String have = ''}) async {
    try {
      await init().timeout(const Duration(seconds: 12));
      if (!ready) return {'error': 'net'};
      // the first word of the account service: before it, «no account» would only mean «not known yet»
      final u = await FirebaseAuth.instance.authStateChanges().first.timeout(const Duration(seconds: 8));
      if (u == null || u.isAnonymous) return {'out': true};
      if (have == u.uid) return {'who': u.uid};
      final t = await u.getIdToken().timeout(const Duration(seconds: 12));
      final own = DurarStore.I.name.trim();
      final r = await http
          .post(Uri.parse(_chromaSso),
              headers: {'authorization': 'Bearer $t', 'content-type': 'application/json'}, body: jsonEncode({if (own.isNotEmpty) 'name': own}))
          .timeout(const Duration(seconds: 15));
      final d = jsonDecode(utf8.decode(r.bodyBytes));
      final k = d is Map ? d['token'] : null;
      if (r.statusCode == 200 && k is String && k.isNotEmpty) return {'who': u.uid, 'token': k};
      return {'error': d is Map && d['error'] == 'disabled' ? 'disabled' : 'server'};
    } catch (_) {
      return {'error': 'net'};
    }
  }

  Future<void> signOut() async {
    try {
      // this phone no longer hears what is sent to the account he leaves
      await Push.forget();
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
        name = isOwner ? ownerName : (s.name.trim().isNotEmpty ? s.name.trim() : _shown());
        if (name.length > 40) name = name.substring(0, 40);
        if (name.isEmpty) name = 'قارئ';
        await ref.set({'name': name, 'at': DateTime.now().millisecondsSinceEpoch}, SetOptions(merge: true));
      }
      if (name != s.name) s.setName(name, fromCloud: true);
      // his own number of seven digits, by which a friend finds him
      myNo = (d.data()?['no'] as num?)?.toInt() ?? 0;
      if (myNo == 0) {
        final r = math.Random();
        for (var i = 0; i < 4 && myNo == 0; i++) {
          final n = 1000000 + r.nextInt(9000000);
          final had = await _db.collection('users').where('no', isEqualTo: n).limit(1).get();
          if (had.docs.isEmpty) {
            await ref.set({'no': n}, SetOptions(merge: true));
            myNo = n;
          }
        }
      }
      notifyListeners();
      // the readers he follows come back with his account
      final f = await ref.collection('follows').limit(300).get();
      s.mergeFollows([for (final x in f.docs) '${x.data()['name'] ?? ''}']);
    } catch (_) {}
  }

  /// The name his account carries (where the account was tied to a place, only the account's own part has it).
  String _shown() {
    final a = (user?.displayName ?? '').trim();
    if (a.isNotEmpty) return a;
    for (final x in user?.providerData ?? const <UserInfo>[]) {
      final n = (x.displayName ?? '').trim();
      if (n.isNotEmpty) return n;
    }
    return '';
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
        if (d.qw.isNotEmpty) 'qw': d.qw,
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
      // that he saw the developer's notice goes with the day's one write, never alone
      if (_ntPend.isNotEmpty) 'nt': {_ntPend: FieldValue.increment(1)},
    };
  }

  void _actDone() {
    UseTime.I.markSent(UseTime.I.day);
    if (_ntPend.isNotEmpty) {
      _ntPend = '';
      SharedPreferences.getInstance().then((p) => p.remove('ntPend'));
    }
    _stats();
  }

  /// His lifetime totals on his own page, for him and for whoever opens it.
  Future<void> _stats() async {
    if (!signedIn) return;
    try {
      final p = await SharedPreferences.getInstance();
      await _db.collection('users').doc(uid).set({
        'st': {...UseTime.I.totals, 'win': p.getInt('x_arWins') ?? 0, 'cw': chWon, 'cl': chLost, 'pg': UserStore.I.dayPages.values.fold<int>(0, (a, b) => a + b)}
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
      // nobody yet today: the stand shows the three of yesterday (one more read, once a day)
      if (arenaTop.isEmpty && _lastDay != d) {
        final y = (await _dayRef(d - 1).get()).data();
        _last = [for (final e in ((y ?? const {})[_ak('top')] as List? ?? const []).take(3)) Map<String, dynamic>.from(e as Map)];
        _lastDay = d;
        if (_last.isNotEmpty) notifyListeners();
      }
    } catch (_) {}
  }

  List<Map<String, dynamic>> _last = const [];
  int _lastDay = -1;

  /// For the pictures of a test.
  static List<Map<String, dynamic>>? peekLast;

  /// The three best of yesterday's page, where they are known.
  List<Map<String, dynamic>> get arenaYesterday => peekLast ?? (_lastDay == arenaDay() ? _last : const []);

  /// The best of today, in order: the higher share first, then the fewer tries, then who came first.
  /// For the pictures of a test: the best of the day as given.
  static List<Map<String, dynamic>>? peekTop;
  List<Map<String, dynamic>> get arenaTop => peekTop ??
      (_dayDocDay == arenaDay() ? [for (final e in (dayDoc[_ak('top')] as List? ?? const [])) Map<String, dynamic>.from(e as Map)] : []);
  int get arenaCount => _dayDocDay == arenaDay() ? ((dayDoc[_ak('c')] as num?)?.toInt() ?? 0) : 0;

  /// A past day of the arena, as its paper keeps it: how many mastered its page, and its leaders. Null when the day
  /// could not be read. (A day before the arena was begun anew keeps its numbers under that beginning's own names.)
  Future<(int, List<Map<String, dynamic>>)?> arenaDayOf(int d) async {
    try {
      final m = (await _dayRef(d).get()).data() ?? const <String, dynamic>{};
      var c = 0;
      var top = const <Map<String, dynamic>>[];
      for (final e in m.entries) {
        final k = e.key;
        if (RegExp(r'^c\d*$').hasMatch(k) && e.value is num && (e.value as num) > c) c = (e.value as num).toInt();
        if (RegExp(r'^top\d*$').hasMatch(k) && e.value is List && (e.value as List).length > top.length) {
          top = [for (final x in e.value as List) if (x is Map) Map<String, dynamic>.from(x)];
        }
      }
      return (c, top);
    } catch (_) {
      return null;
    }
  }

  /// How many names the day's list keeps: the three on the stand and a hundred after them.
  static const int kArenaKeep = 103;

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
        final top = [for (final e in (m[_ak('top')] as List? ?? const [])) Map<String, dynamic>.from(e as Map)];
        top.removeWhere((e) => e['u'] == uid);
        top.add({'u': uid, 'n': name.length > 40 ? name.substring(0, 40) : name, 'p': pct, 'a': tries, 't': DateTime.now().millisecondsSinceEpoch});
        top.sort(_order);
        tx.set(ref, {
          _ak('page'): arenaPage(d),
          _ak('top'): top.length > kArenaKeep ? top.sublist(0, kArenaKeep) : top,
          if (first) _ak('c'): FieldValue.increment(1),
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
  /// The developer's numbers, each counted by the server itself (a thousand records cost one read):
  /// who signed up, and when; the quotes, the forum, the messages waiting, the reports.
  /// How many numbers [devCounts] brings when none of them fails.
  static const int devCountsLen = 10;
  Future<Map<String, int>> devCounts() async {
    final now = DateTime.now();
    final day0 = DateTime(now.year, now.month, now.day).millisecondsSinceEpoch;
    final week0 = now.subtract(const Duration(days: 7)).millisecondsSinceEpoch;
    final month0 = DateTime(now.year, now.month, 1).millisecondsSinceEpoch;
    final out = <String, int>{};
    Future<void> c(String k, Query<Map<String, dynamic>> q) async {
      try {
        out[k] = (await q.count().get()).count ?? 0;
      } catch (_) {}
    }

    final users = _db.collection('users');
    await Future.wait([
      c('users', users),
      c('uDay', users.where('at', isGreaterThanOrEqualTo: day0)),
      c('uWeek', users.where('at', isGreaterThanOrEqualTo: week0)),
      c('uMonth', users.where('at', isGreaterThanOrEqualTo: month0)),
      c('durar', _db.collection('durar')),
      c('dDay', _db.collection('durar').where('at', isGreaterThanOrEqualTo: day0)),
      c('forum', _db.collection('forum')),
      c('fDay', _db.collection('forum').where('at', isGreaterThanOrEqualTo: day0)),
      // the readers' talks, not the challenges' papers (which carry no such word, so the number was always a nought)
      DevWaits.talks().then((l) {
        if (l != null) out['inbox'] = l.length;
      }),
      c('reports', _db.collection('reports')),
    ]);
    return out;
  }

  /// The last [n] days' totals, oldest first, for the developer's chart.
  Future<List<Map<String, int>>> devDays(int n) async {
    final d = arenaDay();
    return Future.wait([for (var i = n - 1; i >= 0; i--) devDay(d - i)]);
  }

  Future<Map<String, int>> devDay(int d) async {
    try {
      final m = (await _dayRef(d).get()).data() ?? {};
      int v(String k) => (m[k] as num?)?.toInt() ?? 0;
      return {'act': v('act'), 'rd': v('rd'), 'ls': v('ls'), 'ts': v('ts'), 'c': v('c') + (arenaGen == 0 ? 0 : v(_ak('c')))};
    } catch (_) {
      return {};
    }
  }


  // ------------------------------------------------------------ what the developer lays over «درر»
  //
  // All of it lives in the one document everyone already listens to (config/main), so none of it
  // costs a reader another read: his corrections of a quote, what he hid, what he pinned, the
  // question of the week, the limits of the challenges, and the record of what he did.

  Map get _edits => config['edits'] as Map? ?? const {};
  bool isEdited(Durra d) => d.cid.isNotEmpty && _edits[d.cid] != null;
  String textOf(Durra d) => d.cid.isEmpty ? d.text : '${_edits[d.cid] ?? d.text}';
  bool isHidden(Durra d) => d.cid.isNotEmpty && (config['hide'] as Map?)?[d.cid] == true;

  /// What is pinned on top of «درر»: {id} a quote, or {text} his own word; with {note} above it.
  Map<String, dynamic>? get pin => config['pin'] is Map ? Map<String, dynamic>.from(config['pin'] as Map) : null;

  /// The question of the week: {q, id}.
  Map<String, dynamic>? get qow => config['qow'] is Map && '${(config['qow'] as Map)['q'] ?? ''}'.isNotEmpty ? Map<String, dynamic>.from(config['qow'] as Map) : null;

  int get chMax => (config['chMax'] as num?)?.toInt() ?? 10;

  /// How many challenges this reader may send a day: his own grant while it lasts, else everyone's.
  int chLimitOf(String who) {
    final per = (config['chPer'] as Map?)?[who];
    if (per is Map) {
      final u = (per['u'] as num?)?.toInt() ?? 0;
      if (u == 0 || u > DateTime.now().millisecondsSinceEpoch) return (per['n'] as num?)?.toInt() ?? chMax;
    }
    return chMax;
  }

  List<Map<String, dynamic>> _list(String k) => [for (final e in (config[k] as List? ?? const [])) Map<String, dynamic>.from(e as Map)];
  List<Map<String, dynamic>> get devLog => _list('log');

  // The backgrounds of «المشاهدة» the developer adds for everyone. Their list lives in the shared
  // settings; each picture is one document of its own (in durarPack), fetched once and kept.
  List<Map<String, dynamic>> get wbg => _list('wbg');

  /// Adds a picture for everyone. Returns an Arabic error text, or null when added.
  Future<String?> wbgAddImage(Uint8List bytes, String name) async {
    if (!isDev) return 'هذه لحساب المطوّر وحده.';
    if (bytes.length > 700000) return 'الصورة كبيرة. اختر صورة أصغر.';
    final id = '${DateTime.now().millisecondsSinceEpoch}';
    try {
      await _db.collection('durarPack').doc('bg_$id').set({'p': base64Encode(bytes), 'at': DateTime.now().millisecondsSinceEpoch});
      await _db.collection('config').doc('main').set({
        'wbg': [...wbg, {'id': id, 't': 'img', 'n': name}]
      }, SetOptions(merge: true));
      return null;
    } catch (_) {
      return 'تعذّرت الإضافة. تأكد من الاتصال بالإنترنت.';
    }
  }

  /// Adds a looping video for everyone by its direct link.
  Future<String?> wbgAddVideo(String url, String name) async {
    if (!isDev) return 'هذه لحساب المطوّر وحده.';
    final u = url.trim();
    if (!u.startsWith('https://')) return 'ضع رابطًا مباشرًا للفيديو يبدأ بـ https';
    try {
      await _db.collection('config').doc('main').set({
        'wbg': [...wbg, {'id': '${DateTime.now().millisecondsSinceEpoch}', 't': 'vid', 'n': name, 'u': u}]
      }, SetOptions(merge: true));
      return null;
    } catch (_) {
      return 'تعذّرت الإضافة. تأكد من الاتصال بالإنترنت.';
    }
  }

  Future<void> wbgRemove(String id) async {
    if (!isDev) return;
    try {
      await _db.collection('config').doc('main').set({
        'wbg': [for (final e in wbg) if ('${e['id']}' != id) e]
      }, SetOptions(merge: true));
      await _db.collection('durarPack').doc('bg_$id').delete();
    } catch (_) {}
  }

  Future<Uint8List?> wbgBytes(String id) async {
    if (!ready) return null;
    try {
      final d = await _db.collection('durarPack').doc('bg_$id').get();
      final p = d.data()?['p'];
      return p is String && p.isNotEmpty ? base64Decode(p) : null;
    } catch (_) {
      return null;
    }
  }
  List<Map<String, dynamic>> get annLog => _list('ann');

  /// One more line in the record of what the developer did (the last 80 are kept).
  Future<void> _logAdd(String what) async {
    final l = devLog..add({'t': what, 'at': DateTime.now().millisecondsSinceEpoch});
    await setConfig({'log': l.length > 80 ? l.sublist(l.length - 80) : l});
  }

  Future<void> devEdit(Durra d, String? text) async {
    if (!isDev || d.cid.isEmpty) return;
    await setConfig({
      'edits': {d.cid: text == null || text.trim().isEmpty || text.trim() == d.text ? FieldValue.delete() : text.trim()}
    });
    await _logAdd('عدّل درّة ${d.by}');
  }

  Future<void> devHide(Durra d, bool on) async {
    if (!isDev || d.cid.isEmpty) return;
    await setConfig({
      'hide': {d.cid: on ? true : FieldValue.delete()}
    });
    await _logAdd('${on ? 'أخفى' : 'أظهر'} درّة ${d.by}');
  }

  Future<void> devPin({Durra? d, String text = '', String note = ''}) async {
    if (!isDev) return;
    if (d == null && text.trim().isEmpty) {
      await setConfig({'pin': FieldValue.delete()});
      await _logAdd('أزال المثبّت');
      return;
    }
    await setConfig({
      'pin': {if (d != null) 'id': d.cid, if (d == null) 'text': text.trim(), 'note': note.trim(), 'at': DateTime.now().millisecondsSinceEpoch}
    });
    await _logAdd(d != null ? 'ثبّت درّة ${d.by}' : 'ثبّت كلمة منه');
  }

  Future<void> devQow(String q) async {
    if (!isDev) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    await setConfig({'qow': q.trim().isEmpty ? FieldValue.delete() : {'q': q.trim(), 'id': 'q$now', 'at': now}});
    await _logAdd(q.trim().isEmpty ? 'أغلق سؤال الأسبوع' : 'طرح سؤال الأسبوع');
  }

  /// The notice for everyone, kept in the record of notices with its time.
  Future<void> announce(String text) async {
    if (!isDev) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    final t = text.trim();
    final l = annLog;
    if (t.isNotEmpty) l.add({'t': t, 'id': 'n$now', 'at': now});
    await setConfig({'notice': t, 'noticeId': t.isEmpty ? '' : 'n$now', 'ann': l.length > 40 ? l.sublist(l.length - 40) : l});
  }

  String _ntPend = '';

  /// Called when the notice is shown to this reader: counted once, with his day's write.
  Future<void> noticeSeen() async {
    final id = '${config['noticeId'] ?? ''}';
    if (id.isEmpty) return;
    final p = await SharedPreferences.getInstance();
    if (p.getString('ntSeen') == id) {
      _ntPend = p.getString('ntPend') ?? '';
      return;
    }
    p.setString('ntSeen', id);
    p.setString('ntPend', id);
    _ntPend = id;
  }

  /// For the developer: how many saw each notice, from the documents of the last days (one read a day).
  Future<Map<String, int>> noticeOpens({int days = 3}) async {
    final out = <String, int>{};
    try {
      for (var i = 0; i < days; i++) {
        final m = (await _dayRef(arenaDay() - i).get()).data()?['nt'] as Map?;
        for (final e in (m ?? const {}).entries) {
          out['${e.key}'] = (out['${e.key}'] ?? 0) + ((e.value as num?)?.toInt() ?? 0);
        }
      }
    } catch (_) {}
    return out;
  }

  Future<void> chSetMax(int n) async {
    await setConfig({'chMax': n});
    await _logAdd('جعل حدّ التحديات $n في اليوم');
  }

  /// A reader's own limit: [n] a day until [until] (0: always); null takes it back.
  Future<void> chGrant(String who, String name, int? n, {int until = 0}) async {
    if (!isDev || who.isEmpty) return;
    await setConfig({
      'chPer': {who: n == null ? FieldValue.delete() : {'n': n, 'u': until, 'name': name}}
    });
    await _logAdd(n == null ? 'أعاد $name إلى الحدّ العام' : 'أعطى $name $n تحديات في اليوم');
  }

  Future<void> chArchive(String who, bool on) async {
    if (!isDev || who.isEmpty) return;
    await setConfig({'chArch': on ? FieldValue.arrayUnion([who]) : FieldValue.arrayRemove([who])});
  }

  bool chArchived(String who) => (config['chArch'] as List?)?.contains(who) ?? false;

  /// A reader asks the developer for more challenges a day.
  Future<String?> chAskMore() async {
    if (!signedIn) return 'ادخل بحسابك أولًا.';
    try {
      await _db.collection('reports').add({'type': 'chreq', 'from': uid, 'fromName': DurarStore.I.shownName, 'no': myNo, 'at': DateTime.now().millisecondsSinceEpoch});
      return null;
    } catch (_) {
      return 'تعذّر إرسال الطلب. تحقّق من الإنترنت.';
    }
  }

  // ------------------------------------------------------------ a challenge between two friends
  //
  // inbox/{uid} is one document: what reached this reader (a challenge, or the answer to one of
  // his). The sender recites first and his result travels inside the challenge; the friend reads
  // his inbox (one read), recites, and his answer is one write into the sender's inbox. Neither
  // is shown the other's result before he has recited himself.

  int myNo = 0;
  int chWon = 0, chLost = 0;
  List<Map<String, dynamic>> inbox = [];
  int _inboxAt = 0;

  // ---- the readers' pictures. A reader sends a small picture; it waits until the developer or a
  // moderator accepts it; the accepted ones live together in one document, read again only when
  // its number changes (the number travels with the head of the packs, which is read anyway).

  /// The accepted pictures, by the name over the quotes.
  Map<String, Uint8List> faces = {};

  /// His own picture as he chose it, and whether it still waits to be looked at.
  Uint8List? myFace;
  bool facePending = false;
  int _facesV = -1;
  bool _facesLoaded = false;

  DocumentReference<Map<String, dynamic>> get _facesRef => _db.collection('durarPack').doc('faces');

  void _facesTake(Map<String, dynamic> m) {
    final out = <String, Uint8List>{};
    m.forEach((k, v) {
      try {
        if (v is Map && '${v['n'] ?? ''}'.isNotEmpty) out['${v['n']}'] = base64Decode('${v['p']}');
      } catch (_) {}
    });
    faces = out;
  }

  Future<void> facesLocal() async {
    if (_facesLoaded) return;
    _facesLoaded = true;
    try {
      final p = await SharedPreferences.getInstance();
      _facesV = p.getInt('facesV') ?? -1;
      _facesTake(Map<String, dynamic>.from(jsonDecode(p.getString('facesJson') ?? '{}') as Map));
      final mine = p.getString('myFace') ?? '';
      if (mine.isNotEmpty) myFace = base64Decode(mine);
      facePending = p.getBool('facePending') ?? false;
      notifyListeners();
    } catch (_) {}
  }

  /// Called with the number kept in the head of the packs: one read, and only when it changed.
  Future<void> _facesCheck(int v) async {
    await facesLocal();
    if (v == _facesV) return;
    try {
      final m = (await _facesRef.get()).data() ?? {};
      _facesTake(m);
      _facesV = v;
      final p = await SharedPreferences.getInstance();
      p.setInt('facesV', v);
      p.setString('facesJson', jsonEncode(m));
      // his own picture was looked at: accepted, or not
      if (facePending && signedIn) {
        final got = m[uid];
        if (got is Map) {
          facePending = false;
          myFace = base64Decode('${got['p']}');
          p.setBool('facePending', false);
          p.setString('myFace', '${got['p']}');
        }
      }
      notifyListeners();
    } catch (_) {}
  }

  /// The picture of a name: his own as he chose it, or the accepted one of another.
  Uint8List? faceOf(String name) => (myFace != null && DurarStore.I.isMe(name)) ? myFace : faces[name];

  /// Sends his picture to be looked at. Returns an Arabic error text, or null when sent.
  Future<String?> faceSend(Uint8List bytes) async {
    if (!signedIn) return 'ادخل بحسابك أولًا.';
    if (bytes.length > 30000) return 'الصورة كبيرة. اختر صورة أخرى أو قصّها.';
    final b = base64Encode(bytes);
    try {
      await _db.collection('faceReq').doc(uid).set({'p': b, 'n': DurarStore.I.shownName, 'at': DateTime.now().millisecondsSinceEpoch});
      myFace = bytes;
      facePending = true;
      final p = await SharedPreferences.getInstance();
      p.setString('myFace', b);
      p.setBool('facePending', true);
      notifyListeners();
      return null;
    } catch (_) {
      return 'تعذّر إرسال الصورة. تأكد من الاتصال ثم أعد المحاولة.';
    }
  }

  /// Takes his picture away, from his phone and from everyone.
  Future<void> faceDrop() async {
    myFace = null;
    facePending = false;
    final p = await SharedPreferences.getInstance();
    p.remove('myFace');
    p.setBool('facePending', false);
    notifyListeners();
    if (!signedIn) return;
    try {
      await _db.collection('faceReq').doc(uid).delete();
    } catch (_) {}
    try {
      await _facesRef.set({uid: FieldValue.delete()}, SetOptions(merge: true));
      await _head.set({'fv': FieldValue.increment(1)}, SetOptions(merge: true));
    } catch (_) {}
  }

  /// The pictures waiting to be looked at (one read for all of them).
  Future<List<Map<String, dynamic>>> faceReqs() async {
    try {
      final q = await _db.collection('faceReq').orderBy('at').limit(60).get();
      return [for (final d in q.docs) {...d.data(), 'uid': d.id}];
    } catch (_) {
      return [];
    }
  }

  /// Accepts a waiting picture (it shows to everyone at their next visit) or refuses it.
  Future<bool> faceJudge(Map<String, dynamic> r, bool ok, {String why = ''}) async {
    if (!can('face')) return false;
    try {
      if (ok) {
        await _facesRef.set({
          '${r['uid']}': {'n': r['n'], 'p': r['p']}
        }, SetOptions(merge: true));
        await _head.set({'fv': FieldValue.increment(1)}, SetOptions(merge: true));
      }
      await _db.collection('faceReq').doc('${r['uid']}').delete();
      _logAdd('${ok ? 'قبل' : 'رفض'} صورة ${r['n']}');
      // refused with a word: its owner is told why, behind his bell and on his phone's screen (asked 2027-01-02)
      if (!ok && why.trim().isNotEmpty) await tell('${r['uid']}', 'لم تُقبل صورة حسابك', why.trim());
      return true;
    } catch (_) {
      return false;
    }
  }

  /// A word for one reader alone, from the developer or one he allowed: it stands behind his bell (his inbox, the
  /// paper the challenges reach him by, so no rule is added), and goes to his phone's screen where the site can send.
  Future<bool> tell(String who, String title, String text) async {
    if (!isMod || who.isEmpty || title.trim().isEmpty) return false;
    try {
      final now = DateTime.now().millisecondsSinceEpoch;
      await _inboxOf(who).set({
        'items': FieldValue.arrayUnion([
          {'k': 'note', 'id': 'n$now', 't': title.trim(), 'x': text.trim().length > 300 ? text.trim().substring(0, 300) : text.trim(), 'at': now}
        ])
      }, SetOptions(merge: true)).timeout(const Duration(seconds: 12));
      // the phone's screen is the developer's alone to reach; a failure there leaves the bell's word in place
      if (isDev) unawaited(Push.toUser(who, title: title.trim(), body: text.trim(), to: 'bell'));
      return true;
    } catch (_) {
      return false;
    }
  }

  /// What he sent and what was settled, kept on the phone: {id, n, r, p, op, at, out}.
  List<Map<String, dynamic>> chHist = [];

  DocumentReference<Map<String, dynamic>> _inboxOf(String who) => _db.collection('inbox').doc(who);

  Future<void> _chLoadLocal() async {
    final p = await SharedPreferences.getInstance();
    try {
      chHist = [for (final e in jsonDecode(p.getString('chHist') ?? '[]') as List) Map<String, dynamic>.from(e as Map)];
    } catch (_) {}
    _count();
  }

  void _count() {
    chWon = chHist.where((e) => e['op'] != null && (e['p'] as num) > (e['op'] as num)).length;
    chLost = chHist.where((e) => e['op'] != null && (e['p'] as num) < (e['op'] as num)).length;
  }

  Future<void> _chSave() async {
    if (chHist.length > 120) chHist = chHist.sublist(0, 120);
    _count();
    final p = await SharedPreferences.getInstance();
    p.setString('chHist', jsonEncode(chHist));
    notifyListeners();
  }

  /// How many challenges he sent today, and whether he may send another.
  Future<int> chSentToday() async {
    final p = await SharedPreferences.getInstance();
    return p.getInt('chDay') == arenaDay() ? (p.getInt('chN') ?? 0) : 0;
  }

  /// Finds readers by the seven digits or by the beginning of the name.
  Future<List<Map<String, dynamic>>> findReaders(String q) async {
    final t = q.trim();
    if (!ready || t.isEmpty) return [];
    try {
      final col = _db.collection('users');
      final n = int.tryParse(t);
      final r = (n != null && t.length == 7)
          ? await col.where('no', isEqualTo: n).limit(1).get()
          : await col.orderBy('name').startAt([t]).endAt(['$t']).limit(8).get();
      return [
        for (final d in r.docs)
          if (d.id != uid) {'u': d.id, 'n': '${d.data()['name'] ?? ''}', 'no': (d.data()['no'] as num?)?.toInt() ?? 0}
      ];
    } catch (_) {
      return [];
    }
  }

  /// Sends a challenge with his own result inside it. Returns an Arabic error text, or null.
  Future<String?> chSend(String to, String toName, Map<String, dynamic> range, int pct, int tries) async {
    if (!signedIn) return 'ادخل بحسابك أولًا.';
    if (banned) return 'حسابك موقوف.';
    final now = DateTime.now().millisecondsSinceEpoch;
    final id = '${uid.substring(0, 6)}$now';
    final item = {'k': 'ch', 'id': id, 'f': uid, 'fn': DurarStore.I.shownName, 'no': myNo, 'r': range, 'p': pct, 'a': tries, 'at': now};
    try {
      await _inboxOf(to).set({'items': FieldValue.arrayUnion([item])}, SetOptions(merge: true));
    } on FirebaseException catch (e) {
      return e.code == 'permission-denied' ? 'التحديات لم تُفتح بعد. تُفتح قريبًا.' : 'تعذّر الإرسال. تحقّق من الإنترنت.';
    } catch (_) {
      return 'تعذّر الإرسال. تحقّق من الإنترنت.';
    }
    final p = await SharedPreferences.getInstance();
    final n = p.getInt('chDay') == arenaDay() ? (p.getInt('chN') ?? 0) : 0;
    p.setInt('chDay', arenaDay());
    p.setInt('chN', n + 1);
    chHist.insert(0, {'id': id, 'n': toName, 'r': range['t'], 'p': pct, 'a': tries, 'at': now, 'out': true});
    await _chSave();
    return null;
  }

  /// Reads what reached him (one read), not more often than every two minutes.
  Future<void> inboxLoad({bool force = false}) async {
    if (!signedIn) return;
    if (chHist.isEmpty) await _chLoadLocal();
    final now = DateTime.now().millisecondsSinceEpoch;
    if (!force && now - _inboxAt < 120000) return;
    try {
      final m = (await _inboxOf(uid).get()).data();
      _inboxAt = now;
      inbox = [for (final e in (m?['items'] as List? ?? const [])) Map<String, dynamic>.from(e as Map)]..sort((a, b) => ((b['at'] as num?) ?? 0).compareTo((a['at'] as num?) ?? 0));
      // the answers to what he sent settle his record, then leave the inbox
      final done = inbox.where((e) => e['k'] == 'res').toList();
      for (final r in done) {
        final h = chHist.firstWhere((e) => e['id'] == r['id'], orElse: () => {});
        if (h.isNotEmpty && h['op'] == null) {
          h['op'] = r['p'];
          h['oa'] = r['a'];
          // when the answer came, for the bell
          h['oat'] = r['at'];
        }
      }
      if (done.isNotEmpty) {
        await _chSave();
        _stats();
        try {
          await _inboxOf(uid).update({'items': FieldValue.arrayRemove(done)});
        } catch (_) {}
        inbox.removeWhere((e) => e['k'] == 'res');
      }
      notifyListeners();
    } catch (_) {}
  }

  /// His answer to a challenge: one write to the sender, and the challenge leaves his inbox.
  Future<String?> chAnswer(Map<String, dynamic> ch, int pct, int tries) async {
    if (!signedIn) return 'ادخل بحسابك أولًا.';
    final now = DateTime.now().millisecondsSinceEpoch;
    try {
      await _inboxOf('${ch['f']}').set({
        'items': FieldValue.arrayUnion([
          {'k': 'res', 'id': ch['id'], 'f': uid, 'fn': DurarStore.I.shownName, 'p': pct, 'a': tries, 'at': now}
        ])
      }, SetOptions(merge: true));
    } catch (_) {
      return 'تعذّر إرسال النتيجة. تحقّق من الإنترنت.';
    }
    chHist.insert(0, {'id': ch['id'], 'n': ch['fn'], 'r': (ch['r'] as Map?)?['t'], 'p': pct, 'a': tries, 'op': ch['p'], 'oa': ch['a'], 'at': now, 'out': false});
    await _chSave();
    _stats();
    await inboxDrop(ch);
    return null;
  }

  Future<void> inboxDrop(Map<String, dynamic> item) async {
    inbox.removeWhere((e) => e['id'] == item['id'] && e['k'] == item['k']);
    notifyListeners();
    try {
      await _inboxOf(uid).update({'items': FieldValue.arrayRemove([item])});
    } catch (_) {}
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
        _facesCheck((h?['fv'] as num?)?.toInt() ?? 0);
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
