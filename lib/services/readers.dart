import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cloud.dart';
import 'durar_store.dart';
import 'err_log.dart';
import 'kids.dart' show KidsStore, kKidsOn, kKidsSends;
import 'settings.dart';
import 'kept_nums.dart';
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
      final first = p.getInt('useFirst') ?? useDay();
      await p.setInt('useFirst', first);
      const ver = String.fromEnvironment('VER', defaultValue: '');
      // came by the developer's own link and was counted for it: said before the version, so he knows his guests
      final from = p.getString('refFrom') ?? '';
      final guest = p.getBool('refCounted') == true && p.getBool('refTaken') != true && isDevMark(from);
      // never cut a letter in two (a face or a sign made of two halves)
      String cut(String s, int n) {
        if (s.length <= n) return s;
        final c = s.codeUnitAt(n - 1);
        return s.substring(0, c >= 0xD800 && c <= 0xDBFF ? n - 1 : n);
      }
      final inn = Cloud.I.signedIn;
      final t = UseTime.I.totals;
      // the children's mode sends nothing of its own: its few numbers go on this same paper, written once
      Map<String, int>? kid;
      if (kKidsOn && kKidsSends) {
        await KidsStore.I.load();
        kid = KidsStore.I.paper;
      }
      await FirebaseFirestore.instance.collection('use').doc(id).set({
        'u': inn ? Cloud.I.uid : '',
        'n': inn ? cut(DurarStore.I.shownName, 40) : '',
        'o': kIsWeb ? 'web' : defaultTargetPlatform.name.toLowerCase(),
        'm': cut(await ErrLog.phone(), 80),
        'v': cut(guest ? guestMark(from, now - (p.getInt('refFirst') ?? now), ver) : ver, 24),
        'f': first,
        'l': useDay(),
        'at': now,
        'dy': t['dy'],
        'rd': t['rd'],
        'ls': t['ls'],
        'ts': t['ts'],
        'h': {...UseTime.I.lately, if (kid != null) 'k': kid},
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

/// The mark in the developer's own link; his named links (one for each place he publishes in) begin with
/// it and have three letters or digits more.
const String kDevMark = 'mutawwir';
final RegExp _devMark = RegExp('^$kDevMark(?:[a-z0-9]{3})?\$');
bool isDevMark(String m) => _devMark.hasMatch(m);

/// What a guest's paper says before the version: the mark, and in two letters (of 36) how many whole hours
/// there are between the first opening of the app and its latest one. The two letters stand in the order of
/// the hours, so the server itself counts those who came back after so long, whatever length is asked for.
/// (The century is left out of the version so that it all goes in the twenty-four letters allowed.)
const int kLinkHoursMax = 1295;
String _two36(int h) => h.clamp(0, kLinkHoursMax).toRadixString(36).padLeft(2, '0');
String guestMark(String mark, int ms, String ver) => '@$mark+${_two36(ms ~/ 3600000)}${ver.replaceFirst(RegExp(r'^20(?=\d\d\.)'), '')}';

/// The developer's named links: «مجموعة كذا», each with its own mark, so he knows who came from where.
/// Their names are kept where he alone may read (a paper of his own among «use», with no day and no
/// hour in it, so it is never among the readers nor in their count).
class DevLinks extends ChangeNotifier {
  DevLinks._();
  static final DevLinks I = DevLinks._();

  /// Mark and name, the newest first.
  List<(String, String)> all = const [];
  static List<(String, String)>? peek;

  /// For each link, after how many hours one who came by it is counted: he must open the app again that long
  /// after his first opening. None (nought) counts him from the first opening. The developer changes it when
  /// he likes, and the number follows at once.
  Map<String, int> hours = const {};
  int hoursOf(String mark) => hours[mark] ?? 0;

  static String _id(String mark) => 'link$mark'.padRight(20, '0');
  static CollectionReference<Map<String, dynamic>> get _c => FirebaseFirestore.instance.collection('use');

  String nameOf(String mark) => all.where((e) => e.$1 == mark).firstOrNull?.$2 ?? '';

  Future<void> load() async {
    if (peek != null) {
      all = peek!;
      return;
    }
    if (!Cloud.I.isDev) return;
    final q = await _c.where('o', isEqualTo: 'link').get();
    final l = [for (final d in q.docs) (d.data()['f'] as num? ?? 0, '${d.data()['m'] ?? ''}', '${d.data()['n'] ?? ''}')]..sort((a, b) => b.$1.compareTo(a.$1));
    // the developer's first link has a paper only for its hours: it is not among the named ones
    all = [for (final e in l) if (isDevMark(e.$2) && e.$2 != kDevMark) (e.$2, e.$3)];
    hours = {for (final d in q.docs) '${d.data()['m'] ?? ''}': (d.data()['rd'] as num?)?.toInt() ?? 0};
    notifyListeners();
  }

  /// A new link under this name; or the name, or the hours, of the one that has [mark] is changed. Null when it
  /// could not be kept.
  Future<String?> save(String name, {String? mark, int? after}) async {
    final n = name.trim();
    if (n.isEmpty || !Cloud.I.isDev) return null;
    var m = mark ?? '';
    if (m.isEmpty) {
      const a = 'abcdefghjkmnpqrstuvwxyz23456789';
      final r = Random.secure();
      do {
        m = kDevMark + List.generate(3, (_) => a[r.nextInt(a.length)]).join();
      } while (nameOf(m).isNotEmpty);
    }
    try {
      final old = mark == null ? null : (await _c.doc(_id(m)).get()).data();
      await _c.doc(_id(m)).set({
        'u': Cloud.I.uid, 'n': n.length > 40 ? n.substring(0, 40) : n, 'o': 'link', 'm': m, 'v': '',
        'f': (old?['f'] as num?)?.toInt() ?? DateTime.now().millisecondsSinceEpoch,
        'l': 0, 'at': 0, 'dy': 0, 'rd': (after ?? (old?['rd'] as num?)?.toInt() ?? 0).clamp(0, kLinkHoursMax), 'ls': 0, 'ts': 0, 'h': <String, dynamic>{},
      });
      await load();
      return m;
    } catch (_) {
      return null;
    }
  }

  /// Takes the link out of his list; what was counted for it stays as it is.
  Future<bool> remove(String mark) async {
    try {
      await _c.doc(_id(mark)).delete();
      await load();
      return true;
    } catch (_) {
      return false;
    }
  }
}

/// Those who came by the developer's own links: known to him alone, by their accounts (the paper umrahBy)
/// or by what their copy of the app says of itself. Brought once and kept a while, to spare the reads.
class DevGuests extends ChangeNotifier {
  DevGuests._();
  static final DevGuests I = DevGuests._();

  /// The accounts of those who came by one of them, and by which.
  Map<String, String> uids = {};
  int _at = 0;
  Future<void>? _f;

  bool has(String uid) => uid.isNotEmpty && uids.containsKey(uid);
  bool of(ReaderUse r) => r.guest || has(r.uid);

  /// The mark of the link he came by.
  String via(ReaderUse r) => r.via.isNotEmpty ? r.via : (uids[r.uid] ?? '');

  Future<void> load({bool fresh = false}) {
    if (!Cloud.I.isDev) return Future.value();
    if (!fresh && DateTime.now().millisecondsSinceEpoch - _at < 10 * 60000) return Future.value();
    return _f ??= _load().whenComplete(() => _f = null);
  }

  Future<void> _load() async {
    try {
      final q = await FirebaseFirestore.instance.collection('umrahBy').where('r', isGreaterThanOrEqualTo: kDevMark).where('r', isLessThan: '$kDevMark~').get();
      uids = {for (final d in q.docs) if (isDevMark('${d.data()['r'] ?? ''}')) d.id: '${d.data()['r']}'};
      _at = DateTime.now().millisecondsSinceEpoch;
      notifyListeners();
    } catch (_) {}
    try {
      await DevLinks.I.load();
    } catch (_) {}
  }

  /// How many of those who came by the link of this mark opened the app again [h] hours or more after the first
  /// time. Counted by the server: one read. -1 where it could not be brought.
  static Future<int> after(String mark, int h) async {
    try {
      return (await FirebaseFirestore.instance.collection('use').where('v', isGreaterThanOrEqualTo: '@$mark+${_two36(h)}').where('v', isLessThan: '@$mark,').count().get()).count ?? 0;
    } catch (_) {
      return -1;
    }
  }

  /// All who came by the link of this mark and can be named or numbered, the last seen first.
  static List<ReaderUse>? peek;
  Future<List<ReaderUse>> list(String mark) async {
    if (peek != null) return peek!;
    await load(fresh: true);
    final c = FirebaseFirestore.instance.collection('use');
    final out = <String, ReaderUse>{};
    final q = await c.where('v', isGreaterThanOrEqualTo: '@$mark ').where('v', isLessThan: '@$mark,').get();
    for (final d in q.docs) {
      out[d.id] = ReaderUse.of(d.id, d.data());
    }
    final ids = [for (final e in uids.entries) if (e.value == mark) e.key];
    for (var i = 0; i < ids.length; i += 30) {
      final part = ids.sublist(i, min(ids.length, i + 30));
      for (final d in (await c.where('u', whereIn: part).get()).docs) {
        if (d.data()['o'] != 'link') out[d.id] = ReaderUse.of(d.id, d.data());
      }
    }
    return out.values.toList()..sort((a, b) => b.at.compareTo(a.at));
  }
}

/// One reader, as the developer sees him.
class ReaderUse {
  final String id, uid, name, os, phone, ver;

  /// The mark of the developer's link he came by, where his copy of the app says it.
  final String via;
  bool get guest => via.isNotEmpty;
  final int first, last, at, days, read, listen, recite;

  /// The hours between his first opening of the app and his latest, where his paper says it (one who came by a link of the developer).
  final int back;
  final Map<int, List<int>> lately;
  const ReaderUse(
      {required this.id, this.uid = '', this.name = '', this.os = '', this.phone = '', this.ver = '', this.first = 0, this.last = 0, this.at = 0, this.days = 0, this.read = 0, this.listen = 0, this.recite = 0, this.lately = const {}, this.via = '', this.back = 0});

  /// How many days one after another he has opened it, up to today or yesterday (as far as the last fourteen days tell).
  int streak(int today) {
    var d = lately.containsKey(today) ? today : today - 1, n = 0;
    while (lately.containsKey(d)) {
      n++;
      d--;
    }
    return n;
  }

  /// How many days ago he began, by the first day written, or by his days of use where they reach further back.
  (int, bool) began(int today) {
    final a = first > 0 ? today - first : 0, b = last > 0 && days > 0 ? today - last + days - 1 : 0;
    return b > a ? (b, true) : (a, false);
  }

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
  static final _v = RegExp(r'^@([a-z0-9]+)(?:\+([0-9a-z]{2})|\s)?(.*)$');
  static String _ver(String v) {
    final m = _v.firstMatch(v);
    if (m == null) return v;
    final x = m.group(3) ?? '';
    return RegExp(r'^[2-9]\d\.\d').hasMatch(x) ? '20$x' : x;
  }

  /// A phone whose date runs ahead writes days that have not come: they are taken back to today, and the days before
  /// them with them, so that what is said of him agrees.
  static ReaderUse of(String id, Map<String, dynamic> m, {int? today}) {
    final ahead = max(0, _i(m['l']) - (today ?? useDay()));
    int day(Object? v) => _i(v) > 0 ? _i(v) - ahead : _i(v);
    return ReaderUse(
        id: id,
        uid: '${m['u'] ?? ''}',
        name: '${m['n'] ?? ''}',
        os: '${m['o'] ?? ''}',
        phone: '${m['m'] ?? ''}',
        ver: _ver('${m['v'] ?? ''}'),
        via: _v.firstMatch('${m['v'] ?? ''}')?.group(1) ?? '',
        back: int.tryParse(_v.firstMatch('${m['v'] ?? ''}')?.group(2) ?? '0', radix: 36) ?? 0,
        first: day(m['f']),
        last: day(m['l']),
        at: _i(m['at']),
        days: _i(m['dy']),
        read: _i(m['rd']),
        listen: _i(m['ls']),
        recite: _i(m['ts']),
        lately: {
          if (m['h'] is Map)
            for (final e in (m['h'] as Map).entries)
              if (e.value is Map && '${e.key}'.length > 1) (int.tryParse('${e.key}'.substring(1)) ?? 0) - ahead: [_n((e.value as Map)['r']), _n((e.value as Map)['l']), _n((e.value as Map)['t'])],
        },
      );
  }
}

/// The numbers over all of them. Counted by the server itself, so they cost a few reads and not one for each reader.
class ReadersSum {
  final int all, today, known, yesterday;

  /// The last fourteen days, the oldest first; and today's minutes and recitations with yesterday's.
  final List<int> days;
  final List<int> now, before;

  /// Copies of the app that have opened it, by the kind of phone (-1: could not be brought).
  final int ios, android;

  /// Copies that have not opened the app for seven days or more, and for thirty or more (-1: could not be
  /// brought). A copy that was deleted is among them: once deleted it says nothing, so this is as near as
  /// the app itself can come to «who left».
  final int gone7, gone30;

  /// When they were brought; and whether some of them could not be, and stand as they were then.
  final int at;
  final bool part;
  const ReadersSum(
      {this.at = 0, this.part = false, this.gone7 = -1, this.gone30 = -1, this.all = 0, this.today = 0, this.known = 0, this.yesterday = 0, this.days = const [], this.now = const [0, 0, 0], this.before = const [0, 0, 0], this.ios = -1, this.android = -1});

  static ReadersSum? peek;
  static List<ReaderUse>? peekList;

  static const _key = 'devReadersSum';

  /// In one row, as they are kept: the total, today without an account, today's three, yesterday's three, the fourteen
  /// days, the two kinds of phone, and those gone.
  static ReadersSum _row(KeptNums k) {
    final r = k.n, days = r.sublist(8, 22);
    return ReadersSum(
        at: k.at, part: k.part, ios: r[22], android: r[23], gone7: r[24], gone30: r[25],
        all: r[0], today: days.last, known: r[1] < 0 || days.last < 0 ? -1 : max(0, days.last - r[1]), yesterday: days[12], days: days, now: r.sublist(2, 5), before: r.sublist(5, 8));
  }

  /// Those brought last today, for the page to stand on until the new ones come (or if they do not).
  static Future<ReadersSum?> kept() async {
    if (peek != null) return null;
    final k = await KeptNums.read(_key);
    return k == null || k.n.length != 26 ? null : _row(k);
  }

  static Future<ReadersSum> read() async {
    if (peek != null) return peek!;
    final c = FirebaseFirestore.instance.collection('use');
    final d = useDay();
    Query<Map<String, dynamic>> on(int day, String k) => c.where('h.d$day.$k', isGreaterThanOrEqualTo: 0);
    // one that could not be brought is -1, and hides none of the others
    Future<int> n(Query<Map<String, dynamic>> q) async {
      try {
        return (await q.count().get()).count ?? -1;
      } catch (_) {
        return -1;
      }
    }

    Future<int> s(int day, String k) async {
      try {
        return (await on(day, k).aggregate(sum('h.d$day.$k')).get()).getSum('h.d$day.$k')?.round() ?? 0;
      } catch (_) {
        return -1;
      }
    }

    Query<Map<String, dynamic>> gone(int days) => c.where('l', isGreaterThan: 0).where('l', isLessThanOrEqualTo: d - days);
    final at = DateTime.now().millisecondsSinceEpoch;
    final r = await Future.wait([
      n(c.where('l', isGreaterThan: 0)),
      n(c.where('l', isEqualTo: d).where('u', isEqualTo: '')),
      s(d, 'r'), s(d, 'l'), s(d, 't'),
      s(d - 1, 'r'), s(d - 1, 'l'), s(d - 1, 't'),
      for (var i = 13; i >= 0; i--) n(on(d - i, 'r')),
      n(c.where('o', isEqualTo: 'ios')), n(c.where('o', isEqualTo: 'android')), n(gone(7)), n(gone(30)),
    ]);
    if (r.every((x) => x < 0)) throw StateError('none of the numbers came');
    final k = KeptNums.over(await KeptNums.read(_key), r, at);
    // the row is of one day: the day may have turned while they were on their way
    if (useDay() == d) await k.keep(_key);
    return _row(k);
  }

  /// A page of them, the last seen first.
  static Future<List<ReaderUse>> page({ReaderUse? after, int n = 40}) async {
    if (peekList != null) return after == null ? peekList! : const [];
    var q = FirebaseFirestore.instance.collection('use').where('at', isGreaterThan: 0).orderBy('at', descending: true).limit(n);
    if (after != null) q = q.startAfter([after.at]);
    return [for (final d in (await q.get()).docs) ReaderUse.of(d.id, d.data())];
  }
}

/// The children's mode over all the copies of the app: counted by the server itself, a few reads for all of it.
class KidsSum {
  /// Who has begun it, who was in it today and in the last seven days; those with the parent's code, and those locked now.
  final int all, today, week, coded, locked;

  /// The stages done by all of them together, their stars and their minutes.
  final int stages, stars, minutes;

  /// How many on each road (easy, middle, strong), and how many have done so many stages or more ([marks]).
  final List<int> levels, over;
  static const marks = [5, 10, 25, 50, 100];
  const KidsSum({this.all = 0, this.today = 0, this.week = 0, this.coded = 0, this.locked = 0, this.stages = 0, this.stars = 0, this.minutes = 0, this.levels = const [0, 0, 0], this.over = const [0, 0, 0, 0, 0]});

  static KidsSum? peek;
  static List<KidUse>? peekTop;

  static Future<KidsSum> read() async {
    if (peek != null) return peek!;
    final c = FirebaseFirestore.instance.collection('use');
    // a number that could not be brought is a dash (-1), and does not hide the others
    Future<int> n(Query<Map<String, dynamic>> q) async {
      try {
        return (await q.count().get()).count ?? 0;
      } catch (_) {
        return -1;
      }
    }

    Future<int> s(String k) async {
      try {
        return (await c.where('h.k.$k', isGreaterThanOrEqualTo: 0).aggregate(sum('h.k.$k')).get()).getSum('h.k.$k')?.round() ?? 0;
      } catch (_) {
        return -1;
      }
    }

    final d = KidsStore.dayNo();
    final r = await Future.wait([
      n(c.where('h.k.n', isGreaterThanOrEqualTo: 0)),
      n(c.where('h.k.l', isGreaterThanOrEqualTo: d)),
      n(c.where('h.k.l', isGreaterThanOrEqualTo: d - 6)),
      n(c.where('h.k.p', isEqualTo: 1)),
      n(c.where('h.k.o', isEqualTo: 1)),
      s('n'), s('t'), s('m'),
      for (var v = 0; v < 3; v++) n(c.where('h.k.v', isEqualTo: v)),
      for (final m in marks) n(c.where('h.k.n', isGreaterThanOrEqualTo: m)),
    ]);
    return KidsSum(all: r[0], today: r[1], week: r[2], coded: r[3], locked: r[4], stages: r[5], stars: r[6], minutes: r[7], levels: r.sublist(8, 11), over: r.sublist(11));
  }

  /// The furthest ten.
  static Future<List<KidUse>> top() async {
    if (peekTop != null) return peekTop!;
    final q = await FirebaseFirestore.instance.collection('use').where('h.k.n', isGreaterThan: 0).orderBy('h.k.n', descending: true).limit(10).get();
    return [for (final d in q.docs) KidUse.of(d.id, d.data())];
  }
}

/// One child's road, by the copy of the app he learns on; never his name.
class KidUse {
  final ReaderUse who;
  final int stages, stars, stage, days, minutes, last;
  final bool coded, locked;
  const KidUse(this.who, {this.stages = 0, this.stars = 0, this.stage = 0, this.days = 0, this.minutes = 0, this.last = 0, this.coded = false, this.locked = false});
  static KidUse of(String id, Map<String, dynamic> m) {
    final k = (m['h'] as Map?)?['k'] as Map? ?? const {};
    int n(String x) => k[x] is num ? (k[x] as num).toInt() : 0;
    return KidUse(ReaderUse.of(id, m), stages: n('n'), stars: n('t'), stage: n('s'), days: n('d'), minutes: n('m'), last: n('l'), coded: n('p') == 1, locked: n('o') == 1);
  }
}

/// One day of the app's use. Every copy's paper keeps its last fourteen days alone, so the server can tell a
/// day for two weeks only: what was brought is kept on the developer's phone, and an older day is shown from there.
class DayUse {
  /// Who used it that day, who began it on that day, and who has not opened it since. -1: not known.
  final int count, fresh, left;

  /// Minutes of reading and of listening, and recitations.
  final int read, listen, recite;

  /// How many times people came to the app that day (each phone counts its own openings; -1: not known, and the
  /// copies of the app from before 2026-12-31 do not tell it).
  final int visit;

  /// The day these were brought.
  final int at;
  const DayUse({this.count = -1, this.fresh = -1, this.left = -1, this.read = -1, this.listen = -1, this.recite = -1, this.at = 0, this.visit = -1});
  bool get whole => read >= 0 && listen >= 0 && recite >= 0 && fresh >= 0;

  /// How far back the server can tell.
  static const int window = 13;
  static Map<int, DayUse> kept = {};
  static Map<int, DayUse>? peek;
  static bool _got = false;

  static Future<void> load() async {
    if (peek != null) {
      kept = {...peek!};
      return;
    }
    if (_got) return;
    _got = true;
    try {
      final m = jsonDecode((await SharedPreferences.getInstance()).getString('useDays') ?? '{}') as Map;
      kept = {
        for (final e in m.entries)
          if (e.value is List && ((e.value as List).length == 7 || (e.value as List).length == 8)) int.parse('${e.key}'): _of([for (final x in e.value as List) (x as num).toInt()]),
      };
    } catch (_) {}
  }

  static DayUse _of(List<int> v) => DayUse(count: v[0], fresh: v[1], left: v[2], read: v[3], listen: v[4], recite: v[5], at: v[6], visit: v.length > 7 ? v[7] : -1);

  static Future<void> _save() async {
    if (peek != null) return;
    try {
      await (await SharedPreferences.getInstance())
          .setString('useDays', jsonEncode({for (final e in kept.entries) '${e.key}': [e.value.count, e.value.fresh, e.value.left, e.value.read, e.value.listen, e.value.recite, e.value.at, e.value.visit]}));
    } catch (_) {}
  }

  /// A later count of a day never lowers what was known of it: a copy that is deleted, or whose paper has gone
  /// past that day, still used the app on it. Only those who have not come back may become fewer.
  static void _keep(int day, DayUse n) {
    final o = kept[day] ?? const DayUse();
    kept[day] = DayUse(
        count: max(o.count, n.count), fresh: max(o.fresh, n.fresh), left: n.left >= 0 ? n.left : o.left,
        read: max(o.read, n.read), listen: max(o.listen, n.listen), recite: max(o.recite, n.recite), at: max(o.at, n.at), visit: max(o.visit, n.visit));
  }

  /// The counts of the fourteen days, as the page has just brought them.
  static Future<void> counts(List<int> days, int today) async {
    for (final (i, n) in days.indexed) {
      final d = today - days.length + 1 + i;
      if (d < today && (n > 0 || kept.containsKey(d))) _keep(d, DayUse(count: n));
    }
    await _save();
  }

  /// All that is known of a day, brought from the server where it can still tell (six small counts).
  static Future<DayUse?> of(int day) async {
    final today = useDay();
    if (peek != null || day < today - window) return kept[day];
    final c = FirebaseFirestore.instance.collection('use');
    Future<int> safe(Future<int> f) => f.catchError((Object _) => -1);
    Query<Map<String, dynamic>> on(String k) => c.where('h.d$day.$k', isGreaterThanOrEqualTo: 0);
    Future<int> n(Query<Map<String, dynamic>> q) async => (await q.count().get()).count ?? 0;
    Future<int> s(String k) async => (await on(k).aggregate(sum('h.d$day.$k')).get()).getSum('h.d$day.$k')?.round() ?? 0;
    final r = await Future.wait([
      safe(n(on('r'))), safe(n(c.where('f', isEqualTo: day))), safe(n(c.where('l', isEqualTo: day))), safe(s('r')), safe(s('l')), safe(s('t')),
      safe(s('v')),
    ]);
    if (r.every((x) => x < 0)) return kept[day];
    _keep(day, _of([...r.take(6), today, r[6]]));
    await _save();
    return kept[day];
  }

  /// Keeps the days that would soon be out of the server's reach: each past day once, and once more at the end
  /// of its two weeks, for a phone tells of a day only when it is next opened.
  static Future<void> fill() async {
    if (peek != null || ReadersSum.peek != null) return;
    final today = useDay();
    for (var d = today - window; d < today; d++) {
      final k = kept[d];
      if (k != null && k.whole && (today - d < window - 2 || k.at - d >= window - 2)) continue;
      await of(d);
    }
  }

  /// The first day that can be looked at.
  static int first(int today) => kept.keys.where((d) => d > 0).fold(today - window, min);

  /// Those who used it on a day, the one who read most first; and the paper to go on after.
  static Future<(List<ReaderUse>, DocumentSnapshot<Map<String, dynamic>>?)> readers(int day, {DocumentSnapshot<Map<String, dynamic>>? after, int n = 40}) async {
    if (ReadersSum.peekList != null) return ([for (final r in ReadersSum.peekList!) if (r.lately.containsKey(day)) r], null);
    var q = FirebaseFirestore.instance.collection('use').where('h.d$day.r', isGreaterThanOrEqualTo: 0).orderBy('h.d$day.r', descending: true).limit(n);
    if (after != null) q = q.startAfterDocument(after);
    final l = (await q.get()).docs;
    return ([for (final d in l) ReaderUse.of(d.id, d.data())], l.length < n ? null : l.last);
  }
}
