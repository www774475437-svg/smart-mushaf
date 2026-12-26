import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'audio.dart';
import 'cloud.dart';
import 'promo.dart';
import 'refs.dart';

/// The small points of the Umrah contest that a reader earns by his own use of the app, beside the
/// fifteen hundred for each one he brings: a hundred for a day he truly used the app (five minutes before his
/// eyes, not in and out), thirty for a day he recited half a page or more from memory, a hundred for a
/// day he recited ten pages one after another, and fifty for a day he listened to a reciter for ten
/// minutes, and a hundred and fifty for a day he gave ten right answers in the test of memory. Each once a day;
/// the rules of the store hold that (umrahPts/{account}). Only for one who registered in the contest.
class UmrahPts {
  static const int invite = 1500, attend = 100, recite = 30, listen = 50, tenPages = 100, test = 150, adhkar = 20, week = 700, month = 1500, useSeconds = 300, hearSeconds = 600;
  static Timer? _t;

  /// For the pictures taken of the app's pages.
  static int? peek;

  /// Days of use one after another, as last known.
  static int streak = 0;

  static int _day() {
    final n = DateTime.now();
    return DateTime.utc(n.year, n.month, n.day).millisecondsSinceEpoch ~/ 86400000;
  }

  /// Counts the time the app is open before the reader today; at five minutes his day is counted.
  static Future<void> watchUse() async {
    try {
      if (_t != null) return;
      final p = await SharedPreferences.getInstance();
      if (!Refs.joined(p)) return;
      _t = Timer.periodic(const Duration(seconds: 30), (_) async {
        try {
          final d = _day();
          // listening goes on with the screen off too
          if (AudioCtl.I.playing && p.getInt('umrahL') != d) {
            final h = (p.getInt('umrahHearDay') == d ? (p.getInt('umrahHear') ?? 0) : 0) + 30;
            await p.setInt('umrahHearDay', d);
            await p.setInt('umrahHear', h);
            if (h >= hearSeconds) await earn(listened: true);
          }
          if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) return;
          if (p.getInt('umrahA') == d) return;
          final s = (p.getInt('umrahUseDay') == d ? (p.getInt('umrahUse') ?? 0) : 0) + 30;
          await p.setInt('umrahUseDay', d);
          await p.setInt('umrahUse', s);
          if (s >= useSeconds) await earn(attended: true);
        } catch (_) {}
      });
    } catch (_) {}
  }

  /// What of today's six is done: a day of use, reciting, listening, ten pages recited, the test of memory, the adhkar.
  static Future<(bool, bool, bool, bool, bool, bool)> today() async {
    try {
      final p = await SharedPreferences.getInstance();
      final d = _day();
      return (p.getInt('umrahA') == d, p.getInt('umrahT') == d, p.getInt('umrahL') == d, p.getInt('umrahQ') == d, p.getInt('umrahX') == d, p.getInt('umrahZ') == d);
    } catch (_) {
      return (false, false, false, false, false, false);
    }
  }

  static Future<void> earn({bool attended = false, bool recited = false, bool listened = false, bool tenInRow = false, bool tested = false, bool adhkarSaid = false}) async {
    try {
      final p = await SharedPreferences.getInstance();
      if (!PromoStore.I.on || !PromoStore.I.umrah || !Refs.joined(p)) return;
      final d = _day();
      final a = attended && p.getInt('umrahA') != d, t = recited && p.getInt('umrahT') != d, l = listened && p.getInt('umrahL') != d, q = tenInRow && p.getInt('umrahQ') != d, x = tested && p.getInt('umrahX') != d, z = adhkarSaid && p.getInt('umrahZ') != d;
      if (!a && !t && !l && !q && !x && !z) return;
      if (!await Cloud.core()) return;
      await Cloud.I.init();
      if (Cloud.I.part.isEmpty) return;
      final ref = FirebaseFirestore.instance.collection('umrahPts').doc(Cloud.I.part);
      final m = (await ref.get()).data();
      var pts = (m?['p'] as num?)?.toInt() ?? 0;
      var ad = (m?['a'] as num?)?.toInt() ?? 0, td = (m?['t'] as num?)?.toInt() ?? 0, ld = (m?['l'] as num?)?.toInt() ?? 0, qd = (m?['q'] as num?)?.toInt() ?? 0, xd = (m?['x'] as num?)?.toInt() ?? 0, zd = (m?['z'] as num?)?.toInt() ?? 0;
      var run = (m?['s'] as num?)?.toInt() ?? 0, wk = (m?['w'] as num?)?.toInt() ?? 0;
      if (a && ad < d) {
        // days one after another: seven of them give a gift once, and every thirty give one
        run = ad == d - 1 ? run + 1 : 1;
        ad = d;
        pts += attend;
        if (run == 7 && wk == 0) {
          pts += week;
          wk = 1;
        }
        if (run % 30 == 0) pts += month;
      }
      if (t && td < d) {
        td = d;
        pts += recite;
      }
      if (l && ld < d) {
        ld = d;
        pts += listen;
      }
      if (q && qd < d) {
        qd = d;
        pts += tenPages;
      }
      if (x && xd < d) {
        xd = d;
        pts += test;
      }
      if (z && zd < d) {
        zd = d;
        pts += adhkar;
      }
      await ref.set({'p': pts, 'a': ad, 's': run, 'w': wk, 't': td, 'l': ld, 'q': qd, 'x': xd, 'z': zd});
      streak = run;
      await p.setInt('umrahS', run);
      await p.setInt('umrahA', ad);
      await p.setInt('umrahT', td);
      await p.setInt('umrahL', ld);
      await p.setInt('umrahQ', qd);
      await p.setInt('umrahX', xd);
      await p.setInt('umrahZ', zd);
      await p.setInt('umrahPts', pts);
    } catch (_) {}
  }

  /// This reader's own points of use.
  static Future<int> mine() async {
    if (peek != null) return peek!;
    try {
      final p = await SharedPreferences.getInstance();
      if (await Cloud.core() && Cloud.I.part.isNotEmpty) {
        final m = (await FirebaseFirestore.instance.collection('umrahPts').doc(Cloud.I.part).get()).data();
        final v = (m?['p'] as num?)?.toInt() ?? 0;
        await p.setInt('umrahPts', v);
        streak = (m?['s'] as num?)?.toInt() ?? 0;
        await p.setInt('umrahS', streak);
        return v;
      }
      streak = p.getInt('umrahS') ?? 0;
      return p.getInt('umrahPts') ?? 0;
    } catch (_) {
      return 0;
    }
  }
}
