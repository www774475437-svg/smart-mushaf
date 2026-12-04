import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'package:shared_preferences/shared_preferences.dart';

import 'durar_store.dart';
import 'store.dart';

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

  /// Sends one quote of his to everyone. False when it did not go (it stays on the phone and
  /// goes with the next [sync]).
  Future<bool> publish(Durra d) async {
    if (!signedIn || d.sample || d.text.length > 700) return false;
    try {
      final id = '${uid}_${d.at}';
      await _db.collection('durar').doc(id).set(_doc(d));
      DurarStore.I.sent(d, id, uid);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> remove(Durra d) async {
    if (!signedIn || d.cid.isEmpty) return;
    try {
      await _db.collection('durar').doc(d.cid).delete();
    } catch (_) {}
  }

  /// His mark on a quote («أعجبني» or «أعاد نشره»), and the count everyone sees.
  Future<void> mark(Durra d, String kind, bool on) async {
    if (!signedIn || d.cid.isEmpty) return;
    try {
      final ref = _db.collection('durar').doc(d.cid);
      final mine = ref.collection(kind).doc(uid);
      on ? await mine.set({'at': DateTime.now().millisecondsSinceEpoch}) : await mine.delete();
      await ref.update({kind: FieldValue.increment(on ? 1 : -1)});
    } catch (_) {}
  }

  Future<void> viewed(Durra d) async {
    if (!signedIn || d.cid.isEmpty || d.uid == uid) return;
    try {
      await _db.collection('durar').doc(d.cid).update({'views': FieldValue.increment(1)});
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

  /// What he wrote before signing in goes up; what the others published comes down.
  Future<void> sync() async {
    if (!signedIn || _syncing) return;
    _syncing = true;
    final s = DurarStore.I;
    try {
      await s.load();
      for (final d in [...s.all]) {
        if (d.mine && !d.sample && d.cid.isEmpty) await publish(d);
      }
      final q = await _db.collection('durar').orderBy('at', descending: true).limit(300).get();
      s.merge([
        for (final x in q.docs) (x.id, x.data()),
      ], uid);
    } catch (_) {}
    _syncing = false;
    notifyListeners();
  }
}
