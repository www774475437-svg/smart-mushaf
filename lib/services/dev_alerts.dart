import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ui/umrah.dart' show umrahNum;
import 'cloud.dart';
import 'notify.dart';
import 'readers.dart';
import 'settings.dart';
import 'use_time.dart';

/// The numbers the developer asks for first, each counted by the server itself (a read or so for each).
class DevNow {
  final int app, appDay, contest, contestDay, presses, joined, inbox, reports, errs;
  const DevNow({this.app = 0, this.appDay = 0, this.contest = 0, this.contestDay = 0, this.presses = 0, this.joined = 0, this.inbox = 0, this.reports = 0, this.errs = 0});
  int get waits => inbox + reports;

  /// For the pictures only.
  static DevNow? peek;

  /// A number that could not be brought is -1, and hides none of the others.
  static Future<DevNow> read() async {
    if (peek != null) return peek!;
    final db = FirebaseFirestore.instance;
    final n = DateTime.now();
    final day0 = DateTime(n.year, n.month, n.day).millisecondsSinceEpoch;
    Future<int> c(Query<Map<String, dynamic>> q) async {
      try {
        return (await q.count().get()).count ?? -1;
      } catch (_) {
        return -1;
      }
    }

    Future<int> f(String id, String k) async {
      try {
        return ((await db.collection('refs').doc(id).get()).data()?[k] as num?)?.toInt() ?? 0;
      } catch (_) {
        return -1;
      }
    }

    final r = await Future.wait([
      c(db.collection('use').where('l', isGreaterThan: 0)),
      c(db.collection('use').where('l', isEqualTo: arenaDay())),
      c(db.collection('umrah')),
      c(db.collection('umrah').where('at', isGreaterThanOrEqualTo: day0)),
      f('$kDevMark-all', 'o'),
      f(kDevMark, 'j'),
      c(db.collection('inbox').where('wait', isEqualTo: true)),
      c(db.collection('reports')),
      c(db.collection('errs')),
    ]);
    return DevNow(app: r[0], appDay: r[1], contest: r[2], contestDay: r[3], presses: r[4], joined: r[5], inbox: r[6], reports: r[7], errs: r[8]);
  }
}

/// One word sent to him: when, and what.
typedef DevWord = (int, String);

/// «بلغوا 100»: for the developer alone, a notice on his phone each time those who joined the contest, or
/// those who use the app, reach another round number. Counted while his app is open (two reads every few
/// minutes); what was reached while it was shut is told the moment he opens it.
class DevAlerts with WidgetsBindingObserver {
  DevAlerts._();
  static final DevAlerts I = DevAlerts._();
  static const steps = [50, 100, 500, 1000];
  static int get step {
    final s = AppSettings.I.numOf('devStep', 100).toInt();
    return s <= 0 ? 0 : s;
  }

  bool _on = false;
  Timer? _t;
  int _at = 0;

  static void start() {
    if (I._on || AppSettings.shots) return;
    I._on = true;
    WidgetsBinding.instance.addObserver(I);
    I._t = Timer.periodic(const Duration(minutes: 5), (_) => I.look());
    I.look();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) look();
  }

  Future<void> look() async {
    if (step == 0 || !Cloud.I.isDev || WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - _at < 2 * 60000) return;
    _at = now;
    try {
      final db = FirebaseFirestore.instance;
      final a = (await db.collection('umrah').count().get()).count ?? 0;
      final b = (await db.collection('use').where('l', isGreaterThan: 0).count().get()).count ?? 0;
      await take(a, b);
    } catch (_) {
      _at = 0;
    }
  }

  /// The highest round number each has reached, told once.
  static Future<List<String>> take(int contest, int app) async {
    final p = await SharedPreferences.getInstance();
    final st = step;
    if (st == 0) return const [];
    final out = <String>[];
    for (final (key, n, words) in [('devMsUmrah', contest, 'انضموا إلى المسابقة'), ('devMsApp', app, 'يستعملون التطبيق')]) {
      final reached = n ~/ st * st;
      final was = p.getInt(key);
      if (reached <= (was ?? 0)) continue;
      await p.setInt(key, reached);
      // the first look only learns where things stand
      if (was == null) continue;
      out.add('${umrahNum(reached)} شخص $words');
      await Notify.now(key == 'devMsUmrah' ? 8801 : 8802, 'تبيان القرآن', '${umrahNum(reached)} شخص $words. العدد الآن ${umrahNum(n)}.');
    }
    if (out.isNotEmpty) {
      final l = [for (final w in out) (DateTime.now().millisecondsSinceEpoch, w), ...await words()].take(30).toList();
      await p.setString('devWords', jsonEncode([for (final e in l) [e.$1, e.$2]]));
    }
    return out;
  }

  static List<DevWord>? peekWords;
  static Future<List<DevWord>> words() async {
    if (peekWords != null) return peekWords!;
    try {
      final raw = (await SharedPreferences.getInstance()).getString('devWords');
      if (raw == null) return const [];
      return [for (final e in jsonDecode(raw) as List) (((e as List)[0] as num).toInt(), '${e[1]}')];
    } catch (_) {
      return const [];
    }
  }
}
