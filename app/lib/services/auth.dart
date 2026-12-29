import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';
import '../data/api.dart';

/// صاحب الحساب: دخوله، ودوره كما يقوله الخادم، ومحفوظاته.
class Auth extends ChangeNotifier {
  Auth._();
  static final I = Auth._();

  bool ready = false;
  User? _user;
  Json? me;
  Set<int> saves = {};
  static bool get isApple => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
  static bool get _test => AppConfig.testUser.isNotEmpty;

  bool get signedIn => _test || _user != null;
  String get email => '${me?['email'] ?? _user?.email ?? ''}';
  String get role => '${me?['role'] ?? ''}';
  bool get staff => role.isNotEmpty;
  bool get owner => role == 'owner';
  int get sheikh => (me?['sheikh'] as num? ?? 0).toInt();
  int get unseen => (me?['unseen'] as num? ?? 0).toInt();
  bool get verified => me?['verified'] != false;
  String get uid => _test ? 'u_${AppConfig.testUser}' : _user?.uid ?? '';

  Future<void> init() async {
    final p = await SharedPreferences.getInstance();
    saves = {for (final x in p.getStringList('saves') ?? const <String>[]) int.tryParse(x) ?? 0}..remove(0);
    try {
      final k = p.getString('me');
      if (k != null) me = Json.from(jsonDecode(k) as Map);
    } catch (_) {}
    if (_test) {
      ready = true;
      await refresh();
      return;
    }
    final app = isApple ? AppConfig.fbIos : AppConfig.fbAndroid;
    if (AppConfig.fbKey.isEmpty || app.isEmpty) return notifyListeners();
    try {
      await Firebase.initializeApp(
          options: FirebaseOptions(
              apiKey: AppConfig.fbKey,
              appId: app,
              messagingSenderId: AppConfig.fbSender,
              projectId: AppConfig.fbProject,
              authDomain: '${AppConfig.fbProject}.firebaseapp.com',
              iosBundleId: 'com.abualathari.ajwiba',
              iosClientId: AppConfig.googleIos.isEmpty ? null : AppConfig.googleIos));
      ready = true;
      FirebaseAuth.instance.setLanguageCode('ar');
      FirebaseAuth.instance.authStateChanges().listen((u) async {
        _user = u;
        if (u == null) {
          await _forget();
        } else {
          await refresh();
        }
      });
    } catch (e) {
      debugPrint('firebase: $e');
    }
    notifyListeners();
  }

  Future<String?> token() async => _test ? 'test:${AppConfig.testUser}' : await _user?.getIdToken();

  Future<void> refresh() async {
    if (!signedIn) return;
    try {
      me = await Api.I.get('/me');
      final p = await SharedPreferences.getInstance();
      await p.setString('me', jsonEncode(me));
      final there = {for (final x in me!['saves'] as List? ?? const []) (x as num).toInt()};
      for (final id in saves.difference(there).take(50)) {
        unawaited(Api.I.post('/saves', {'id': id}).then((_) {}, onError: (_) {}));
      }
      saves = {...there, ...saves};
      await _keepSaves();
    } catch (e) {
      debugPrint('me: $e');
    }
    notifyListeners();
  }

  Future<void> _keepSaves() async => (await SharedPreferences.getInstance()).setStringList('saves', [for (final x in saves) '$x']);

  Future<bool> toggleSave(int id) async {
    final on = !saves.contains(id);
    on ? saves.add(id) : saves.remove(id);
    notifyListeners();
    await _keepSaves();
    if (signedIn) unawaited(Api.I.post('/saves', {'id': id, 'on': on}).then((_) {}, onError: (_) {}));
    return on;
  }

  bool _googleReady = false;
  Future<String?> _try(Future<void> Function() f) async {
    if (!ready) return 'تسجيل الدخول لم يُفعّل بعد';
    try {
      await f();
      return null;
    } on GoogleSignInException catch (e) {
      return e.code == GoogleSignInExceptionCode.canceled ? '' : 'تعذّر الدخول، أعد المحاولة';
    } on FirebaseAuthException catch (e) {
      return switch (e.code) {
        'canceled' || 'web-context-canceled' => '',
        'invalid-credential' || 'wrong-password' || 'user-not-found' => 'البريد أو كلمة المرور غير صحيحة',
        'email-already-in-use' => 'لهذا البريد حساب، فسجّل دخولك',
        'weak-password' => 'اختر كلمة مرور أطول',
        'invalid-email' => 'اكتب البريد صحيحًا',
        'too-many-requests' => 'محاولات كثيرة، انتظر قليلًا',
        'network-request-failed' => 'تأكد من اتصال الشبكة',
        'requires-recent-login' => 'سجّل خروجك ثم ادخل من جديد، وأعد المحاولة',
        'account-exists-with-different-credential' => 'سجّلت من قبل بهذا البريد بطريقة أخرى، فادخل بها',
        _ => 'تعذّر الدخول، أعد المحاولة',
      };
    } catch (_) {
      return 'تعذّر الدخول، أعد المحاولة';
    }
  }

  Future<String?> google() => _try(() async {
        if (!_googleReady) {
          await GoogleSignIn.instance.initialize(clientId: isApple ? AppConfig.googleIos : null, serverClientId: AppConfig.googleWeb.isEmpty ? null : AppConfig.googleWeb);
          _googleReady = true;
        }
        final a = await GoogleSignIn.instance.authenticate();
        await FirebaseAuth.instance.signInWithCredential(GoogleAuthProvider.credential(idToken: a.authentication.idToken));
      });
  Future<String?> apple() => _try(() async => await FirebaseAuth.instance.signInWithProvider(AppleAuthProvider()
    ..addScope('email')
    ..addScope('name')));
  Future<String?> enter(String mail, String pass) => _try(() async => await FirebaseAuth.instance.signInWithEmailAndPassword(email: mail.trim(), password: pass));
  Future<String?> join(String mail, String pass) => _try(() async {
        final c = await FirebaseAuth.instance.createUserWithEmailAndPassword(email: mail.trim(), password: pass);
        await c.user?.sendEmailVerification();
      });
  Future<String?> reset(String mail) => _try(() => FirebaseAuth.instance.sendPasswordResetEmail(email: mail.trim()));
  Future<String?> verifyAgain() => _try(() async => await _user?.sendEmailVerification());
  Future<void> recheck() async {
    await _user?.reload();
    await FirebaseAuth.instance.currentUser?.getIdToken(true);
    await refresh();
  }

  Future<void> _forget() async {
    final had = me != null;
    me = null;
    final p = await SharedPreferences.getInstance();
    await p.remove('me');
    if (had) {
      saves = {};
      await _keepSaves();
    }
    notifyListeners();
  }

  Future<void> leave() async {
    if (_test || !ready) return;
    try {
      if (_googleReady) await GoogleSignIn.instance.signOut();
    } catch (_) {}
    await FirebaseAuth.instance.signOut();
  }

  /// يحذف الحساب وما فيه من الخادم، ثم من خدمة الدخول.
  Future<void> drop() async {
    await Api.I.delete('/me');
    try {
      await _user?.delete();
    } catch (_) {}
    await leave();
  }
}
