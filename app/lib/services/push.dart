import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/api.dart';
import 'auth.dart';
import 'notifications.dart';

/// إشعارات الجوال: جواب سؤالك، وفتاوى من تتابعهم من المشايخ، وللمشايخ ما يصل من الأسئلة والرسائل.
class Push extends ChangeNotifier {
  Push._();
  static final I = Push._();
  static bool get supported => !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);
  void Function(String open)? onOpen;
  bool allowed = false, _started = false;
  Set<String> follows = {};

  Future<void> load() async {
    follows = {...(await SharedPreferences.getInstance()).getStringList('follows') ?? const []};
    notifyListeners();
    // لا يُسأل المستخدم عن الإشعارات عند أول فتح، بل حين يرسل سؤالًا أو يتابع شيخًا
    if ((await SharedPreferences.getInstance()).getBool('pushAsked') ?? false) await start();
  }

  Future<bool> start() async {
    if (!supported || !Auth.I.ready || AppAlertsOff.test) return false;
    try {
      final m = FirebaseMessaging.instance;
      if (!_started) {
        _started = true;
        final s = await m.requestPermission();
        allowed = s.authorizationStatus == AuthorizationStatus.authorized || s.authorizationStatus == AuthorizationStatus.provisional;
        await (await SharedPreferences.getInstance()).setBool('pushAsked', true);
        await AppAlerts.channel();
        await m.setForegroundNotificationPresentationOptions(alert: true, badge: true, sound: true);
        FirebaseMessaging.onMessageOpenedApp.listen((r) => onOpen?.call('${r.data['open'] ?? ''}'));
        final first = await m.getInitialMessage();
        if (first != null) onOpen?.call('${first.data['open'] ?? ''}');
        Auth.I.addListener(_sync);
      }
      await _sync();
      return allowed;
    } catch (e) {
      debugPrint('push: $e');
      _started = false;
      return false;
    }
  }

  bool _busy = false, _again = false;
  Future<void> _sync() async {
    if (_busy) {
      _again = true;
      return;
    }
    _busy = true;
    try {
      final m = FirebaseMessaging.instance, p = await SharedPreferences.getInstance();
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        for (var i = 0; i < 10 && await m.getAPNSToken() == null; i++) {
          await Future<void>.delayed(const Duration(seconds: 2));
        }
      }
      final a = Auth.I, want = {...follows};
      if (a.signedIn && a.me != null) {
        want.add('${a.me!['topic']}');
        if (a.staff) want.addAll(['staff', if (a.sheikh > 0) 'staff_${a.sheikh}']);
      }
      final had = {...p.getStringList('topics') ?? const <String>[]};
      for (final t in had.difference(want)) {
        await m.unsubscribeFromTopic(t);
        await p.setStringList('topics', [...had..remove(t)]);
      }
      for (final t in want.difference(had)) {
        await m.subscribeToTopic(t);
        await p.setStringList('topics', [...had..add(t)]);
      }
    } catch (e) {
      debugPrint('topics: $e');
    }
    _busy = false;
    if (_again) {
      _again = false;
      unawaited(_sync());
    }
  }

  bool following(int sheikh) => follows.contains('sheikh_$sheikh');
  Future<bool> follow(int sheikh) async {
    final k = 'sheikh_$sheikh', on = !follows.contains(k);
    on ? follows.add(k) : follows.remove(k);
    notifyListeners();
    await (await SharedPreferences.getInstance()).setStringList('follows', [...follows]);
    unawaited(start());
    return on;
  }
}

class AppAlertsOff {
  static const test = bool.fromEnvironment('NO_PUSH');
}

typedef Opened = void Function(Json);
