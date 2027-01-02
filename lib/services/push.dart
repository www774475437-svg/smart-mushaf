import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'cloud.dart';

/// The alert on the phone's own screen while the app is closed (asked 2027-01-02: the developer sends the word of a
/// new update by his own hand, and a reader is told of what concerns him: an answer to his message, a picture of his
/// that was not accepted). It goes through Firebase for both phones; the sending is done by the app's own site
/// (tibyanalquran.com/push/…), which knows the developer by his account and keeps the key. Nothing is asked here:
/// the phone's question about alerts is the app's one question (Notify.ask); until he allows, nothing is registered.
///
/// Every phone that allowed alerts listens to «all» and to the name of its kind («ios», «android»): a word to
/// everyone is one sending. A reader with an account also keeps this phone's address in his own paper (push/{uid}),
/// so a word for him alone finds his phones, five of them at most; it is taken out when he leaves the account.
class Push {
  static bool get supported => !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);
  static String get _kind => defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android';
  static const _site = 'https://tibyanalquran.com/push';

  static bool _on = false, _starting = false;
  static String _token = '', _savedFor = '';

  /// A press on an alert, with where it leads («store», «dm», «bell», or a place of the app); set by the app's shell.
  static void Function(String to)? onOpen;

  /// An alert that came while the app is open, for the phones that do not show it themselves (Android).
  static void Function(String title, String body)? onHere;

  /// Whether the phone is one whose alerts are held back (a child's locked phone).
  static bool Function()? held;

  /// Whether this phone is registered and listening.
  static bool get on => _on;

  static Future<void> start() async {
    if (!supported || _on || _starting || held?.call() == true) return;
    _starting = true;
    try {
      if (!await Cloud.core()) return;
      final m = FirebaseMessaging.instance;
      final s = await m.getNotificationSettings();
      if (s.authorizationStatus != AuthorizationStatus.authorized && s.authorizationStatus != AuthorizationStatus.provisional) return;
      await m.setForegroundNotificationPresentationOptions(alert: true, badge: false, sound: true);
      // the iPhone registered with Apple as the app started, before Firebase was made ready here, and that address
      // was lost: it is asked for again (no question is shown: he has allowed already)
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        try {
          await m.requestPermission(alert: true, badge: false, sound: true);
        } catch (_) {}
      }
      // the iPhone's own address comes a moment after
      String? t;
      for (var i = 0; i < 4 && t == null; i++) {
        try {
          if (defaultTargetPlatform == TargetPlatform.iOS && await m.getAPNSToken() == null) {
            await Future<void>.delayed(const Duration(seconds: 3));
            continue;
          }
          t = await m.getToken();
        } catch (_) {
          await Future<void>.delayed(const Duration(seconds: 3));
        }
      }
      if (t == null || t.isEmpty) return;
      _token = t;
      _on = true;
      await m.subscribeToTopic('all');
      await m.subscribeToTopic(_kind);
      FirebaseMessaging.onMessageOpenedApp.listen(_opened);
      FirebaseMessaging.onMessage.listen((x) {
        final n = x.notification;
        if (n != null && defaultTargetPlatform == TargetPlatform.android) onHere?.call(n.title ?? '', n.body ?? '');
      });
      m.onTokenRefresh.listen((x) {
        _token = x;
        _savedFor = '';
        _save();
      });
      FirebaseAuth.instance.authStateChanges().listen((_) => _save());
      final first = await m.getInitialMessage();
      if (first != null) _opened(first);
    } catch (_) {
    } finally {
      _starting = false;
    }
  }

  static void _opened(RemoteMessage m) {
    try {
      onOpen?.call('${m.data['a'] ?? ''}');
    } catch (_) {}
  }

  /// This phone's address in the paper of the account that is in, newest first, five at most. The developer's phone
  /// also listens to «dev»: the word that a reader wrote to him.
  static Future<void> _save() async {
    final u = FirebaseAuth.instance.currentUser;
    if (!_on || _token.isEmpty || u == null || u.isAnonymous || _savedFor == u.uid) return;
    try {
      final ref = FirebaseFirestore.instance.collection('push').doc(u.uid);
      final d = await ref.get().timeout(const Duration(seconds: 12));
      final old = [for (final x in (d.data()?['t'] as List? ?? const [])) if (x is String && x != _token) x];
      await ref.set({
        't': [_token, ...old.take(4)],
        'p': _kind,
        'l': PushLang.of(),
        'at': DateTime.now().millisecondsSinceEpoch,
      }).timeout(const Duration(seconds: 12));
      _savedFor = u.uid;
      if (Cloud.I.isDev) await FirebaseMessaging.instance.subscribeToTopic('dev');
    } catch (_) {}
  }

  /// Before he leaves his account: this phone is taken out of its paper, so a word for that account no longer
  /// comes here.
  static Future<void> forget() async {
    final u = FirebaseAuth.instance.currentUser;
    if (!_on || _token.isEmpty || u == null) return;
    try {
      await FirebaseMessaging.instance.unsubscribeFromTopic('dev');
      final ref = FirebaseFirestore.instance.collection('push').doc(u.uid);
      final d = await ref.get().timeout(const Duration(seconds: 8));
      final l = [for (final x in (d.data()?['t'] as List? ?? const [])) if (x is String && x != _token) x];
      if (d.exists) await ref.set({...?d.data(), 't': l, 'at': DateTime.now().millisecondsSinceEpoch}).timeout(const Duration(seconds: 8));
    } catch (_) {}
    _savedFor = '';
  }

  static Future<Map<String, dynamic>> _post(String path, Map<String, dynamic> body) async {
    try {
      final t = await FirebaseAuth.instance.currentUser?.getIdToken().timeout(const Duration(seconds: 12));
      if (t == null) return {'error': 'login'};
      final r = await http
          .post(Uri.parse('$_site/$path'), headers: {'authorization': 'Bearer $t', 'content-type': 'application/json'}, body: jsonEncode(body))
          .timeout(const Duration(seconds: 25));
      final m = jsonDecode(utf8.decode(r.bodyBytes));
      return m is Map<String, dynamic> ? m : {'error': 'answer'};
    } catch (_) {
      return {'error': 'net'};
    }
  }

  /// The developer's word to every phone ([who]: «all», «ios» or «android»). The answer tells whether it went.
  static Future<String?> toAll({required String title, required String body, String to = '', String who = 'all'}) async {
    final m = await _post('all', {'title': title, 'body': body, 'a': to, 'who': who});
    return m['ok'] == true ? null : '${m['error'] ?? 'net'}';
  }

  /// A word for one reader's phones (the developer's alone to send). How many phones it reached, or null.
  static Future<int?> toUser(String uid, {required String title, required String body, String to = ''}) async {
    final m = await _post('to', {'uid': uid, 'title': title, 'body': body, 'a': to});
    return m['ok'] == true ? (m['sent'] as num?)?.toInt() ?? 0 : null;
  }

  /// A reader wrote to the developer: his phone is told (the words are the site's own; only the name goes).
  static Future<void> toDev(String name) async {
    await _post('dev', {'name': name});
  }

  /// Whether the site holds the key and can send (for the developer's page).
  static Future<bool?> ready() async {
    try {
      final r = await http.get(Uri.parse('$_site/status')).timeout(const Duration(seconds: 12));
      if (r.statusCode != 200) return false;
      final m = jsonDecode(utf8.decode(r.bodyBytes));
      return m is Map && m['key'] == true && m['v'] != null;
    } catch (_) {
      return null;
    }
  }
}

/// The tongue of the app, for the paper of the phone's address.
class PushLang {
  static String Function() of = () => 'ar';
}
