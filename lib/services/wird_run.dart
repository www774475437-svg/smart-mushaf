import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../data/layout.dart';
import '../data/quran.dart';
import 'notify.dart';
import 'settings.dart';
import 'store.dart';

/// Reading the day's wird of the khatma with a quiet green that walks from ayah to ayah:
/// what was read stays green, the pages turn by themselves, and at the last ayah the whole
/// wird glows gold for a moment and the day is written in the khatma.
class WirdRun extends ChangeNotifier {
  WirdRun._();
  static final WirdRun I = WirdRun._();

  static const kGreen = Color(0xFF2E8B63);
  static const kGold = Color(0xFFD9A520);

  bool active = false, paused = false;
  int day = 0, startG = 0, endG = 0, curG = 0, curPage = 1;

  /// How long a page stays (the reader changes it).
  int secs = 60;

  /// The gold that passes over the finished wird (milliseconds since the epoch), and its range.
  int goldFrom = 0, goldTo = 0, goldA = 0, goldB = 0;

  /// The last ayah of the wird finished today, and the day it was finished on (yyyymmdd).
  int doneG = -1, doneDay = 0, doneAt = 0;

  Timer? _t, _g;
  List<(int, int)> _segs = const []; // (ayah, milliseconds) on the current page
  int _i = 0, _ms = 0;
  bool _loaded = false;

  static int get _today {
    final n = DateTime.now();
    return n.year * 10000 + n.month * 100 + n.day;
  }

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final p = await SharedPreferences.getInstance();
      secs = (p.getInt('wird_secs') ?? 60).clamp(10, 600);
      doneG = p.getInt('wird_done_g') ?? -1;
      doneDay = p.getInt('wird_done_day') ?? 0;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _keep() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setInt('wird_secs', secs);
      await p.setInt('wird_done_g', doneG);
      await p.setInt('wird_done_day', doneDay);
    } catch (_) {}
  }

  /// A wird was finished today: its last ayah carries the gold mark until the day ends.
  bool get doneToday => doneG >= 0 && doneDay == _today;

  /// For the first seconds after finishing the mark says «تم ورد اليوم», then it offers another wird.
  bool get justDone => DateTime.now().millisecondsSinceEpoch - doneAt < 10000;

  bool get glowing => DateTime.now().millisecondsSinceEpoch < goldTo;

  bool get canStart {
    final us = UserStore.I;
    return us.hasKhatma && !us.khatmaPaused && us.khatmaNext > 0;
  }

  /// Begins the next unread wird of the khatma. False when there is none.
  bool start() {
    final us = UserStore.I;
    if (!canStart) return false;
    final q = QuranData.I;
    final d = us.khatmaNext;
    final a = q.pageAyahs[us.khatmaFrom(d)];
    final b = q.pageAyahs[us.khatmaTo(d)];
    if (a.isEmpty || b.isEmpty) return false;
    load();
    day = d;
    startG = a.first;
    endG = b.last;
    curPage = us.khatmaFrom(d);
    active = true;
    paused = false;
    goldTo = 0;
    _page(curPage);
    _t?.cancel();
    _t = Timer.periodic(const Duration(milliseconds: 100), (_) => _tick());
    WakelockPlus.enable();
    notifyListeners();
    return true;
  }

  void _page(int p) {
    curPage = p;
    _i = 0;
    _ms = 0;
    final lay = MushafLayout.I;
    final counts = <int, int>{};
    final order = <int>[];
    var total = 0;
    if (lay.ready && p >= 1 && p <= lay.pages.length) {
      for (final l in lay.pages[p - 1]) {
        for (final w in l.words) {
          total++;
          if (w.g < startG || w.g > endG) continue;
          if (!counts.containsKey(w.g)) order.add(w.g);
          counts[w.g] = (counts[w.g] ?? 0) + 1;
        }
      }
    }
    if (order.isEmpty) {
      // a page whose words are not known: every ayah of it shares the time equally
      final ids = [for (final g in QuranData.I.pageAyahs[p]) if (g >= startG && g <= endG) g];
      _segs = [for (final g in ids) (g, (secs * 1000 / math.max(1, ids.length)).round())];
    } else {
      _segs = [for (final g in order) (g, (secs * 1000 * counts[g]! / math.max(1, total)).round())];
    }
    if (_segs.isNotEmpty) curG = _segs.first.$1;
  }

  void _tick() {
    if (!active || paused) return;
    if (_segs.isEmpty) {
      _turn();
      return;
    }
    _ms += 100;
    if (_ms < _segs[_i].$2) return;
    _ms = 0;
    if (_i + 1 < _segs.length) {
      _i++;
      curG = _segs[_i].$1;
      notifyListeners();
    } else {
      _turn();
    }
  }

  void _turn() {
    final last = UserStore.I.khatmaTo(day);
    if (curPage >= last) {
      _finish();
      return;
    }
    _page(curPage + 1);
    notifyListeners();
  }

  /// He turned the page with his own hand: the green goes on from the page he went to.
  void userTo(int p) {
    if (!active || p == curPage) return;
    final us = UserStore.I;
    if (p < us.khatmaFrom(day)) return;
    if (p > us.khatmaTo(day)) {
      _finish();
      return;
    }
    _page(p);
    notifyListeners();
  }

  void toggle() {
    if (!active) return;
    paused = !paused;
    notifyListeners();
  }

  void faster(bool f) {
    secs = (secs + (f ? -5 : 5)).clamp(10, 600);
    _keep();
    // the ayah in hand keeps the share it has already spent
    final at = _i, spent = _ms, g = curG;
    _page(curPage);
    final j = _segs.indexWhere((e) => e.$1 == g);
    if (j >= 0) {
      _i = j;
      curG = g;
      _ms = math.max(0, math.min(spent, _segs[j].$2 - 100));
    } else {
      _i = at.clamp(0, math.max(0, _segs.length - 1));
    }
    notifyListeners();
  }

  void stop() {
    if (!active) return;
    active = false;
    _t?.cancel();
    if (!AppSettings.I.keepAwake) WakelockPlus.disable();
    notifyListeners();
  }

  void _finish() {
    active = false;
    _t?.cancel();
    final us = UserStore.I;
    if (!us.khatmaDone.contains(day)) {
      us.toggleKhatmaDay(day);
      Notify.syncKhatma();
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    goldA = startG;
    goldB = endG;
    goldFrom = now;
    goldTo = now + 5000;
    doneG = endG;
    doneDay = _today;
    doneAt = now;
    _keep();
    if (!AppSettings.I.keepAwake) WakelockPlus.disable();
    notifyListeners();
    _g?.cancel();
    _g = Timer.periodic(const Duration(milliseconds: 70), (t) {
      notifyListeners();
      if (DateTime.now().millisecondsSinceEpoch > doneAt + 10400) t.cancel();
    });
  }

  /// The tint of an ayah of the page, or null when the wird has nothing to say about it.
  Color? tint(int g, bool night) {
    if (glowing) {
      if (g < goldA || g > goldB) return null;
      final now = DateTime.now().millisecondsSinceEpoch;
      final t = (now - goldFrom) / 1000.0;
      // it comes in like a thread drawn through the ayahs, waves gently, then leaves
      final rise = ((t * 1.6) - (g - goldA) * 0.02).clamp(0.0, 1.0);
      final fall = ((5.0 - t) / 0.9).clamp(0.0, 1.0);
      final wave = 0.24 + 0.10 * math.sin(t * 3.4 - (g - goldA) * 0.55);
      return kGold.withValues(alpha: (night ? 1.25 : 1.0) * wave * rise * fall);
    }
    if (!active || g < startG || g > curG) return null;
    return kGreen.withValues(alpha: g == curG ? (night ? 0.36 : 0.26) : (night ? 0.24 : 0.15));
  }

  /// What a page shows of the wird, so that a page is drawn again only when this changes.
  String sig(List<int> ids) {
    if (ids.isEmpty) return '';
    if (glowing && ids.last >= goldA && ids.first <= goldB) return 'G${DateTime.now().millisecondsSinceEpoch ~/ 70}';
    final b = StringBuffer();
    if (active && ids.last >= startG && ids.first <= curG) b.write('w$curG');
    if (active) b.write('a');
    if (doneToday && ids.contains(doneG)) b.write('d${justDone ? 1 : 0}');
    return b.toString();
  }

  String get secsLabel {
    final m = secs ~/ 60, s = secs % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }
}
