import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cloud.dart';
import 'promo.dart';

/// The small points of the Umrah contest that a reader earns by his own use of the app, beside the
/// thousand for each one he brings: a hundred for a day he truly used the app (five minutes before his
/// eyes, not in and out), and ten for a day he recited half a page or more from memory. Each once a day;
/// the rules of the store hold that (umrahPts/{account}). Only for one who registered in the contest.
class UmrahPts {
  static const int attend = 100, recite = 10, useSeconds = 300;
  static Timer? _t;

  /// For the pictures taken of the app's pages.
  static int? peek;

  static int _day() {
    final n = DateTime.now();
    return DateTime.utc(n.year, n.month, n.day).millisecondsSinceEpoch ~/ 86400000;
  }

  /// Counts the time the app is open before the reader today; at five minutes his day is counted.
  static Future<void> watchUse() async {
    try {
      if (_t != null) return;
      final p = await SharedPreferences.getInstance();
      if ((p.getString('umrahName') ?? '').isEmpty) return;
      _t = Timer.periodic(const Duration(seconds: 30), (_) async {
        try {
          if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) return;
          final d = _day();
          if (p.getInt('umrahA') == d) return;
          final s = (p.getInt('umrahUseDay') == d ? (p.getInt('umrahUse') ?? 0) : 0) + 30;
          await p.setInt('umrahUseDay', d);
          await p.setInt('umrahUse', s);
          if (s >= useSeconds) await earn(attended: true);
        } catch (_) {}
      });
    } catch (_) {}
  }

  static Future<void> earn({bool attended = false, bool recited = false}) async {
    try {
      final p = await SharedPreferences.getInstance();
      if (!PromoStore.I.on || !PromoStore.I.umrah || (p.getString('umrahName') ?? '').isEmpty) return;
      final d = _day();
      final a = attended && p.getInt('umrahA') != d, t = recited && p.getInt('umrahT') != d;
      if (!a && !t) return;
      if (!await Cloud.core() || !Cloud.I.signedIn) return;
      final ref = FirebaseFirestore.instance.collection('umrahPts').doc(Cloud.I.uid);
      final m = (await ref.get()).data();
      var pts = (m?['p'] as num?)?.toInt() ?? 0;
      var ad = (m?['a'] as num?)?.toInt() ?? 0, td = (m?['t'] as num?)?.toInt() ?? 0;
      if (a && ad < d) {
        ad = d;
        pts += attend;
      }
      if (t && td < d) {
        td = d;
        pts += recite;
      }
      await ref.set({'p': pts, 'a': ad, 't': td});
      await p.setInt('umrahA', ad);
      await p.setInt('umrahT', td);
      await p.setInt('umrahPts', pts);
    } catch (_) {}
  }

  /// This reader's own points of use.
  static Future<int> mine() async {
    if (peek != null) return peek!;
    try {
      final p = await SharedPreferences.getInstance();
      if (await Cloud.core() && Cloud.I.signedIn) {
        final m = (await FirebaseFirestore.instance.collection('umrahPts').doc(Cloud.I.uid).get()).data();
        final v = (m?['p'] as num?)?.toInt() ?? 0;
        await p.setInt('umrahPts', v);
        return v;
      }
      return p.getInt('umrahPts') ?? 0;
    } catch (_) {
      return 0;
    }
  }
}
