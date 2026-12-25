import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cloud.dart';
import 'durar_store.dart';
import 'err_log.dart';
import 'settings.dart';
import 'use_time.dart';

/// How much the app is used, for its developer: every copy of the app has one paper of its own, under a mark
/// made at random on the phone (not the phone's own mark, and gone when the app is deleted). On it: the days
/// of use, the minutes of reading and listening, the recitations, the kind of phone, and, for one who has
/// entered with his account, his name. Never what he read, nor where he is. The privacy page says all of this,
/// and a switch in the settings stops it.
class Readers with WidgetsBindingObserver {
  Readers._();
  static final Readers I = Readers._();
  static bool get off => AppSettings.I.numOf('useOff') == 1;
  static const _every = 30 * 60000;
  bool _on = false;
  int _at = 0;
  Timer? _t;

  static void start() {
    if (I._on || AppSettings.shots) return;
    I._on = true;
    WidgetsBinding.instance.addObserver(I);
    I._t = Timer.periodic(const Duration(minutes: 5), (_) {
      if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) I.beat();
    });
    I.beat();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.paused || s == AppLifecycleState.resumed) beat();
  }

  static Future<String> _id({bool make = true}) async {
    final p = await SharedPreferences.getInstance();
    var c = p.getString('useId') ?? '';
    if (c.length != 20 && make) {
      const a = 'abcdefghijklmnopqrstuvwxyz0123456789';
      final r = Random.secure();
      c = List.generate(20, (_) => a[r.nextInt(a.length)]).join();
      await p.setString('useId', c);
    }
    return c;
  }

  /// Writes this copy's paper, at most once in half an hour.
  Future<void> beat() async {
    if (off) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - _at < _every) return;
    final was = _at;
    _at = now;
    try {
      await UseTime.I.start();
      final id = await _id();
      if (!await Cloud.core()) {
        _at = was;
        return;
      }
      final p = await SharedPreferences.getInstance();
      final first = p.getInt('useFirst') ?? arenaDay();
      await p.setInt('useFirst', first);
      const ver = String.fromEnvironment('VER', defaultValue: '');
      // never cut a letter in two (a face or a sign made of two halves)
      String cut(String s, int n) {
        if (s.length <= n) return s;
        final c = s.codeUnitAt(n - 1);
        return s.substring(0, c >= 0xD800 && c <= 0xDBFF ? n - 1 : n);
      }
      final inn = Cloud.I.signedIn;
      final t = UseTime.I.totals;
      await FirebaseFirestore.instance.collection('use').doc(id).set({
        'u': inn ? Cloud.I.uid : '',
        'n': inn ? cut(DurarStore.I.shownName, 40) : '',
        'o': kIsWeb ? 'web' : defaultTargetPlatform.name.toLowerCase(),
        'm': cut(await ErrLog.phone(), 80),
        'v': cut(ver, 24),
        'f': first,
        'l': arenaDay(),
        'at': now,
        'dy': t['dy'],
        'rd': t['rd'],
        'ls': t['ls'],
        'ts': t['ts'],
        'h': UseTime.I.lately,
      });
    } catch (_) {
      _at = was;
    }
  }

  /// He turned it off, or deleted his account: his paper is taken away.
  static Future<void> forget() async {
    try {
      final id = await _id(make: false);
      if (id.isEmpty || !await Cloud.core()) return;
      await FirebaseFirestore.instance.collection('use').doc(id).set({
        'u': '', 'n': '', 'o': '', 'm': '', 'v': '', 'f': 0, 'l': 0, 'at': 0, 'dy': 0, 'rd': 0, 'ls': 0, 'ts': 0, 'h': <String, dynamic>{},
      });
      (await SharedPreferences.getInstance()).remove('useId');
      I._at = 0;
    } catch (_) {}
  }
}

/// One reader, as the developer sees him.
class ReaderUse {
  final String id, uid, name, os, phone, ver;
  final int first, last, at, days, read, listen, recite;
  final Map<int, List<int>> lately;
  const ReaderUse(
      {required this.id, this.uid = '', this.name = '', this.os = '', this.phone = '', this.ver = '', this.first = 0, this.last = 0, this.at = 0, this.days = 0, this.read = 0, this.listen = 0, this.recite = 0, this.lately = const {}});

  /// The number that stands for one who has no account: always the same for the same copy of the app.
  int get no {
    var h = 0x811c9dc5;
    for (final c in id.codeUnits) {
      h = ((h ^ c) * 0x01000193) & 0xffffffff;
    }
    return 10000 + h % 90000;
  }

  static int _n(Object? v) => v is num ? v.toInt() : 0;
  static int _i(Object? v) => _n(v);
  static ReaderUse of(String id, Map<String, dynamic> m) => ReaderUse(
        id: id,
        uid: '${m['u'] ?? ''}',
        name: '${m['n'] ?? ''}',
        os: '${m['o'] ?? ''}',
        phone: '${m['m'] ?? ''}',
        ver: '${m['v'] ?? ''}',
        first: _i(m['f']),
        last: _i(m['l']),
        at: _i(m['at']),
        days: _i(m['dy']),
        read: _i(m['rd']),
        listen: _i(m['ls']),
        recite: _i(m['ts']),
        lately: {
          if (m['h'] is Map)
            for (final e in (m['h'] as Map).entries)
              if (e.value is Map && '${e.key}'.length > 1) (int.tryParse('${e.key}'.substring(1)) ?? 0): [_n((e.value as Map)['r']), _n((e.value as Map)['l']), _n((e.value as Map)['t'])],
        },
      );
}

/// The numbers over all of them. Counted by the server itself, so they cost a few reads and not one for each reader.
class ReadersSum {
  final int all, today, known, yesterday;

  /// The last fourteen days, the oldest first; and today's minutes and recitations with yesterday's.
  final List<int> days;
  final List<int> now, before;
  const ReadersSum({this.all = 0, this.today = 0, this.known = 0, this.yesterday = 0, this.days = const [], this.now = const [0, 0, 0], this.before = const [0, 0, 0]});

  static ReadersSum? peek;
  static List<ReaderUse>? peekList;

  static Future<ReadersSum> read() async {
    if (peek != null) return peek!;
    final c = FirebaseFirestore.instance.collection('use');
    final d = arenaDay();
    Query<Map<String, dynamic>> on(int day, String k) => c.where('h.d$day.$k', isGreaterThanOrEqualTo: 0);
    Future<int> n(Query<Map<String, dynamic>> q) async => (await q.count().get()).count ?? 0;
    // a sum that could not be brought is shown as a dash, and does not hide the rest of the page
    Future<int> s(int day, String k) async {
      try {
        return (await on(day, k).aggregate(sum('h.d$day.$k')).get()).getSum('h.d$day.$k')?.round() ?? 0;
      } catch (_) {
        return -1;
      }
    }
    final r = await Future.wait([
      n(c.where('l', isGreaterThan: 0)),
      n(c.where('l', isEqualTo: d).where('u', isEqualTo: '')),
      s(d, 'r'), s(d, 'l'), s(d, 't'),
      s(d - 1, 'r'), s(d - 1, 'l'), s(d - 1, 't'),
      for (var i = 13; i >= 0; i--) n(on(d - i, 'r')),
    ]);
    final days = r.sublist(8);
    return ReadersSum(all: r[0], today: days.last, known: max(0, days.last - r[1]), yesterday: days[12], days: days, now: r.sublist(2, 5), before: r.sublist(5, 8));
  }

  /// A page of them, the last seen first.
  static Future<List<ReaderUse>> page({ReaderUse? after, int n = 40}) async {
    if (peekList != null) return after == null ? peekList! : const [];
    var q = FirebaseFirestore.instance.collection('use').where('at', isGreaterThan: 0).orderBy('at', descending: true).limit(n);
    if (after != null) q = q.startAfter([after.at]);
    return [for (final d in (await q.get()).docs) ReaderUse.of(d.id, d.data())];
  }
}
