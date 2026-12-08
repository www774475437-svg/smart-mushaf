import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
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

  /// On the first open of the app on Android: if it came through someone's link, add one to him.
  static Future<void> countInstall() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      final p = await SharedPreferences.getInstance();
      if (p.getBool('refChecked') == true) return;
      await p.setBool('refChecked', true);
      final d = await PlayInstallReferrer.installReferrer;
      final raw = Uri.decodeComponent(d.installReferrer ?? '');
      final m = RegExp(r'(?:^|&)r=([A-Za-z0-9_-]{4,40})').firstMatch(raw);
      if (m == null) return;
      final from = m.group(1)!;
      if (from == await code()) return;
      if (!await Cloud.core()) return;
      await FirebaseFirestore.instance.collection('refs').doc(from).set({'j': FieldValue.increment(1)}, SetOptions(merge: true));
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
