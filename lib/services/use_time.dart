import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ui/common.dart' show rootTab, kTabMushaf;
import 'audio.dart';

/// The day of the arena and of the daily count: it turns at 02:00 UTC, about the dawn of Makkah.
int arenaDay([DateTime? t]) => ((t ?? DateTime.now()).toUtc().millisecondsSinceEpoch - 2 * 3600000) ~/ 86400000;

/// The day of a reader's use of the app, by his own clock: it turns at his own midnight, wherever he is, so the count
/// of a day is each one's own day from 12 at night to 12 at night (asked 2026-12-31; until then it turned for everyone
/// at 02:00 UTC with the arena). Its number is the calendar day's, as the arena's is, so the days kept before stand.
int useDay([DateTime? t]) {
  final n = (t ?? DateTime.now()).toLocal();
  return DateTime.utc(n.year, n.month, n.day).millisecondsSinceEpoch ~/ 86400000;
}

/// The first day of «ميدان الحفظ» (5 December 2026): that day's page is page 1.
const int kArenaStart = 20792;

/// The page everyone memorizes on a day: one after another through the mushaf, then round again.
int arenaPage([int? day]) => (((day ?? arenaDay()) - arenaStart) % 604 + 604) % 604 + 1;

/// The day whose page is page 1 now. The developer may begin the arena anew from his box: from that day
/// on the pages are counted from it, and [arenaGen] names that beginning (0: the first, never begun
/// anew). A phone that has not been told yet (an older version, or no internet) goes on as before, and
/// its results are kept apart from those of the new beginning.
int arenaStart = kArenaStart, arenaGen = 0;

/// How long he reads and listens, and how often he recites: totals only, never what he read.
/// Kept on the phone; a day's totals go to the shared count once, and his own lifetime totals to his page.
class UseTime extends ChangeNotifier with WidgetsBindingObserver {
  UseTime._();
  static final UseTime I = UseTime._();

  SharedPreferences? _p;
  Timer? _t;

  /// Lifetime: seconds of reading and of listening, recitations, and days he opened the app.
  int rd = 0, ls = 0, ts = 0, days = 0;

  /// Today's share of them.
  int day = 0, rdDay = 0, lsDay = 0, tsDay = 0;

  /// How many times he came to the app today (asked 2026-12-31): each opening, and each return to it after it was
  /// left for more than half a minute. Counted on the phone and sent with the day's numbers, in the same one write.
  int vsDay = 0;
  int _awayAt = 0;

  /// The last day whose count was sent, and a finished day still waiting to be sent.
  int sentDay = 0;
  Map<String, dynamic>? pending;

  /// The last fourteen days: the minutes of reading and listening, and the recitations of each.
  Map<String, dynamic> _past = {};
  Map<String, dynamic> get lately => {
        ..._past,
        if (day > 0) 'd$day': {'r': rdDay ~/ 60, 'l': lsDay ~/ 60, 't': tsDay, if (vsDay > 0) 'v': vsDay},
      };

  /// Started once, whoever asks and however close together they ask.
  Future<void>? _started;
  Future<void> start() => _started ??= _start();

  Future<void> _start() async {
    if (_p != null) return;
    final p = _p = await SharedPreferences.getInstance();
    rd = p.getInt('utRd') ?? 0;
    ls = p.getInt('utLs') ?? 0;
    ts = p.getInt('utTs') ?? 0;
    days = p.getInt('utDays') ?? 0;
    day = p.getInt('utDay') ?? 0;
    rdDay = p.getInt('utRdD') ?? 0;
    lsDay = p.getInt('utLsD') ?? 0;
    tsDay = p.getInt('utTsD') ?? 0;
    vsDay = p.getInt('utVsD') ?? 0;
    sentDay = p.getInt('utSent') ?? 0;
    try {
      _past = Map<String, dynamic>.from(jsonDecode(p.getString('utPast') ?? '{}') as Map);
    } catch (_) {}
    final pd = p.getString('utPend');
    if (pd != null && pd.isNotEmpty) {
      try {
        pending = Map<String, dynamic>.from(jsonDecode(pd) as Map);
      } catch (_) {}
    }
    _roll();
    // this opening is one coming to the app
    vsDay++;
    _save();
    WidgetsBinding.instance.addObserver(this);
    _t = Timer.periodic(const Duration(seconds: 30), (_) => _tick());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      if (_awayAt == 0) _awayAt = now;
      return;
    }
    if (state != AppLifecycleState.resumed) return;
    final was = _awayAt;
    _awayAt = 0;
    // a glance at another app and back is the same visit; half a minute away and it is a new one
    if (was == 0 || now - was < 30000 || _p == null) return;
    _roll();
    vsDay++;
    _save();
  }

  void _roll() {
    final d = useDay();
    if (d == day) return;
    if (day > 0) {
      _past = {
        for (final e in lately.entries)
          if (e.key.length > 1 && (int.tryParse(e.key.substring(1)) ?? 0) > d - 14) e.key: e.value,
      };
      _p?.setString('utPast', jsonEncode(_past));
    }
    // the day that ended, if it was never sent, waits for the next opening
    if (day > sentDay && day > 0 && d > day) {
      pending = {'d': day, 'rd': rdDay ~/ 60, 'ls': lsDay ~/ 60, 'ts': tsDay};
      _p?.setString('utPend', jsonEncode(pending));
    }
    // a day he was already in (the clock went back an hour or two, or the day's turn moved to his own midnight):
    // its count goes on from where it was, and it is not a new day of his
    final was = _past['d$d'];
    day = d;
    if (was is Map) {
      int n(String k) => (was[k] as num?)?.toInt() ?? 0;
      rdDay = n('r') * 60;
      lsDay = n('l') * 60;
      tsDay = n('t');
      vsDay = n('v');
    } else {
      rdDay = 0;
      lsDay = 0;
      tsDay = 0;
      vsDay = 0;
      days++;
    }
    _save();
  }

  void _save() {
    final p = _p;
    if (p == null) return;
    p.setInt('utRd', rd);
    p.setInt('utLs', ls);
    p.setInt('utTs', ts);
    p.setInt('utDays', days);
    p.setInt('utDay', day);
    p.setInt('utRdD', rdDay);
    p.setInt('utLsD', lsDay);
    p.setInt('utTsD', tsDay);
    p.setInt('utVsD', vsDay);
    p.setInt('utSent', sentDay);
  }

  void _tick() {
    if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed && !AudioCtl.I.playing) return;
    _roll();
    var ch = false;
    if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed && rootTab.value == kTabMushaf) {
      rd += 30;
      rdDay += 30;
      ch = true;
    }
    if (AudioCtl.I.playing) {
      ls += 30;
      lsDay += 30;
      ch = true;
    }
    if (ch) _save();
  }

  /// One recitation was finished.
  void recited() {
    _roll();
    ts++;
    tsDay++;
    _save();
    notifyListeners();
  }

  bool get todaySent => sentDay >= day;

  void markSent(int d) {
    if (d > sentDay) sentDay = d;
    _save();
  }

  void clearPending() {
    pending = null;
    _p?.remove('utPend');
  }

  /// His lifetime totals, as they are written on his page.
  Map<String, dynamic> get totals => {'rd': rd ~/ 60, 'ls': ls ~/ 60, 'ts': ts, 'dy': days};
}
