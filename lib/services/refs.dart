import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show WidgetsBinding, AppLifecycleState;
import 'package:play_install_referrer/play_install_referrer.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cloud.dart';

/// «الأجر بالنشر»: every reader has his own short mark in his link. Whoever opens the link is
/// counted on the page of the link; whoever installs the app on Android from it is counted when
/// the app first opens (Google Play hands the mark to the app). Nothing about the person is kept.
class Refs {
  static String? _code;

  /// This reader's own mark, made once and kept on the phone.
  static Future<String> code() async {
    if (_code != null) return _code!;
    final p = await SharedPreferences.getInstance();
    var c = p.getString('refCode');
    if (c == null || c.isEmpty) {
      const a = 'abcdefghjkmnpqrstuvwxyz23456789';
      final r = Random.secure();
      c = List.generate(8, (_) => a[r.nextInt(a.length)]).join();
      await p.setString('refCode', c);
    }
    return _code = c;
  }

  /// He registered before (the app was deleted, or this is another phone): his name, his land and his own
  /// mark come back from his account's paper, so his score goes on and he does not register twice.
  static Future<bool> restore() async {
    try {
      final p = await SharedPreferences.getInstance();
      if (!await Cloud.core()) return false;
      await Cloud.I.init();
      if (!Cloud.I.signedIn) return false;
      final who = Cloud.I.uid;
      if ((p.getString('umrahName') ?? '').isNotEmpty) return false;
      final m = (await FirebaseFirestore.instance.collection('umrah').doc(who).get()).data();
      final n = '${m?['n'] ?? ''}'.trim(), r = '${m?['r'] ?? ''}'.trim();
      if (n.isEmpty) return false;
      if (r.length >= 4) {
        await p.setString('refCode', r);
        _code = r;
      }
      await p.setString('umrahLand', '${m?['c'] ?? ''}'.trim());
      await p.setString('umrahName', n);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// On the first open of the app on Android: if it came through someone's link, his mark is kept. It is
  /// counted for him at the first opening of the app, once for a phone (and only a phone new to the app);
  /// and where the reader has entered with his account, once for that account too.
  static Future<void> countInstall() async {
    try {
      final p = await SharedPreferences.getInstance();
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android && p.getBool('refChecked') != true) {
        await p.setBool('refChecked', true);
        final d = await PlayInstallReferrer.installReferrer;
        final raw = Uri.decodeComponent(d.installReferrer ?? '');
        final m = RegExp(r'(?:^|&)r=([A-Za-z0-9_-]{4,40})').firstMatch(raw);
        if (m != null && m.group(1) != await code()) await p.setString('refFrom', m.group(1)!);
      }
    } catch (_) {}
    await restore();
    await settle();
    await watch();
  }

  /// The mark of the one who invited this reader, if any.
  static Future<String> from() async {
    try {
      return (await SharedPreferences.getInstance()).getString('refFrom') ?? '';
    } catch (_) {
      return '';
    }
  }

  /// Whether this phone has already been counted for someone.
  static Future<bool> counted() async {
    try {
      return (await SharedPreferences.getInstance()).getBool('refCounted') == true;
    } catch (_) {
      return false;
    }
  }

  /// The reader wrote the mark of the one who invited him (the iPhone is not told of the link he came by).
  static Future<bool> setFrom(String mark) async {
    try {
      final m = mark.trim().toLowerCase().replaceAll(RegExp('[^a-z0-9_-]'), '');
      final p = await SharedPreferences.getInstance();
      if (m.length < 4 || m.length > 40 || m == await code() || p.getBool('refCounted') == true || !await fresh()) return false;
      await p.setString('refFrom', m);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// A mark of this phone that stays when the app is deleted and installed again (the keychain on the
  /// iPhone, the system's own mark on Android), so a phone is counted once whatever is done. Empty where there is none.
  static Future<String> _mark() async {
    try {
      if (kIsWeb) return '';
      final ch = defaultTargetPlatform == TargetPlatform.android ? 'tibyan/icon' : (defaultTargetPlatform == TargetPlatform.iOS ? 'tibyan/mosques' : '');
      if (ch.isEmpty) return '';
      final m = (await MethodChannel(ch).invokeMethod<String>('mark') ?? '').trim();
      return m.length < 8 ? '' : m;
    } catch (_) {
      return '';
    }
  }

  /// The mark is not kept as it is: only a short print of it.
  static String _print(String s) {
    var a = 0x811c9dc5, b = 0x1b873593;
    for (final c in s.codeUnits) {
      a = ((a ^ c) * 0x01000193) & 0xffffffff;
      b = ((b * 0x01000193) ^ c) & 0xffffffff;
    }
    return 'd${a.toRadixString(16).padLeft(8, '0')}${b.toRadixString(16).padLeft(8, '0')}${s.length}';
  }

  /// At the very start of the app, before anything of the reader's is written: is this phone new to the
  /// app? One that had the app before (its reading already on it) is never counted for anyone, whatever
  /// mark is written on it; so those who already have the app cannot count one another.
  static Future<void> stamp() async {
    try {
      final p = await SharedPreferences.getInstance();
      if (p.containsKey('refFresh')) return;
      final had = p.containsKey('lastPage') || p.containsKey('refChecked') || p.containsKey('refCode') || p.getBool('seenWelcome') == true;
      await p.setBool('refFresh', !had);
      await p.setInt('refFirst', DateTime.now().millisecondsSinceEpoch);
    } catch (_) {}
  }

  /// A phone new to the app, in its first week: only such a one can be counted for the one who invited it.
  static Future<bool> fresh() async {
    try {
      final p = await SharedPreferences.getInstance();
      if (p.getBool('refFresh') != true) return false;
      final t = p.getInt('refFirst') ?? 0;
      return DateTime.now().millisecondsSinceEpoch - t < 7 * 86400000;
    } catch (_) {
      return false;
    }
  }

  static Timer? _t;
  // he asked that it be counted at once, at the first opening (2026-12-26); it was three minutes of use before
  static const int useSeconds = 0;

  /// A new phone that could not be counted at its first opening (no network) is tried again here, while
  /// the app is before the eyes.
  static Future<void> watch() async {
    try {
      if (_t != null) return;
      final p = await SharedPreferences.getInstance();
      if (p.getBool('refCounted') == true || !await fresh()) return;
      _t = Timer.periodic(const Duration(seconds: 30), (_) async {
        try {
          if (p.getBool('refCounted') == true) {
            _t?.cancel();
            return;
          }
          if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) return;
          final u = (p.getInt('refUse') ?? 0) + 30;
          await p.setInt('refUse', u);
          if (u >= useSeconds) await settle();
        } catch (_) {}
      });
    } catch (_) {}
  }

  /// Counts the kept mark, once for a phone.
  static bool _busy = false;
  static Future<void> settle() async {
    // two callers at one moment never count the same phone twice
    if (_busy) return;
    _busy = true;
    try {
      final p = await SharedPreferences.getInstance();
      final f = p.getString('refFrom') ?? '';
      if (f.isNotEmpty && p.getBool('refCounted') == true) await _sign(p, f);
      if (f.isEmpty || p.getBool('refCounted') == true || !await fresh()) return;
      if ((p.getInt('refUse') ?? 0) < useSeconds) return;
      if (f == await code() || !await Cloud.core()) return;
      final db = FirebaseFirestore.instance;
      // the phone's own paper, written once and never changed: a phone that deleted the app and came back is not counted again
      final mk = await _mark();
      if (mk.isNotEmpty) await db.collection('umrahDev').doc(_print(mk)).set({'r': f, 'at': DateTime.now().millisecondsSinceEpoch});
      // with an account: the paper umrahBy/{account} can be written once and never changed, so an account
      // that was counted on another phone is not counted again
      if (Cloud.I.signedIn) await db.collection('umrahBy').doc(Cloud.I.uid).set({'r': f, 'at': DateTime.now().millisecondsSinceEpoch});
      await db.collection('refs').doc(f).set({'j': FieldValue.increment(1)}, SetOptions(merge: true));
      await p.setBool('refCounted', true);
      if (Cloud.I.signedIn) await p.setBool('refSigned', true);
    } catch (_) {
    } finally {
      _busy = false;
    }
  }

  /// This phone was counted before its reader entered with his account: when he enters, his account's
  /// paper is written too (once, nothing is counted again), so that the developer knows by whom he came.
  static Future<void> _sign(SharedPreferences p, String f) async {
    try {
      if (p.getBool('refSigned') == true || !await Cloud.core()) return;
      await Cloud.I.init();
      if (!Cloud.I.signedIn) return;
      await FirebaseFirestore.instance.collection('umrahBy').doc(Cloud.I.uid).set({'r': f, 'at': DateTime.now().millisecondsSinceEpoch});
      await p.setBool('refSigned', true);
    } on FirebaseException catch (e) {
      // the paper is there already: it is written once and never changed
      if (e.code == 'permission-denied') await p.setBool('refSigned', true);
    } catch (_) {}
  }

  /// How many opened this reader's link, and how many joined through it.
  static Future<(int, int)?> mine() async {
    try {
      if (!await Cloud.core()) return null;
      final d = await FirebaseFirestore.instance.collection('refs').doc(await code()).get();
      final m = d.data() ?? const {};
      return ((m['o'] as num?)?.toInt() ?? 0, (m['j'] as num?)?.toInt() ?? 0);
    } catch (_) {
      return null;
    }
  }
}
