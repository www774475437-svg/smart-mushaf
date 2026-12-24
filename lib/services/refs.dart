import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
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

  /// On the first open of the app on Android: if it came through someone's link, his mark is kept. It is
  /// counted for him once this reader has truly used the app (opened it on two days), once for a phone;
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
    await settle();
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
      if (m.length < 4 || m.length > 40 || m == await code() || p.getBool('refCounted') == true) return false;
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

  /// A day of use is kept each day the app is opened; on the second, the kept mark is counted.
  static Future<void> settle() async {
    try {
      final p = await SharedPreferences.getInstance();
      final today = DateTime.now().toIso8601String().substring(0, 10);
      var days = p.getStringList('refDays') ?? const <String>[];
      if (!days.contains(today) && days.length < 4) {
        days = [...days, today];
        await p.setStringList('refDays', days);
      }
      final f = p.getString('refFrom') ?? '';
      if (f.isEmpty || days.length < 2 || p.getBool('refCounted') == true) return;
      if (f == await code() || !await Cloud.core()) return;
      final db = FirebaseFirestore.instance;
      // with an account: the paper umrahBy/{account} can be written once and never changed (the rules hold
      // that), so an account that was counted on another phone is not counted again
      // the phone's own paper, written once and never changed: a phone that deleted the app and came back is not counted again
      final mk = await _mark();
      if (mk.isNotEmpty) await db.collection('umrahDev').doc(_print(mk)).set({'r': f, 'at': DateTime.now().millisecondsSinceEpoch});
      if (Cloud.I.signedIn) await db.collection('umrahBy').doc(Cloud.I.uid).set({'r': f, 'at': DateTime.now().millisecondsSinceEpoch});
      await db.collection('refs').doc(f).set({'j': FieldValue.increment(1)}, SetOptions(merge: true));
      await p.setBool('refCounted', true);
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
