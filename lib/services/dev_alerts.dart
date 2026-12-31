import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ui/umrah.dart' show umrahNum;
import 'cloud.dart';
import 'dev_waits.dart';
import 'kept_nums.dart';
import 'notify.dart';
import 'readers.dart';
import 'settings.dart';
import 'use_time.dart';

/// The numbers the developer asks for first, each counted by the server itself (a read or so for each).
class DevNow {
  final int app, appDay, contest, contestDay, presses, joined, inbox, reports, errs;
  const DevNow({this.at = 0, this.part = false, this.app = 0, this.appDay = 0, this.contest = 0, this.contestDay = 0, this.presses = 0, this.joined = 0, this.inbox = 0, this.reports = 0, this.errs = 0});
  /// When they were brought; and whether some could not be, and stand as they were then.
  final int at;
  final bool part;
  int get waits => max(0, inbox) + max(0, reports);

  static const _key = 'devNow';
  static DevNow _row(KeptNums k) => DevNow(
      at: k.at, part: k.part, app: k.n[0], appDay: k.n[1], contest: k.n[2], contestDay: k.n[3], presses: k.n[4], joined: k.n[5], inbox: k.n[6], reports: k.n[7], errs: k.n[8]);

  /// Those brought last today, to stand until the new ones come.
  static Future<DevNow?> kept() async {
    if (peek != null) return null;
    final k = await KeptNums.read(_key);
    return k == null || k.n.length != 9 ? null : _row(k);
  }

  /// For the pictures only.
  static DevNow? peek;

  /// A number that could not be brought stays as it was today, or is -1 where it was not known; it hides none of the others.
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

    final d = useDay();
    final r = await Future.wait([
      c(db.collection('use').where('l', isGreaterThan: 0)),
      // whoever used it on this day of the developer's own, or on a day that has already begun further east
      c(db.collection('use').where('l', isGreaterThanOrEqualTo: d)),
      c(db.collection('umrah')),
      c(db.collection('umrah').where('at', isGreaterThanOrEqualTo: day0)),
      f('$kDevMark-all', 'o'),
      f(kDevMark, 'j'),
      DevWaits.talks().then((l) => l?.length ?? -1),
      c(db.collection('reports')),
      c(db.collection('errs')),
    ]);
    final was = await KeptNums.read(_key);
    // none came: what is shown stays of its hour, and is said to be so
    if (r.every((x) => x < 0)) return _row(KeptNums(was?.at ?? 0, was?.n.length == 9 ? was!.n : r, part: true));
    final k = KeptNums.over(was, r, n.millisecondsSinceEpoch);
    if (useDay() == d) await k.keep(_key);
    return _row(k);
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
