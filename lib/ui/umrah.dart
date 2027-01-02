import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart' hide Icon, MaterialPageRoute;
import 'package:flutter/services.dart';
import '../services/share.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/cloud.dart';
import '../services/majlis_store.dart' show kSite;
import '../services/promo.dart';
import '../services/readers.dart' show DevGuests;
import '../services/refs.dart';
import '../services/store.dart';
import '../services/umrah_list.dart';
import '../services/umrah_pts.dart';
import '../services/settings.dart';
import 'account.dart';
import 'browse_kit.dart';
import 'durar_account.dart' show SignInMarks, SignInPane;
import '../services/lite.dart';
import 'notices.dart';
import 'common.dart';
import 'adhkar.dart';
import 'page_route.dart';
import 'quiz.dart';
import 'readers_dev.dart' show kGuestGreen;
import 'reciters_screen.dart';
import 'search.dart';
import 'tasmee.dart';
import 'umrah_one.dart' show openEntrant;

/// One who reached the draw: his name, his land, his chances, how many of those who joined by him did so with an account, how many joined by him, and his own points of use.
typedef UmrahRow = (String, String, int, int, int, int);

/// 12500 as 12,500
String umrahNum(int v) {
  final t = v.abs().toString();
  final b = StringBuffer(v < 0 ? '-' : '');
  for (var i = 0; i < t.length; i++) {
    if (i > 0 && (t.length - i) % 3 == 0) b.write(',');
    b.write(t[i]);
  }
  return b.toString();
}

/// The contest as a whole, for the developer alone: how many joined and when, how far they have come
/// toward the draw, what came of their links, and where they are from.
class UmrahStats {
  final int all, today, week, inDraw, opens, joins, sharers, unopened, zero, median, gate;

  /// By how far toward the draw: under 10%, 10 to 30, 30 to 60, 60 to 100, reached.
  final List<int> steps;
  final List<(String, int)> lands;
  const UmrahStats({required this.all, required this.today, required this.week, required this.inDraw, required this.opens, required this.joins, required this.sharers, required this.unopened, required this.zero, required this.median, required this.gate, required this.steps, required this.lands});

  Map<String, dynamic> toJson() => {
        'n': [all, today, week, inDraw, opens, joins, sharers, unopened, zero, median, gate],
        's': steps,
        'l': [for (final e in lands) [e.$1, e.$2]],
      };

  /// Null where what was kept cannot be read (an older shape of it).
  static UmrahStats? fromJson(Map<String, dynamic> m) {
    try {
      final n = [for (final x in m['n'] as List) (x as num).toInt()];
      final s = [for (final x in m['s'] as List) (x as num).toInt()];
      if (n.length != 11 || s.length != 5) return null;
      return UmrahStats(
          all: n[0], today: n[1], week: n[2], inDraw: n[3], opens: n[4], joins: n[5], sharers: n[6], unopened: n[7], zero: n[8], median: n[9], gate: n[10],
          steps: s, lands: [for (final e in m['l'] as List) ('${(e as List)[0]}', (e[1] as num).toInt())]);
    } catch (_) {
      return null;
    }
  }
}

/// The prizes, in the order the draw gives them.
const List<String> kUmrahPrizes = ['عمرة كاملة', 'تأشيرة عمرة', '100 دولار'];

/// Those who take part in the contest, as everyone sees them: a name and a land, nothing else. What
/// the developer needs to reach a winner goes to him alone, by a message.
class UmrahPeople {
  /// Names laid in by hand, for the pictures taken of the app's pages.
  static List<(String, String)>? peek;

  /// For the pictures only: how many opened and joined.
  static (int, int)? peekCount;

  /// For the pictures only: the window that asks who invited him opens by itself.
  static bool peekBy = false;

  /// For the developer alone: when each of them registered (or last wrote his name), by the name of his paper.
  static final Map<String, int> when = {};
  static void _keep(DocumentSnapshot<Map<String, dynamic>> d) {
    final at = (d.data()?['at'] as num?)?.toInt() ?? 0;
    if (at > 0) when[d.id] = at;
  }

  /// «سجّل قبل 17 ساعة • 28-12-2026، 6:10 م».
  static String joined(int at, {DateTime? now}) {
    final m = ((now ?? DateTime.now()).millisecondsSinceEpoch - at) ~/ 60000;
    String n(int v, String one, String two, String few, String many) => v == 1 ? one : (v == 2 ? two : '${ar(v)} ${v <= 10 ? few : many}');
    final ago = m < 1
        ? 'الآن'
        : m < 60
            ? 'قبل ${n(m, 'دقيقة', 'دقيقتين', 'دقائق', 'دقيقة')}'
            : m < 48 * 60
                ? 'قبل ${n(m ~/ 60, 'ساعة', 'ساعتين', 'ساعات', 'ساعة')}'
                : 'قبل ${n(m ~/ 1440, 'يوم', 'يومين', 'أيام', 'يومًا')}';
    final d = DateTime.fromMillisecondsSinceEpoch(at);
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    return 'سجّل $ago • ${ar(d.day)}-${ar(d.month)}-${ar(d.year)}، ${ar(h)}:${ar(d.minute).padLeft(2, ar(0))} ${d.hour < 12 ? 'ص' : 'م'}';
  }

  /// For the pictures only: the page as the developer sees it, each name with its moment.
  static Map<String, int>? peekWhen;
  static bool get _dev => peekWhen != null || Cloud.I.isDev;
  static String of((String, String, String) e) {
    if (!_dev) return '';
    final at = peekWhen?[e.$1] ?? when[e.$3] ?? 0;
    return at > 0 ? joined(at) : '';
  }

  /// [inDraw]: only those whose score has reached the draw (names alone; no one sees another's score).
  static Stream<List<(String, String, String)>> watch({bool inDraw = false}) {
    final p = peek;
    if (p != null) {
      final d = peekIn;
      if (inDraw && d != null) return Stream.value([for (final (k, e) in d.take(60).indexed) (e.$1, e.$2, 'in$k')]);
      return Stream.value([for (final e in inDraw ? p.take(2) : p) (e.$1, e.$2, '')]);
    }
    // the developer sees each as he comes, with his moment; everyone else reads the one paper that holds them all
    return Cloud.I.isDev ? _live(inDraw) : _kept(inDraw);
  }

  /// The names from the one paper all read (umrahList): one read for the page, and one for each change of it
  /// while the page is open. Where that paper is not there, cannot be read, or has grown old and this reader
  /// cannot mend it, the names are read from everyone's papers as before ([_live]).
  static Stream<List<(String, String, String)>> _kept(bool inDraw) {
    late final StreamController<List<(String, String, String)>> out;
    StreamSubscription<dynamic>? a, b;
    Timer? wait;
    var asked = false, shut = false, mine = false, heard = false;
    void live() {
      if (shut || b != null) return;
      b = _live(inDraw).listen(out.add, onError: (_) {});
    }

    // only one who takes part may write that paper: he reads it whole again when it is old. Where he could
    // not, the papers themselves are read.
    Future<void> mend() async {
      if (asked) return;
      asked = true;
      if (!await UmrahList.mend(inDraw)) live();
    }

    Future<void> start() async {
      try {
        mine = Cloud.I.part.isNotEmpty && Refs.joined(await SharedPreferences.getInstance());
      } catch (_) {}
      if (shut) return;
      // the page never waits on that paper: where it says nothing for some seconds, the papers themselves are read
      wait = Timer(const Duration(seconds: 4), () {
        if (!heard) live();
      });
      try {
        a = UmrahList.doc(inDraw).snapshots().listen((d) {
          if (shut) return;
          heard = true;
          final k = UmrahList.read(d.data());
          final age = DateTime.now().millisecondsSinceEpoch - (k?.full ?? 0);
          // not there: the papers themselves are read, and one who takes part makes it for those after him
          if (k == null) {
            live();
            if (mine) unawaited(mend());
            return;
          }
          if (age > UmrahList.fresh) {
            // grown old: one who can mend it shows it and mends it; one who cannot reads the papers themselves
            if (!mine && age > UmrahList.old) return live();
            if (mine) unawaited(mend());
          }
          b?.cancel();
          b = null;
          out.add(taken(k, inDraw));
        }, onError: (_) {
          heard = true;
          live();
        });
      } catch (_) {
        heard = true;
        live();
      }
    }

    out = StreamController<List<(String, String, String)>>(
      onListen: () => unawaited(start()),
      onCancel: () {
        shut = true;
        wait?.cancel();
        a?.cancel();
        b?.cancel();
      },
    );
    return out.stream;
  }

  /// The kept paper as the page shows it; and where the names after it begin.
  static List<(String, String, String)> taken(UmrahKept k, bool inDraw) {
    if (!inDraw) {
      final low = k.l.fold<int>(0, (a, e) => e.at > 0 && (a == 0 || e.at < a) ? e.at : a);
      oldestAt = k.more ? low : 0;
    } else {
      _lastIn = null;
      _lastInId = k.more && k.l.isNotEmpty ? k.l.last.id : null;
    }
    final l = [for (final e in k.l) (Refs.label(e.n, e.k), e.c, e.id)];
    l.shuffle(math.Random(DateTime.now().day));
    return l;
  }

  static Stream<List<(String, String, String)>> _live(bool inDraw) {
    try {
      final c = FirebaseFirestore.instance.collection('umrah');
      return (inDraw ? c.where('in', isEqualTo: true).limit(60) : c.orderBy('at', descending: true).limit(60)).snapshots().map((q) {
        q.docs.forEach(_keep);
        if (!inDraw) {
          var low = 0;
          for (final d in q.docs) {
            final at = (d.data()['at'] as num?)?.toInt() ?? 0;
            if (at > 0 && (low == 0 || at < low)) low = at;
          }
          oldestAt = q.docs.length < 60 ? 0 : low;
        } else {
          _lastIn = q.docs.length < 60 ? null : q.docs.last;
          _lastInId = null;
        }
        final l = [for (final d in q.docs) (Refs.label('${d.data()['n'] ?? ''}', (d.data()['k'] as num?)?.toInt() ?? 0), '${d.data()['c'] ?? ''}'.trim(), d.id)];
        // not a ranking: they pass in no order of merit (the developer sees who came last first)
        if (inDraw || !Cloud.I.isDev) l.shuffle(math.Random(DateTime.now().day));
        return l;
      }).handleError((_) {});
    } catch (_) {
      return const Stream.empty();
    }
  }

  /// The moment of the oldest name among the first sixty the page shows, or 0 where they are all there
  /// are: the names before it are read from there, sixty at a time, as the reader goes down the list.
  static int oldestAt = 0;

  /// The sixty names before [at], and the moment of the oldest of them; null where they could not be read.
  static Future<(List<(String, String, String)>, int)?> older(int at) async {
    if (peek != null || at <= 0) return (const <(String, String, String)>[], 0);
    try {
      final q = await FirebaseFirestore.instance.collection('umrah').orderBy('at', descending: true).startAfter([at]).limit(60).get();
      var low = at;
      final l = <(String, String, String)>[];
      for (final d in q.docs) {
        _keep(d);
        final m = d.data();
        final t = (m['at'] as num?)?.toInt() ?? 0;
        if (t > 0 && t < low) low = t;
        l.add((Refs.label('${m['n'] ?? ''}', (m['k'] as num?)?.toInt() ?? 0), '${m['c'] ?? ''}'.trim(), d.id));
      }
      return (l, q.docs.length < 60 ? 0 : low);
    } catch (_) {
      return null;
    }
  }

  /// Those in the draw have no last number: the first sixty are watched, and the ones after them are read
  /// sixty at a time as the passing names come near their end. [first] starts from the end of the first sixty.
  /// True while there may be more after these; null where they could not be read.
  static DocumentSnapshot<Map<String, dynamic>>? _lastIn, _nextIn;

  /// Where the first sixty came from the one paper all read: the name of the last of them.
  static String? _lastInId;
  static List<(String, String)>? peekIn;
  static Future<(List<(String, String, String)>, bool)?> moreIn({required bool first, int have = 60}) async {
    final d = peekIn;
    if (d != null) return ([for (final (k, e) in d.indexed.skip(have).take(60)) (e.$1, e.$2, 'in$k')], d.length > have + 60);
    var from = first ? _lastIn : _nextIn;
    if (peek != null || (from == null && !(first && _lastInId != null))) return (const <(String, String, String)>[], false);
    try {
      // the names after the last of the kept sixty: his own paper says where they begin (one read)
      if (from == null) {
        from = await FirebaseFirestore.instance.collection('umrah').doc(_lastInId).get();
        if (!from.exists) return (const <(String, String, String)>[], false);
      }
      final q = await FirebaseFirestore.instance.collection('umrah').where('in', isEqualTo: true).startAfterDocument(from).limit(60).get();
      _nextIn = q.docs.length < 60 ? null : q.docs.last;
      q.docs.forEach(_keep);
      return ([for (final x in q.docs) (Refs.label('${x.data()['n'] ?? ''}', (x.data()['k'] as num?)?.toInt() ?? 0), '${x.data()['c'] ?? ''}'.trim(), x.id)], _nextIn != null);
    } catch (_) {
      return null;
    }
  }

  /// How many are in the draw in all: one count, asked only where there are more than the first sixty.
  static int? totalIn;
  static Future<void> countIn() async {
    if (peekIn != null) {
      totalIn = peekIn!.length;
      return;
    }
    if (peek != null) return;
    try {
      totalIn = (await FirebaseFirestore.instance.collection('umrah').where('in', isEqualTo: true).count().get()).count ?? totalIn;
    } catch (_) {}
  }

  /// How many have registered in all, where it is not known yet: one count, not a read of each.
  static Future<void> countAll() async {
    if (peek != null) {
      total ??= peekAll;
      return;
    }
    if (total != null) return;
    try {
      total = (await FirebaseFirestore.instance.collection('umrah').count().get()).count ?? total;
    } catch (_) {}
  }

  static List<(String, String)>? _late;
  static int _lateAt = 0;

  /// How many have registered in all (read with the names below); and the same for the pictures.
  static int? total;
  static int? peekAll;

  /// For the pictures only: the developer's numbers.
  static UmrahStats? peekStats;
  static UmrahStats? _stats;
  static int _statsAt = 0;

  /// Each one's points as they were at the last count of the numbers, by his paper's name: for the developer alone,
  /// shown beside the names (asked 2027-01-02: «بجانب كل شخص أرى كم درجته… بنفس القراءات»). They come from the very
  /// reads of that count and cost none of their own; kept on the phone with it. One who joined after the count has
  /// none until the next.
  static Map<String, int> scores = {};

  /// Brings the points kept on the phone, once (nothing is read from the server).
  static Future<void> scoresKept() async {
    if (scores.isNotEmpty) return;
    try {
      final raw = (await SharedPreferences.getInstance()).getString('umrahScores');
      if (raw != null) scores = {for (final e in (jsonDecode(raw) as Map).entries) '${e.key}': (e.value as num).toInt()};
    } catch (_) {}
  }

  /// When the numbers in hand were counted (0: never).
  static int get statsAt => _statsAt;
  static const _statsKeep = 6 * 3600000;

  /// The developer's numbers, counted from everyone's papers: about three reads for each one registered,
  /// so they are kept a while and counted anew only when he asks.
  static Future<UmrahStats?> stats({bool fresh = false}) async {
    if (peekStats != null) return peekStats;
    final now = DateTime.now();
    if (!fresh && _stats != null && now.millisecondsSinceEpoch - _statsAt < _statsKeep) return _stats;
    // The numbers last counted are kept on the phone and shown again as they are, costing nothing: they
    // are counted anew only when he asks («احسب من جديد»), or when they are older than six hours.
    if (!fresh) {
      try {
        final sp = await SharedPreferences.getInstance();
        final at = sp.getInt('umrahStatsAt') ?? 0;
        final raw = sp.getString('umrahStats');
        if (raw != null && now.millisecondsSinceEpoch - at < _statsKeep) {
          final v = UmrahStats.fromJson(jsonDecode(raw) as Map<String, dynamic>);
          if (v != null) {
            _stats = v;
            _statsAt = at;
            return v;
          }
        }
      } catch (_) {}
    }
    try {
      final db = FirebaseFirestore.instance;
      final gate = PromoStore.I.gate;
      final per = gate * 1000;
      final q = await db.collection('umrah').get();
      final docs = q.docs;
      final pts = <String, int>{};
      try {
        final pq = await db.collection('umrahPts').get();
        for (final d in pq.docs) {
          pts[d.id] = (d.data()['p'] as num?)?.toInt() ?? 0;
        }
      } catch (_) {}
      // what came of one's link: how many opened it and how many joined by it
      Future<Map<String, dynamic>?> seenOf(String r) async {
        if (r.isEmpty) return null;
        try {
          return (await db.collection('refs').doc(r).get()).data();
        } catch (_) {
          return null;
        }
      }

      final day0 = DateTime(now.year, now.month, now.day).millisecondsSinceEpoch;
      final week0 = now.millisecondsSinceEpoch - 7 * 86400000;
      var today = 0, week = 0, inDraw = 0, opens = 0, joins = 0, sharers = 0, unopened = 0, zero = 0;
      final steps = [0, 0, 0, 0, 0];
      final lands = <String, int>{};
      final scores = <int>[];
      final each = <String, int>{};
      for (var i = 0; i < docs.length; i += 20) {
        final part = docs.skip(i).take(20).toList();
        final seen = await Future.wait([for (final d in part) seenOf('${d.data()['r'] ?? ''}')]);
        for (var k = 0; k < part.length; k++) {
          final m = part[k].data();
          final at = (m['at'] as num?)?.toInt() ?? 0;
          if (at >= day0) today++;
          if (at >= week0) week++;
          final o = (seen[k]?['o'] as num?)?.toInt() ?? 0;
          final j = (seen[k]?['j'] as num?)?.toInt() ?? 0;
          opens += o;
          joins += j;
          if (j > 0) sharers++;
          if (o == 0 && j == 0) unopened++;
          final score = j * UmrahPts.invite + (pts[part[k].id] ?? 0);
          each[part[k].id] = score;
          scores.add(score);
          if (score == 0) zero++;
          final f = per <= 0 ? 0.0 : score / per;
          if (f >= 1) {
            inDraw++;
            steps[4]++;
          } else {
            steps[f < 0.1 ? 0 : (f < 0.3 ? 1 : (f < 0.6 ? 2 : 3))]++;
          }
          final land = '${m['c'] ?? ''}'.trim();
          lands[land] = (lands[land] ?? 0) + 1;
        }
      }
      scores.sort();
      final top = lands.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
      _stats = UmrahStats(
        all: docs.length,
        today: today,
        week: week,
        inDraw: inDraw,
        opens: opens,
        joins: joins,
        sharers: sharers,
        unopened: unopened,
        zero: zero,
        median: scores.isEmpty ? 0 : scores[scores.length ~/ 2],
        gate: gate,
        steps: steps,
        lands: [for (final e in top.take(10)) (e.key, e.value)],
      );
      _statsAt = now.millisecondsSinceEpoch;
      UmrahPeople.scores = each;
      try {
        final sp = await SharedPreferences.getInstance();
        await sp.setString('umrahStats', jsonEncode(_stats!.toJson()));
        await sp.setString('umrahScores', jsonEncode(each));
        await sp.setInt('umrahStatsAt', _statsAt);
      } catch (_) {}
      return _stats;
    } catch (_) {
      return null;
    }
  }

  /// The last to register, for the names that pass at the head of the page: enough of them that they
  /// seldom come round twice while a reader looks. Read once and kept on the phone a while, so the page
  /// costs a few reads however often it is opened.
  static Future<List<(String, String)>> latest() async {
    final p = peek;
    if (p != null) {
      total = peekAll;
      return p;
    }
    const keep = 20 * 60000;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (_late != null && now - _lateAt < keep) return _late!;
    SharedPreferences? sp;
    try {
      sp = await SharedPreferences.getInstance();
      if (_late == null) {
        final raw = sp.getString('umrahLate');
        if (raw != null) {
          final l = [for (final e in jsonDecode(raw) as List) ('${(e as List)[0]}', '${e[1]}')];
          if (l.isNotEmpty) {
            _late = l;
            _lateAt = sp.getInt('umrahLateAt') ?? 0;
            total = sp.getInt('umrahLateN');
            if (now - _lateAt < keep) return l;
          }
        }
      }
    } catch (_) {}
    try {
      final c = FirebaseFirestore.instance.collection('umrah');
      // The names the phone has are kept, and only those who came after the last of them are asked for:
      // a look at the page costs one read where nobody new has come, in place of forty. Once a day they
      // are all read anew, so a name taken away does not stay.
      final old = _late;
      final top = sp?.getInt('umrahLateTop') ?? 0;
      final part = old != null && old.isNotEmpty && top > 0 && now - (sp?.getInt('umrahLateFull') ?? 0) < 24 * 3600000;
      final q = await (part ? c.where('at', isGreaterThan: top) : c).orderBy('at', descending: true).limit(40).get();
      if (part && _seenAt < top) _seenAt = top;
      _seen(q.docs);
      final got = [for (final d in q.docs) (Refs.label('${d.data()['n'] ?? ''}', (d.data()['k'] as num?)?.toInt() ?? 0), '${d.data()['c'] ?? ''}'.trim())];
      final l = part ? [...got, ...old].take(40).toList() : got;
      _late = l;
      _lateAt = now;
      if (!part || q.docs.isNotEmpty || total == null) {
        try {
          // how many in all: one count, not a read of each
          total = (await c.count().get()).count ?? total;
        } catch (_) {}
      }
      try {
        await sp?.setString('umrahLate', jsonEncode([for (final e in l) [e.$1, e.$2]]));
        await sp?.setInt('umrahLateAt', now);
        if (_seenAt > 0) await sp?.setInt('umrahLateTop', _seenAt);
        if (!part) await sp?.setInt('umrahLateFull', now);
        if (total != null) await sp?.setInt('umrahLateN', total!);
      } catch (_) {}
      return l;
    } catch (_) {
      return _late ?? const [];
    }
  }

  /// How many joined in a minute, by the last of them: the names pass by it, quicker when many come.
  static double rate = 0;

  /// The last moment among those already seen, so that only what came after it is asked for.
  static int _seenAt = 0;
  static void _seen(Iterable<QueryDocumentSnapshot<Map<String, dynamic>>> docs) {
    final now = DateTime.now().millisecondsSinceEpoch;
    for (final d in docs) {
      final at = (d.data()['at'] as num?)?.toInt() ?? 0;
      if (at <= now) _seenAt = math.max(_seenAt, at);
    }
  }

  /// While the page is before the eyes: those who joined, or gave their names, since the last look (twenty at
  /// most), and only where there are some, how many there are in all. One read where nothing is new.
  static Future<List<(String, String)>?> live() async {
    if (peek != null) return null;
    try {
      final c = FirebaseFirestore.instance.collection('umrah');
      if (_seenAt == 0) {
        _seen((await c.orderBy('at', descending: true).limit(1).get()).docs);
        total = (await c.count().get()).count ?? total;
        return const [];
      }
      final q = await c.where('at', isGreaterThan: _seenAt).orderBy('at', descending: true).limit(20).get();
      if (q.docs.isEmpty) return const [];
      final from = _seenAt;
      _seen(q.docs);
      // a phone whose clock runs ahead is not brought again and again
      if (_seenAt == from) return const [];
      total = (await c.count().get()).count ?? total;
      return [for (final d in q.docs.reversed) (Refs.label('${d.data()['n'] ?? ''}', (d.data()['k'] as num?)?.toInt() ?? 0), '${d.data()['c'] ?? ''}'.trim())];
    } catch (_) {
      return null;
    }
  }

  /// What the reader himself has just done, for the names that pass on his own page at once.
  static final ValueNotifier<(String, String)?> own = ValueNotifier(null);

  /// The names are brought anew the next time.
  static Future<void> stale() async {
    _lateAt = 0;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setInt('umrahLateAt', 0);
      // and read whole, not only what is new
      await p.setInt('umrahLateFull', 0);
    } catch (_) {}
  }

  /// His score has reached the draw: his name stands among «دخلوا السحب».
  static Future<void> mark() async {
    try {
      final p = await SharedPreferences.getInstance();
      if (p.getBool('umrahIn') == true || Cloud.I.part.isEmpty) return;
      await FirebaseFirestore.instance.collection('umrah').doc(Cloud.I.part).set({'in': true}, SetOptions(merge: true));
      await p.setBool('umrahIn', true);
      unawaited(UmrahList.reached(UmrahEntry(Cloud.I.part, n: p.getString('umrahName') ?? '', c: p.getString('umrahLand') ?? '', k: p.getInt('umrahNo') ?? 0)));
    } catch (_) {}
  }

  /// For the developer's draw: those who reached the gate, each with his chances. Beside the number his page
  /// shows stands how many of them joined with an account (each account once, held by the rules), for the
  /// developer to weigh before he approves.
  static Future<List<UmrahRow>?> eligible() async {
    try {
      final db = FirebaseFirestore.instance;
      final gate = PromoStore.I.gate;
      final q = await db.collection('umrah').get();
      final docs = [for (final d in q.docs) if ('${d.data()['r'] ?? ''}'.isNotEmpty) d];
      final out = <UmrahRow>[];
      for (var i = 0; i < docs.length; i += 20) {
        final part = docs.skip(i).take(20).toList();
        // those who came by him with an account: all the papers of his mark, less the guests' papers
        final sure = await Future.wait([
          for (final d in part)
            () async {
              final by = db.collection('umrahBy').where('r', isEqualTo: '${d.data()['r']}');
              final all = (await by.count().get()).count ?? 0;
              var guests = 0;
              try {
                guests = (await by.where('g', isEqualTo: true).count().get()).count ?? 0;
              } catch (_) {}
              return all - guests;
            }(),
        ]);
        final seen = await Future.wait([for (final d in part) db.collection('refs').doc('${d.data()['r']}').get()]);
        final own = await Future.wait([for (final d in part) db.collection('umrahPts').doc(d.id).get()]);
        for (var k = 0; k < part.length; k++) {
          final j = (seen[k].data()?['j'] as num?)?.toInt() ?? 0;
          final pts = (own[k].data()?['p'] as num?)?.toInt() ?? 0;
          final ch = (j * UmrahPts.invite + pts) ~/ (gate * 1000);
          if (ch > 0) out.add((Refs.label('${part[k].data()['n'] ?? ''}', (part[k].data()['k'] as num?)?.toInt() ?? 0), '${part[k].data()['c'] ?? ''}'.trim(), ch, sure[k], j, pts));
        }
      }
      return out;
    } catch (_) {
      return null;
    }
  }

  /// The draw itself: no one twice, and each as likely as his chances.
  static List<UmrahRow> pick(List<UmrahRow> from, int count) {
    final pool = [...from];
    final r = math.Random.secure();
    final out = <UmrahRow>[];
    while (out.length < count && pool.isNotEmpty) {
      final total = pool.fold<int>(0, (a, e) => a + e.$3);
      var x = r.nextInt(total);
      var i = 0;
      while (x >= pool[i].$3) {
        x -= pool[i].$3;
        i++;
      }
      out.add(pool.removeAt(i));
    }
    return out;
  }

  /// A reader says a name is not fit to be shown: one more on that name's count, once from a phone.
  /// 1 done, 0 he said it before, -1 he has not entered with his account, -2 it did not reach.
  static Future<int> flag(String id) async {
    try {
      final p = await SharedPreferences.getInstance();
      final done = p.getStringList('umrahFlagged') ?? const <String>[];
      if (done.contains(id)) return 0;
      if (!await Cloud.I.asGuest()) return -2;
      await FirebaseFirestore.instance.collection('umrahFlag').doc(id).set({'k': FieldValue.increment(1)}, SetOptions(merge: true));
      await p.setStringList('umrahFlagged', [...done, id]);
      return 1;
    } catch (_) {
      return -2;
    }
  }

  /// For the developer: the names said to be unfit, the most reported first: whose, the name, the land, how many said so.
  static Future<List<(String, String, String, int)>?> flagged() async {
    try {
      final db = FirebaseFirestore.instance;
      final q = await db.collection('umrahFlag').orderBy('k', descending: true).limit(100).get();
      final rs = await Future.wait([for (final d in q.docs) db.collection('umrah').doc(d.id).get()]);
      final out = <(String, String, String, int)>[];
      for (var i = 0; i < q.docs.length; i++) {
        final m = rs[i].data();
        if (m == null) continue;
        out.add((q.docs[i].id, Refs.label('${m['n'] ?? ''}', (m['k'] as num?)?.toInt() ?? 0), '${m['c'] ?? ''}'.trim(), (q.docs[i].data()['k'] as num?)?.toInt() ?? 0));
      }
      return out;
    } catch (_) {
      return null;
    }
  }

  /// The developer's word on a reported name: [drop] takes the name off the list of those who take part; either way its reports are cleared.
  static Future<bool> settleFlag(String id, {required bool drop}) async {
    try {
      final db = FirebaseFirestore.instance;
      if (drop) await db.collection('umrah').doc(id).delete();
      // off the list all read as one paper too, at once
      if (drop) await UmrahList.left(id).timeout(const Duration(seconds: 10), onTimeout: () {});
      await db.collection('umrahFlag').doc(id).delete();
      return true;
    } catch (_) {
      return false;
    }
  }
}

/// Whether the page of the prizes is in sight now: it stands in the bar as one of the sections, so the bar
/// marks it, a second press opens no second page, and another section takes its place at once.
final ValueNotifier<bool> umrahOpen = ValueNotifier<bool>(false);
int umrahShown = 0;

/// He joined from the pane of the invitation: the page opens at the writing of his name, once.
bool umrahJustJoined = false;
Route<dynamic>? umrahRoute;

/// «مسابقة العمرة»: the page behind the developer's card at the head of «تصفح». At its head stands the
/// House in a real picture; under it the reader's own card of taking part, made as the cloth of the Kaaba is made (black, its gold belt, its
/// door), set in a niche of stone; it leans under the finger. Under it, on a sheet of the page's own
/// face: what came of his link, the ways of sharing, the steps of sharing, those who take part passing
/// one after another, his registration, and the conditions the developer wrote.
class UmrahScreen extends StatefulWidget {
  /// Opened from the bar: it comes as the other sections come, whole and at once as it was left, with no piece
  /// of it rising into its place by itself.
  final bool section;
  const UmrahScreen({super.key, this.section = false});
  @override
  State<UmrahScreen> createState() => _UmrahScreenState();
}

/// For one who has joined: his card's numbers, as this phone last knew them, are read while the app is at rest,
/// and the picture of the House is opened, so that the first coming to the page is whole as well.
Future<void> warmUmrah(BuildContext context) async {
  try {
    if (!Lite.on.value) unawaited(precacheImage(const AssetImage('assets/images/kaaba.webp'), context));
    final p = await SharedPreferences.getInstance();
    final c = (p.getString('umrahCnt') ?? '').split(',');
    if (_UmrahScreenState._kept != null || !Refs.joined(p) || c.length != 2) return;
    final today = await UmrahPts.today();
    final code = await Refs.code();
    _UmrahScreenState._kept ??= (
      as: p.getString('umrahName') ?? '',
      land: p.getString('umrahLand') ?? '',
      no: p.getInt('umrahNo') ?? 0,
      reach: p.getBool('umrahReach') == true,
      done: true,
      count: (int.tryParse(c[0]) ?? 0, int.tryParse(c[1]) ?? 0),
      pts: UmrahPts.peek ?? p.getInt('umrahPts') ?? 0,
      today: today,
      code: code,
    );
  } catch (_) {}
}

class _UmrahScreenState extends State<UmrahScreen> {
  final _name = TextEditingController();
  final _land = TextEditingController();
  final _reach = TextEditingController();
  final _by = TextEditingController();
  bool _askBy = false;
  final _formKey = GlobalKey();
  String _code = '';
  (int, int)? _count;
  bool _loading = true, _busy = false, _done = false, _known = false;

  /// The developer alone may pass the pane of joining.
  bool _pass = false;
  String _as = '', _myLand = '';

  /// His number among those who joined; and, just after he joins, the page where his name is his to add or not.
  int _no = 0;
  bool _fill = false;

  /// The place this phone had before the app was deleted; and who invited him.
  Old? _old;
  String _from = '';
  bool _reachSent = false;

  /// The page is in four parts, one in sight at a time: his taking part, the day's tasks, the prizes, the people.
  int _tab = 0;
  // open from the first: how the score is counted is before his eyes (2026-12-28)
  bool _howOpen = true;
  final _sc = ScrollController();

  /// What the page last showed, kept while the app is open: coming back to it, the first moment already has
  /// it, as a section left and come back to. What is new is then asked for and corrects it, as always.
  static ({String as, String land, int no, bool reach, bool done, (int, int)? count, int pts, (bool, bool, bool, bool, bool, bool) today, String code})? _kept;
  void _keep() {
    if (!_known || _loading) return;
    _kept = (as: _as, land: _myLand, no: _no, reach: _reachSent, done: _done, count: _count, pts: _pts, today: _today, code: _code);
  }

  /// Whether he has turned to another part of the page: those come up softly, as they always did.
  bool _turned = false;
  Widget _rise(int i, Widget child) => widget.section && (i < 2 || !_turned) ? child : _Rise(i, child: child);

  @override
  void initState() {
    super.initState();
    final k = _kept;
    if (widget.section && k != null && k.done && UmrahPeople.peek == null) {
      _as = k.as;
      _myLand = k.land;
      _no = k.no;
      _reachSent = k.reach;
      _done = k.done;
      _count = k.count;
      _pts = k.pts;
      _today = k.today;
      _code = k.code;
      _known = true;
      _loading = false;
    }
    Cloud.I.addListener(_again);
    PromoStore.I.addListener(_again);
    umrahShown++;
    scheduleMicrotask(() => umrahOpen.value = umrahShown > 0);
    _load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    umrahRoute = ModalRoute.of(context);
  }

  @override
  void dispose() {
    _keep();
    Cloud.I.removeListener(_again);
    PromoStore.I.removeListener(_again);
    umrahShown = math.max(0, umrahShown - 1);
    if (umrahShown == 0) umrahRoute = null;
    scheduleMicrotask(() => umrahOpen.value = umrahShown > 0);
    _sc.dispose();
    _name.dispose();
    _land.dispose();
    _reach.dispose();
    _by.dispose();
    super.dispose();
  }

  bool _asking = false;
  void _again() {
    if (!mounted) return;
    setState(() {});
    // he has just entered with his account: if he registered before, his place comes back
    if (!_asking && Cloud.I.signedIn && _known) _bring();
  }

  Future<bool> _bring() async {
    _asking = true;
    final back = await Refs.restore();
    if (!mounted) return back;
    if (back) {
      _fill = false;
      await _load();
      UmrahPts.watchUse();
      if (mounted) toast(context, tr('عاد تسجيلك السابق ودرجتك'));
    }
    return back;
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    if (!mounted) return;
    void put() {
      _as = p.getString('umrahName') ?? '';
      _myLand = p.getString('umrahLand') ?? '';
      _no = p.getInt('umrahNo') ?? 0;
      _reachSent = p.getBool('umrahReach') == true;
      _done = Refs.joined(p);
      _known = true;
    }

    // one who joined on this phone finds his page at once, without waiting for the net: and with it his
    // numbers as they were last known (kept on the phone), which the net then only corrects. Before, the
    // page stood empty of them until three answers had come from the net, and then filled all at once.
    if (Refs.joined(p)) {
      final kept = (p.getString('umrahCnt') ?? '').split(',');
      final td = UmrahPeople.peekCount == null && kept.length == 2 ? await UmrahPts.today() : null;
      if (!mounted) return;
      setState(() {
        put();
        if (td != null && _loading) {
          _count = (int.tryParse(kept[0]) ?? 0, int.tryParse(kept[1]) ?? 0);
          _pts = UmrahPts.peek ?? p.getInt('umrahPts') ?? 0;
          _today = td;
          _loading = false;
        }
      });
      if (umrahJustJoined) {
        umrahJustJoined = false;
        _fill = _as.isEmpty;
        UmrahPeople.own.value = (Refs.label(_as, _no), _myLand);
        Refs.inviter().then((v) {
          if (mounted) setState(() => _from = v);
        });
      }
      unawaited(Refs.restore());
    } else {
      // his place is asked for by his account, or by the phone itself; a slow net does not hold the page
      if (UmrahPeople.peek == null) await Refs.restore().timeout(const Duration(seconds: 5), onTimeout: () => false).catchError((_) => false);
      if (!Refs.joined(p)) {
        final o = await Refs.old().timeout(const Duration(seconds: 4), onTimeout: () => null);
        final by = await Refs.inviter().timeout(const Duration(seconds: 4), onTimeout: () => '');
        _old = o;
        _from = by;
      }
      if (!mounted) return;
      setState(put);
    }
    final c = await Refs.code();
    if (!mounted) return;
    setState(() => _code = c);
    final f = await Refs.from();
    final was = await Refs.counted();
    final fresh = await Refs.fresh();
    if (mounted && f.isNotEmpty && _by.text.isEmpty) _by.text = f;
    final passed = p.getBool('umrahBySkip') == true;
    if (mounted) setState(() => _askBy = f.isEmpty && !was && fresh && !passed);
    if (mounted && UmrahPeople.peekBy) _askInviter();
    final n = UmrahPeople.peekCount ?? await Refs.mine();
    if (n != null && UmrahPeople.peekCount == null) await p.setString('umrahCnt', '${n.$1},${n.$2}');
    if (!mounted) return;
    final pts = await UmrahPts.mine();
    final td = await UmrahPts.today();
    if (!mounted) return;
    setState(() {
      // off the net, what was kept stays in sight
      _count = n ?? _count;
      _pts = pts;
      _today = td;
      _loading = false;
    });
    if (_done && _score >= _per) UmrahPeople.mark();
  }

  /// Said to one who writes a mark on a phone that was counted before.
  static const _taken = 'هذا الهاتف احتُسب من قبل لمن دعاه، ولا يُحتسب مرة أخرى';

  String get _link => '${kSite}go.html${_code.isEmpty ? '' : '?r=$_code'}';
  /// The ready message: what the app is, the prizes, the link, and his mark for one whose phone is not told of the link.
  ///
  /// His mark stands on a line of its own, so that it is picked up and copied alone; in WhatsApp it is
  /// marked as WhatsApp marks a code. (What is pasted into the app is cleaned of any mark round it.)
  String get _words => _wordsFor();

  String _wordsFor({bool wa = false}) => 'السلام عليكم ورحمة الله.\n'
      'بشرى: سارع الآن وادخل السحب على عمرة وجوائز في تطبيق «تبيان القرآن».\n'
      'تطبيق قرآن كله بلا إعلانات، وفيه:\n'
      '• المصحف والتفاسير ومعاني الكلمات.\n'
      '• تسمّع حفظك بصوتك فيصحّح لك، بدون إنترنت.\n'
      '• تلاوات لقرّاء كثيرين، وتشاهد الآيات مصمَّمة كالفيديو مع صوت القارئ.\n'
      '• الأذان وأوقات الصلاة والقبلة والأذكار.\n'
      '• «درر»: تقتبس من كتب أهل العلم وتنشر داخل التطبيق.\n'
      '• «اسأل تبيان»: مساعد بالذكاء الاصطناعي تسأله عن الآيات ومعانيها.\n'
      'وقريبًا إن شاء الله تتوفر فيه المقرأة، تقرأ فيها على شيخ.\n'
      '${_code.isEmpty ? '' : 'وإن سألك التطبيق عمّن دعاك فانسخ هذا الرمز واكتبه:\n${wa ? '`' : ''}${_code.toUpperCase()}${wa ? '`' : ''}\n'}'
      'حمّله من هذا الرابط:';

  void _share() => Share.share('$_words\n$_link');

  /// Straight to where most of the sharing happens, the words and the link already written.
  void _to(String where) {
    final t = Uri.encodeComponent('${_wordsFor(wa: true)}\n$_link');
    final u = where == 'wa' ? 'https://wa.me/?text=$t' : 'https://t.me/share/url?url=${Uri.encodeComponent(_link)}&text=${Uri.encodeComponent(_words)}';
    launchUrl(Uri.parse(u), mode: LaunchMode.externalApplication).catchError((_) => false);
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _link));
    if (mounted) toast(context, tr('تم النسخ'));
  }

  Future<void> _copyAll() async {
    await Clipboard.setData(ClipboardData(text: '$_words\n$_link'));
    if (mounted) toast(context, tr('نُسخت الرسالة، الصقها حيث تشاء'));
  }

  /// One press and he is in. Then, once, the page of his name, which he fills or passes.
  Future<void> _join() async {
    if (_busy) return;
    setState(() => _busy = true);
    final err = await Refs.join();
    if (!mounted) return;
    if (err != null) {
      setState(() => _busy = false);
      return toast(context, tr(err));
    }
    HapticFeedback.mediumImpact();
    unawaited(UmrahPeople.stale());
    unawaited(Refs.settle());
    unawaited(UmrahPts.watchUse());
    final p = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _done = true;
      _no = p.getInt('umrahNo') ?? 0;
      _as = p.getString('umrahName') ?? '';
      _myLand = p.getString('umrahLand') ?? '';
      // one whose place came back with its name is not asked again
      _fill = _as.isEmpty;
    });
    UmrahPeople.own.value = (Refs.label(_as, _no), _myLand);
    unawaited(_load());
  }

  /// The place he had on this phone before he deleted the app comes back to him.
  Future<void> _back(Old o) async {
    if (_busy) return;
    if (!o.guest) {
      await _enter();
      return;
    }
    setState(() => _busy = true);
    final ok = await Refs.take(o);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!ok) return toast(context, tr('تعذّر الرجوع. تحقّق من الإنترنت ثم أعد المحاولة.'));
    toast(context, tr('عاد تسجيلك السابق ودرجتك'));
    unawaited(UmrahPts.watchUse());
    await _load();
  }

  /// Keeps what he wrote of himself, and the mark of the one who invited him where he wrote one.
  Future<bool> _keepName(String name, String land) async {
    if (name.isNotEmpty && name.length < 2) {
      toast(context, tr('اكتب اسمك'));
      return false;
    }
    setState(() => _busy = true);
    final ok = await Refs.rename(name, land);
    if (!mounted) return false;
    setState(() => _busy = false);
    if (!ok) {
      toast(context, tr('تعذّر الإرسال. تحقّق من الإنترنت.'));
      return false;
    }
    unawaited(UmrahPeople.stale());
    if (name.isNotEmpty && name != _as) UmrahPeople.own.value = (name, land);
    setState(() {
      _as = name;
      _myLand = land;
    });
    return true;
  }

  Future<void> _fillGo() async {
    FocusManager.instance.primaryFocus?.unfocus();
    if (_askBy && _by.text.trim().isNotEmpty) {
      if (!await Refs.setFrom(_by.text)) {
        if (mounted) toast(context, tr('الرمز غير صحيح'));
        return;
      }
      final got = await Refs.settle();
      if (!mounted) return;
      setState(() => _askBy = false);
      if (got == -1) toast(context, tr(_taken));
    }
    final n = _name.text.trim(), l = _land.text.trim();
    if ((n.isNotEmpty || l.isNotEmpty) && !await _keepName(n, l)) return;
    if (mounted) setState(() => _fill = false);
  }

  /// His name and land from his own page: added, changed or taken away, whenever he likes.
  Future<void> _editName() async {
    _name.text = _as;
    _land.text = _myLand;
    final v = await showDialog<int>(
      context: context,
      builder: (x) => StatefulBuilder(
        builder: (x, set) => GlassDialog(
          title: Text(tr(_as.isEmpty ? 'أضف اسمك وبلدك' : 'اسمك وبلدك')),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              ..._nameFields(() => set(() {})),
              if (_as.isNotEmpty || _myLand.isNotEmpty) TextButton(onPressed: () => Navigator.pop(x, 2), child: Text(tr('احذف اسمي وبلدي'))),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(x), child: Text(tr('إلغاء'))),
            FilledButton(onPressed: () => Navigator.pop(x, 1), child: Text(tr('احفظ'))),
          ],
        ),
      ),
    );
    if (!mounted || v == null) return;
    if (v == 1 && await _keepName(_name.text.trim(), _land.text.trim()) && mounted) toast(context, tr('حُفظ'));
    if (v == 2 && await _keepName('', '') && mounted) toast(context, tr('حُذف اسمك، وبقيت مشاركًا برقمك'));
  }

  /// The name and the land, both his to give or not.
  List<Widget> _nameFields(VoidCallback again) {
    final soft = softInk(context);
    return [
      TextField(
        controller: _name,
        maxLength: 40,
        textInputAction: TextInputAction.done,
        decoration: InputDecoration(labelText: tr('الاسم، اختياري'), counterText: ''),
      ),
      const SizedBox(height: 14),
      InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () async {
          FocusManager.instance.primaryFocus?.unfocus();
          final v = await _pickLand(context);
          if (v != null && mounted) {
            _land.text = v;
            again();
          }
        },
        child: InputDecorator(
          decoration: InputDecoration(labelText: tr('البلد، اختياري')),
          child: Row(children: [
            Expanded(child: Text(_land.text.isEmpty ? tr('اختر بلدك إن شئت') : _land.text, style: TextStyle(fontSize: 15, height: 1.4, color: _land.text.isEmpty ? soft : null))),
            FwdIcon(size: 16, color: soft),
          ]),
        ),
      ),
    ];
  }

  /// «هل دعاك أحد؟» in a small window after his name is down: he writes the mark of the one who invited
  /// him, or passes it by. Passed by, it is asked no more; closed without an answer, it waits on the page.
  Future<void> _askInviter() async {
    var bad = false;
    final r = await showDialog<int>(
      context: context,
      builder: (x) => StatefulBuilder(
        builder: (x, set) => GlassDialog(
          title: Text(tr('هل دعاك أحد؟')),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(tr('اكتب رمزه المكتوب على بطاقته، فيُحسب له في الحال.'), textAlign: TextAlign.center),
              const SizedBox(height: 12),
              TextField(
                controller: _by,
                maxLength: 12,
                textDirection: TextDirection.ltr,
                decoration: InputDecoration(labelText: tr('رمز من دعاك'), counterText: '', errorText: bad ? tr('الرمز غير صحيح') : null),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(x, 0), child: Text(tr('تخطي'))),
            FilledButton(
                onPressed: () async {
                  final ok = await Refs.setFrom(_by.text);
                  if (!x.mounted) return;
                  if (ok) {
                    Navigator.pop(x, 1);
                  } else {
                    set(() => bad = true);
                  }
                },
                child: Text(tr('احفظ'))),
          ],
        ),
      ),
    );
    if (!mounted || r == null) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _askBy = false);
    if (r == 0) {
      (await SharedPreferences.getInstance()).setBool('umrahBySkip', true);
      return;
    }
    Refs.watch();
    final got = await Refs.settle();
    if (mounted) toast(context, tr(got == -1 ? _taken : 'حُفظ الرمز'));
  }

  /// Whether a line of the winners is his own: the name he registered with, and his land where both are known.
  bool _mine(String line) {
    if (!_done) return false;
    final i = line.indexOf(':');
    var who = (i < 0 ? line : line.substring(i + 1)).trim();
    var land = '';
    final m = RegExp(r'^(.*)\s\((.*)\)$').firstMatch(who);
    if (m != null) {
      who = m.group(1)!.trim();
      land = m.group(2)!.trim();
    }
    if (who != Refs.label(_as, _no)) return false;
    return land.isEmpty || _myLand.isEmpty || land == _myLand;
  }

  /// A winner gives the way to reach him, at his own prize: it goes to the developer alone, by a message.
  Future<void> _addReach(String line) async {
    _reach.clear();
    final v = await showDialog<String>(
      context: context,
      builder: (x) => GlassDialog(
        title: Text(tr('رقم التواصل')),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(tr('يصل رقمك إلى مطوّر التطبيق وحده، ليراسلك في تسليم جائزتك.'), textAlign: TextAlign.center),
            const SizedBox(height: 12),
            TextField(
              controller: _reach,
              maxLength: 30,
              keyboardType: TextInputType.phone,
              textDirection: TextDirection.ltr,
              decoration: InputDecoration(labelText: tr('رقم الهاتف أو وسيلة التواصل'), counterText: ''),
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(x), child: Text(tr('إلغاء'))),
          FilledButton(onPressed: () => Navigator.pop(x, _reach.text.trim()), child: Text(tr('أرسل'))),
        ],
      ),
    );
    if (!mounted || v == null) return;
    if (v.length < 5) return toast(context, tr('اكتب رقمًا أو وسيلة نتواصل بها معك'));
    if (Cloud.I.part.isEmpty) return toast(context, tr('تعذّر الإرسال. تحقّق من الإنترنت.'));
    final err = await Cloud.I.dmSend(Cloud.I.part, 'فائز في مسابقة العمرة\n$line\nللتواصل: $v\nرمز رابطه: $_code');
    if (!mounted) return;
    if (err != null) return toast(context, tr(err));
    (await SharedPreferences.getInstance()).setBool('umrahReach', true);
    if (!mounted) return;
    setState(() => _reachSent = true);
    toast(context, tr('وصل رقمك'));
  }

  void _toForm() {
    if (_tab != 0) setState(() => _tab = 0);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final c = _formKey.currentContext;
      if (c != null) Scrollable.ensureVisible(c, duration: const Duration(milliseconds: 420), curve: Curves.easeOutCubic, alignment: 0.1);
    });
  }

  /// The steps of sharing: each a number of people reached through his link.
  /// The score of spreading, out of a million: a thousand for each who joined by his link. Opening the link alone
  /// gives nothing: one man can open it many times.
  static const _top = 1000000;
  int get _per => PromoStore.I.gate * 1000;

  /// 2027-01-15 21:00 as «2027-01-15 الساعة 9:00 مساءً»
  /// The conditions the page writes when the developer has written none: its last day and the hour the
  /// names are told come from his card, so they change with it.
  static List<String> _readyTerms(PromoStore ad) => [
        if (DateTime.tryParse(ad.ends.trim()) != null) '${tr('آخر يوم للمشاركة')}: ${ad.ends.trim()}',
        if (ad.drawTime != null) '${tr('إعلان الفائزين')}: ${_when(ad.drawAt)} ${tr('بتوقيت مكة المكرمة')}',
        tr('المشاركة مجانية ولا يُشترط فيها شراء شيء، وهي لكل من نزّل التطبيق وانضم إلى المسابقة. والاسم والبلد اختياريان.'),
        tr('الجوائز ثلاث: عمرة كاملة، وتأشيرة عمرة وحدها، و100 دولار للفائز الثالث.'),
        tr('يراسل المطوّر الفائز من داخل التطبيق، ويضيف الفائز عند جائزته وسيلة التواصل معه.'),
        tr('من تحايل لزيادة درجته، كتكرار التسجيل بحسابات كثيرة، أُخرج من المسابقة.'),
      ];

  static String _when(String s) {
    final m = RegExp(r'^(\d{4}-\d{2}-\d{2})[ T](\d{1,2}):(\d{2})').firstMatch(s.trim());
    if (m == null) return s.trim();
    final h = int.parse(m.group(2)!);
    return '${m.group(1)} ${tr('الساعة')} ${h % 12 == 0 ? 12 : h % 12}:${m.group(3)} ${h < 12 ? tr('صباحًا') : tr('مساءً')}';
  }
  int _pts = 0;
  (bool, bool, bool, bool, bool, bool) _today = (false, false, false, false, false, false);
  int get _score => math.min(_top, (_count?.$2 ?? 0) * UmrahPts.invite + _pts);

  /// 12500 as 12,500
  static String _n(int v) {
    final t = v.toString();
    final b = StringBuffer();
    for (var i = 0; i < t.length; i++) {
      if (i > 0 && (t.length - i) % 3 == 0) b.write(',');
      b.write(t[i]);
    }
    return b.toString();
  }

  /// One way of sharing: a round button of the app's own make, its word under it.
  Widget _way(IconData icon, String label, VoidCallback f) => Expanded(
        child: Pulse(
          low: 0.92,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              HapticFeedback.selectionClick();
              f();
            },
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              IgnorePointer(child: GlassCircle(icon, size: 54)),
              const SizedBox(height: 7),
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: softInk(context))),
            ]),
          ),
        ),
      );

  Widget _gain(String n, String title, String text, Color tone) {
    final brown = isDark(context) ? Color.lerp(tone, Colors.white, 0.45)! : tone;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 58,
          height: 30,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: tone.withValues(alpha: isDark(context) ? 0.24 : 0.12), borderRadius: BorderRadius.circular(15)),
          child: Text(n, style: TextStyle(color: brown, fontWeight: FontWeight.w800, fontSize: 13.5, height: 1.2)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, height: 1.5)),
            Text(text, style: TextStyle(fontSize: 12.5, height: 1.7, color: softInk(context))),
          ]),
        ),
      ]),
    );
  }

  /// The four ways of earning, each in a colour of the app's own (those of the cards of «تصفح»).
  static const _cInvite = Color(0xFFB8862F), _cUse = Color(0xFF4E5BA6), _cHear = Color(0xFF3E7A66), _cRecite = Color(0xFFFF2D55), _cTest = Color(0xFF34C759), _cDhikr = Color(0xFF8C3B6A);

  /// «مهام اليوم»: what he can earn today by his own use; a press on one takes him to its place.
  Widget _tasks() {
    final brown = brownOf(context);
    final soft = softInk(context);
    Widget row(IconData icon, Color c, String n, String title, bool done, VoidCallback? go) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: done ? null : go,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Row(children: [
              Opacity(opacity: done ? 0.45 : 1, child: TintSquare(icon, c, size: 38, full: true)),
              const SizedBox(width: 12),
              Expanded(child: Text(title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, height: 1.5, color: done ? soft : null))),
              const SizedBox(width: 8),
              if (done)
                Icon(Sf.check_rounded, size: 19, color: brown)
              else
                Container(
                  height: 28,
                  padding: const EdgeInsets.symmetric(horizontal: 11),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: c.withValues(alpha: isDark(context) ? 0.24 : 0.12), borderRadius: BorderRadius.circular(14)),
                  child: Text('+$n', textDirection: TextDirection.ltr, style: TextStyle(color: isDark(context) ? Color.lerp(c, Colors.white, 0.45) : c, fontWeight: FontWeight.w800, fontSize: 13.5, height: 1.2)),
                ),
              if (!done && go != null) Padding(padding: const EdgeInsetsDirectional.only(start: 4), child: FwdIcon(size: 16, color: soft)),
            ]),
          ),
        );
    Future<void> open(Widget w) async {
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));
      final td = await UmrahPts.today();
      final pts = await UmrahPts.mine();
      if (mounted) {
        setState(() {
          _today = td;
          _pts = pts;
        });
      }
    }

    return SoftCard(
      radius: 24,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _head(tr('مهام اليوم')),
        const SizedBox(height: 4),
        // the greatest of them first: a new reader brought by his link (as often as he can, no daily bound)
        row(Sf.ios_share_rounded, _cInvite, '1,500', tr('ادعُ شخصًا جديدًا برابطك'), false, _share),
        row(Sf.menu_book_rounded, _cUse, '100', tr('استعمل التطبيق 5 دقائق'), _today.$1, null),
        row(Sf.headphones_rounded, _cHear, '50', tr('استمع إلى قارئ 10 دقائق'), _today.$3, () => open(const RecitersScreen())),
        row(Sf.mic_rounded, _cRecite, '30', tr('سمّع نصف صفحة من حفظك'), _today.$2, () => open(TasmeeScreen(page: UserStore.I.lastPage.clamp(1, 604)))),
        row(Sf.mic_rounded, _cRecite, '100', tr('سمّع 10 صفحات متتالية من حفظك'), _today.$4, () => open(TasmeeScreen(page: UserStore.I.lastPage.clamp(1, 604)))),
        row(Sf.school_rounded, _cTest, '150', tr('أجب 10 أجوبة صحيحة في اختبار الحفظ'), _today.$5, () => open(const QuizScreen(kind: 2))),
        row(Sf.nightlight_round, _cDhikr, '20', tr('اقرأ أذكار الصباح والمساء كاملة'), _today.$6, () => open(const AdhkarScreen())),
        const SizedBox(height: 4),
      ]),
    );
  }

  /// The winners, a line each. One who finds his own name there adds, at his prize, the way to reach him.
  Widget _winners() {
    final lines = [for (final l in PromoStore.I.winners.trim().split('\n')) if (l.trim().isNotEmpty) l.trim()];
    return SoftCard(
      radius: 24,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _head(tr('الفائزون')),
        const SizedBox(height: 8),
        for (final l in lines) ...[
          Text(l, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, height: 2)),
          if (_mine(l))
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 10),
              child: _reachSent
                  ? Text(tr('وصل رقمك إلى مطوّر التطبيق، وسيراسلك إن شاء الله.'), style: TextStyle(fontSize: 12.5, height: 1.7, color: softInk(context)))
                  : SoftButton(label: tr('مبارك، أضف رقمك لنتواصل معك'), icon: Sf.call_rounded, soft: true, height: 46, onTap: () => _addReach(l)),
            ),
        ],
      ]),
    );
  }

  /// «هل دعاك أحد؟»: the iPhone is not told of the link a reader came by, so he writes the mark himself.
  Widget _invited() => SoftCard(
        radius: 24,
        padding: const EdgeInsets.fromLTRB(16, 13, 16, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(tr('هل دعاك أحد؟'), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, height: 1.5)),
          Text(tr('اكتب رمزه المكتوب على بطاقته، فيُحسب له في الحال.'), style: TextStyle(fontSize: 12.5, height: 1.7, color: softInk(context))),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: TextField(
                controller: _by,
                maxLength: 12,
                textDirection: TextDirection.ltr,
                decoration: InputDecoration(labelText: tr('رمز من دعاك'), counterText: ''),
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: 96,
              child: SoftButton(
                  label: tr('احفظ'),
                  soft: true,
                  height: 48,
                  onTap: () async {
                    final ok = await Refs.setFrom(_by.text);
                    if (!mounted) return;
                    if (!ok) return toast(context, tr('الرمز غير صحيح'));
                    FocusManager.instance.primaryFocus?.unfocus();
                    setState(() => _askBy = false);
                    Refs.watch();
                    final got = await Refs.settle();
                    if (mounted) toast(context, tr(got == -1 ? _taken : 'حُفظ الرمز'));
                  }),
            ),
          ]),
        ]),
      );

  Widget _step(int n, String title, String text) {
    final brown = brownOf(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 30,
          height: 30,
          alignment: Alignment.center,
          decoration: BoxDecoration(shape: BoxShape.circle, color: brown.withValues(alpha: 0.13)),
          child: Text(ar(n), style: TextStyle(color: brown, fontWeight: FontWeight.w800, fontSize: 14.5, height: 1.2)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, height: 1.5)),
            Text(text, style: TextStyle(fontSize: 13, height: 1.7, color: softInk(context))),
          ]),
        ),
      ]),
    );
  }

  /// The head of a card: a short bar of the app's brown, the title, and what stands at its end.
  Widget _head(String title, {Widget? end}) => Row(children: [
        Container(width: 4, height: 16, decoration: BoxDecoration(color: brownOf(context), borderRadius: BorderRadius.circular(2))),
        const SizedBox(width: 8),
        Expanded(child: Text(title, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, height: 1.4))),
        if (end != null) end,
      ]);

  /// His score, large, in a living ring that fills toward the draw; what came of his link beside it; and the one thing to do.
  Widget _scoreCard() {
    final brown = brownOf(context);
    final soft = softInk(context);
    final ink = Theme.of(context).colorScheme.onSurface;
    final n = _score;
    final ch = n ~/ _per;
    final prev = ch * _per;
    final next = math.min(_top, prev + _per);
    final t = n >= _top ? 1.0 : ((n - prev) / math.max(1, next - prev)).clamp(0.0, 1.0);
    // the nearer he comes, the greener: the ring, and the line that says how many people are left
    const green = Color(0xFF2FA85A);
    final near = Color.lerp(brown, green, _loading ? 0 : math.pow(t, 0.6).toDouble())!;
    // what is left counted in people, the way most of a score comes
    final need = n >= _top ? 0 : ((next - n) / UmrahPts.invite).ceil();
    String people(int k) => k == 1
        ? tr('شخص واحد ينضمّ برابطك')
        : k == 2
            ? tr('شخصان ينضمّان برابطك')
            : (k <= 10 ? tr('{n} أشخاص ينضمّون برابطك') : tr('{n} شخصًا ينضمّون برابطك')).replaceAll('{n}', _n(k));
    Widget chip(String v, String label, {bool lit = false}) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(color: (lit ? green : brown).withValues(alpha: isDark(context) ? 0.20 : (lit ? 0.12 : 0.09)), borderRadius: BorderRadius.circular(13)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(v, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: lit ? (isDark(context) ? const Color(0xFF6FD08F) : const Color(0xFF1F8A47)) : ink, height: 1.3)),
            const SizedBox(width: 5),
            Text(label, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: soft, height: 1.3)),
          ]),
        );
    return SoftCard(
      radius: 28,
      padding: EdgeInsets.zero,
      child: Stack(children: [
        Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          ProgressRing(
            value: _loading ? 0 : t.toDouble(),
            size: 96,
            stroke: 9,
            color: near,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(ch == 0 ? '${(t * 100).round()}%' : ar(ch), style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: ink, height: 1.2)),
              Text(ch == 0 ? tr('إلى السحب') : tr('فرصك'), style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: soft, height: 1.3)),
            ]),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr('درجتك'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: soft, height: 1.3)),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(_loading ? ' ' : _n(n), maxLines: 1, style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800, color: ink, height: 1.2)),
              ),
              Text(
                  n >= _top
                      ? tr('بلغتَ أعلى درجة')
                      : (ch == 0 ? '${tr('بقي')} ${_n(next - n)} ${tr('لتدخل السحب')}' : '${tr('أنت في السحب')} • ${tr('بقي')} ${_n(next - n)} ${tr('لفرصة أخرى')}'),
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: ink, height: 1.5)),
              if (!_loading && need > 0) Text('${tr('أي')} ${people(need)}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: near, height: 1.5)),
            ]),
          ),
        ]),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          chip(_loading ? ' ' : ar(_count?.$2 ?? 0), tr('انضموا برابطك'), lit: !_loading && (_count?.$2 ?? 0) > 0),
          chip(_loading ? ' ' : ar(_count?.$1 ?? 0), tr('فتحوا رابطك')),
          if (_done && UmrahPts.streak > 0) chip(ar(UmrahPts.streak), tr('يومًا متتاليًا')),
        ]),
        // those who joined by his link, by their names
        if (_done) _People(mine: true, code: _code),
        const SizedBox(height: 14),
        // one thing to do: register first, then share
        GoldButton(label: tr(_done ? 'انشر رابطك' : 'انضم الآن'), icon: _done ? Sf.ios_share_rounded : Sf.check_rounded, onTap: _done ? _share : _toForm),
      ]),
        ),
      ]),
    );
  }

  /// His keeping on, day after day: seven marks for the first week, and what waits at seven and at thirty.
  Widget _streakCard() {
    final soft = softInk(context);
    final d = UmrahPts.streak;
    final c = brownOf(context);
    return SoftCard(
      radius: 24,
      padding: const EdgeInsets.fromLTRB(16, 13, 16, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _head(tr('مداومتك'), end: Text('${ar(d)} ${tr('يومًا متتاليًا')}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: c))),
        const SizedBox(height: 12),
        Row(children: [
          for (var i = 1; i <= 7; i++) ...[
            Expanded(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: i <= d ? c : c.withValues(alpha: isDark(context) ? 0.20 : 0.10),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(ar(i), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, height: 1.2, color: i <= d ? (isDark(context) ? const Color(0xFF1B1408) : Colors.white) : c)),
              ),
            ),
            if (i < 7) const SizedBox(width: 6),
          ],
        ]),
        const SizedBox(height: 10),
        Text(tr('عند 7 أيام +700، وعند كل 30 يومًا +1,500'), style: TextStyle(fontSize: 12.5, height: 1.6, color: soft)),
      ]),
    );
  }

  /// How the score is counted, kept folded so the page stays light; a press opens it.
  Widget _howFold() => SoftCard(
        radius: 24,
        padding: EdgeInsets.zero,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          InkWell(
            onTap: () => setState(() => _howOpen = !_howOpen),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
              child: _head(tr('كيف تُحسب درجتك'), end: AnimatedRotation(turns: _howOpen ? 0.5 : 0, duration: const Duration(milliseconds: 240), child: Icon(Sf.expand_more_rounded, size: 22, color: softInk(context)))),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _howOpen ? Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 14), child: _howBody()) : const SizedBox(width: double.infinity),
          ),
        ]),
      );

  Widget _howBody() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _gain('1,500', tr('لكل شخص جديد'), tr('نزّل التطبيق برابطك أو كتب رمزك، فيُحسب لك حين يفتحه. الهاتف يُحسب مرة واحدة، ومن كان عنده التطبيق من قبل أو حذفه ثم عاد لا يُحسب.'), _cInvite),
        _gain('100', tr('لكل يوم تستعمل فيه التطبيق'), tr('تقرأ أو تستمع 5 دقائق أو أكثر، لا دخول وخروج. مرة في اليوم.'), _cUse),
        _gain('50', tr('لكل يوم تستمع فيه'), tr('10 دقائق أو أكثر لأحد القرّاء. مرة في اليوم.'), _cHear),
        _gain('30', tr('لكل يوم تسمّع فيه'), tr('نصف صفحة صحيحة أو أكثر من حفظك. مرة في اليوم.'), _cRecite),
        _gain('100', tr('لكل يوم تسمّع فيه 10 صفحات'), tr('متتالية في جلسة واحدة، نصف كل صفحة صحيح أو أكثر. مرة في اليوم.'), _cRecite),
        _gain('150', tr('لكل يوم تجتاز فيه اختبار الحفظ'), tr('10 أجوبة صحيحة في جلسة واحدة. مرة في اليوم.'), _cTest),
        _gain('20', tr('لكل يوم تقول فيه الأذكار'), tr('أذكار الصباح والمساء كاملة، بضغطك على كل ذكر. مرة في اليوم.'), _cDhikr),
        _gain('700', tr('لأول 7 أيام متتالية'), tr('تستعمل فيها التطبيق كل يوم بلا انقطاع. مرة واحدة.'), _cUse),
        _gain('1,500', tr('لكل 30 يومًا متتالية'), tr('تستعمل فيها التطبيق كل يوم بلا انقطاع.'), _cUse),
        const SizedBox(height: 4),
        Text('${tr('فتح الرابط وحده لا يُحسب.')} ${tr('عند {n} درجة تدخل السحب، وكل {n} بعدها تزيد فرصة فوزك.').replaceAll('{n}', _n(_per))} ${tr('ولا يرى أحد درجة غيره.')}', style: TextStyle(fontSize: 12.5, height: 1.7, color: softInk(context))),
      ]);

  /// When the winners are told, and the rules of the draw, each on a line of its own.
  Widget _drawCard() {
    final ad = PromoStore.I;
    final soft = softInk(context);
    final brown = brownOf(context);
    final at = ad.drawTime;
    final left = at == null ? null : at.difference(DateTime.now());
    Widget line(String text) => Padding(
          padding: const EdgeInsets.only(top: 9),
          child: Text(text, style: TextStyle(fontSize: 14, height: 1.7, color: soft)),
        );
    return SoftCard(
      radius: 24,
      padding: const EdgeInsets.fromLTRB(16, 13, 16, 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _head(tr('السحب'),
            end: (!ad.winnersShown && left != null && !left.isNegative)
                ? Text(left.inDays >= 1 ? '${tr('بعد')} ${ar(left.inDays)} ${tr('يومًا')}' : '${tr('بعد')} ${ar(math.max(1, left.inHours))} ${tr('ساعة')}', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: brown, height: 1.3))
                : null),
        if (!ad.winnersShown && at != null) ...[
          const SizedBox(height: 10),
          Text(_when(ad.drawAt), style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, height: 1.4)),
          Text('${tr('إعلان الفائزين')} ${tr('بتوقيت مكة المكرمة')}', style: TextStyle(fontSize: 12.5, color: soft, height: 1.6)),
        ],
        line(tr('يدخل السحب من بلغت درجته {n}، وكلما زادت زادت فرصه.').replaceAll('{n}', _n(_per))),
        line(tr('ليس الفوز لصاحب أعلى درجة: كل من دخل السحب قد يفوز.')),
        line(tr('لكل شخص جائزة واحدة.')),
      ]),
    );
  }

  /// The share ways, in one card.
  Widget _shareCard() => SoftCard(
        radius: 24,
        padding: const EdgeInsets.fromLTRB(10, 14, 10, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(padding: const EdgeInsets.fromLTRB(6, 0, 6, 12), child: _head(tr('انشر رابطك'), end: Text('+1,500', textDirection: TextDirection.ltr, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: isDark(context) ? Color.lerp(_cInvite, Colors.white, 0.45) : _cInvite)))),
          Row(children: [
            _way(Sf.question_answer_rounded, tr('واتساب'), () => _to('wa')),
            _way(Sf.send_rounded, tr('تيليجرام'), () => _to('tg')),
            _way(Sf.article_outlined, tr('رسالة جاهزة'), _copyAll),
            _way(Sf.copy_rounded, tr('نسخ الرابط'), _copy),
            _way(Sf.ios_share_rounded, tr('غير ذلك'), _share),
          ]),
        ]),
      );

  /// Under his card: his score is bound to his account; if he has left the account, the two ways back in.
  Widget _safeCard() {
    if (Cloud.I.signedIn) {
      const green = Color(0xFF2E8B63);
      return Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        const Icon(Sf.check_circle_rounded, size: 17, color: green),
        const SizedBox(width: 6),
        Flexible(child: Text(tr('درجتك محفوظة في حسابك، وتعود إن غيّرت هاتفك'), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, height: 1.6, color: green))),
      ]);
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 0),
      child: Column(children: [
        Text(tr('احفظ تقدّمك'), style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, height: 1.5)),
        Text(tr('درجتك في المسابقة، وقراءتك وحفظك وعلاماتك ومفضّلاتك، تبقى لك إن حذفت التطبيق أو غيّرت هاتفك.'),
            textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, height: 1.7, color: softInk(context))),
        const SizedBox(height: 10),
        const SignInMarks(),
      ]),
    );
  }

  Widget _formCard() => SoftCard(
        key: _formKey,
        radius: 24,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(tr('انضم إلى المسابقة'), style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, height: 1.5)),
          Text(tr('بضغطة واحدة، بلا اسم ولا حساب.'), style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.7)),
          const SizedBox(height: 12),
          SoftButton(label: tr(_busy ? 'جارٍ الانضمام…' : 'انضم الآن'), icon: Sf.check_rounded, onTap: _busy ? null : _join),
        ]),
      );

  /// Under his card: his number, and his name to add or change whenever he likes.
  Widget _meLine() {
    final soft = softInk(context);
    return SoftCard(
      radius: 24,
      onTap: _editName,
      padding: const EdgeInsets.fromLTRB(16, 12, 14, 12),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_no > 0 ? '${tr('أنت المشارك رقم')} ${umrahNum(_no)}' : tr('أنت مشارك في المسابقة'), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, height: 1.5)),
            Text(_as.isEmpty ? tr('أضف اسمك وبلدك إن شئت') : '$_as${_myLand.isEmpty ? '' : ' • $_myLand'}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, height: 1.6, color: soft)),
          ]),
        ),
        const SizedBox(width: 10),
        Text(tr(_as.isEmpty ? 'أضف' : 'عدّل'), style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: brownOf(context))),
        const SizedBox(width: 4),
        FwdIcon(size: 15, color: soft),
      ]),
    );
  }

  /// Before he joins, the page is one thing: the House in its picture, and over it a pane of crystal with one
  /// button. The rest of the page comes when he has pressed it. The bar below stays his.
  bool get _gate => _known && (!_done || _fill) && !_pass && !AppSettings.shots && (PromoStore.I.daysLeft ?? 1) > 0;

  Future<void> _terms() => showDialog<void>(
        context: context,
        builder: (x) => GlassDialog(
          title: Text(tr('شروط المسابقة')),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (PromoStore.I.terms.trim().isNotEmpty)
                Text(PromoStore.I.terms.trim(), style: const TextStyle(fontSize: 14, height: 1.9))
              else
                for (final l in _readyTerms(PromoStore.I)) Padding(padding: const EdgeInsets.only(bottom: 7), child: Text(l, style: const TextStyle(fontSize: 14, height: 1.8))),
              Padding(
                padding: const EdgeInsets.only(top: 7),
                child: Text(tr('هذه المسابقة من مطوّر التطبيق وحده، وليست Apple ولا Google طرفًا فيها ولا راعية لها.'), style: TextStyle(fontSize: 13, height: 1.8, color: softInk(x))),
              ),
            ]),
          ),
          actions: [FilledButton(onPressed: () => Navigator.pop(x), child: Text(tr('حسنًا')))],
        ),
      );

  /// His account, in a small pane over this one. One who registered before gets his place back by it.
  Future<bool> _enter() async {
    FocusManager.instance.primaryFocus?.unfocus();
    await showDialog<void>(
      context: context,
      builder: (x) => GlassDialog(
        content: SignInPane(
            line: tr('إن سجّلت من قبل بحسابك عاد إليك تسجيلك ودرجتك.'),
            onDone: () {
              if (x.mounted) Navigator.pop(x);
            }),
      ),
    );
    return Cloud.I.signedIn;
  }

  Widget _gatePane(String title) {
    final dark = isDark(context), brown = brownOf(context), soft = softInk(context);
    final days = PromoStore.I.daysLeft;
    Widget chip(String t) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
          decoration: BoxDecoration(color: brown.withValues(alpha: dark ? 0.24 : 0.12), borderRadius: BorderRadius.circular(13)),
          child: Text(tr(t), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: brown, height: 1.5)),
        );
    return Glass(
      radius: 32,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800, height: 1.4)),
          if (days != null) Text('${tr('بقي')} ${ar(days)} ${tr('يومًا')}', textAlign: TextAlign.center, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: soft, height: 1.5)),
          const SizedBox(height: 9),
          Wrap(alignment: WrapAlignment.center, spacing: 7, runSpacing: 7, children: [for (final p in kUmrahPrizes) chip(p)]),
          const SizedBox(height: 15),
          if (_old != null) ...[
            // the phone knows him: he was here before the app was deleted
            Text(tr('أهلًا بعودتك'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, height: 1.5)),
            Text('${tr('كنت مشاركًا باسم')} ${Refs.label(_old!.name, _old!.no)}', textAlign: TextAlign.center, style: TextStyle(fontSize: 13, height: 1.6, color: soft)),
            const SizedBox(height: 12),
            GoldButton(label: tr(_busy ? 'جارٍ الرجوع…' : (_old!.guest ? 'ارجع إلى تسجيلك' : 'ادخل بحسابك وارجع')), icon: Sf.check_rounded, onTap: _busy ? () {} : () => _back(_old!)),
            TextButton(onPressed: _busy ? null : _join, child: Text(tr('انضم من جديد'), style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: soft))),
          ] else ...[
            if (_from.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text('${tr('دعاك')} $_from', textAlign: TextAlign.center, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, height: 1.5)),
              ),
            GoldButton(label: tr(_busy ? 'جارٍ الانضمام…' : 'انضم الآن'), icon: Sf.check_rounded, onTap: _busy ? () {} : _join),
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 10, 6, 0),
              child: Text(tr('بضغطة واحدة، بلا اسم ولا حساب. لا نطلب رقمك ولا بريدك.'), textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, height: 1.7, color: soft)),
            ),
          ],
          const SizedBox(height: 4),
          Wrap(alignment: WrapAlignment.center, children: [
            TextButton(onPressed: _terms, child: Text(tr('شروط المسابقة'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: soft))),
            if (!Cloud.I.signedIn) TextButton(onPressed: _enter, child: Text(tr('سجّلت من قبل؟'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: soft))),
            if (Cloud.I.isDev) TextButton(onPressed: () => setState(() => _pass = true), child: Text(tr('تخطَّ (لك وحدك)'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: brown))),
          ]),
        ]),
      ),
    );
  }

  /// Just after he joins: he is in, with his number; his name, his land and the mark of the one who invited
  /// him are his to write or to pass. It comes once.
  Widget _fillPane() {
    final soft = softInk(context);
    return Glass(
      radius: 32,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 10),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(_no > 0 ? '${tr('أنت المشارك رقم')} ${umrahNum(_no)}' : tr('أنت مشارك في المسابقة'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, height: 1.4)),
          if (_from.isNotEmpty) Text('${tr('دعاك')} $_from', textAlign: TextAlign.center, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: soft, height: 1.6)),
          Text(tr('أضف اسمك وبلدك إن شئت، ونحتاجهما فقط إن فزت لنعرفك ونسلّمك جائزتك.'), textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, height: 1.7, color: soft)),
          const SizedBox(height: 14),
          ..._nameFields(() => setState(() {})),
          if (_askBy) ...[
            const SizedBox(height: 14),
            TextField(
              controller: _by,
              maxLength: 12,
              textDirection: TextDirection.ltr,
              decoration: InputDecoration(labelText: tr('رمز من دعاك، اختياري'), counterText: ''),
            ),
          ],
          const SizedBox(height: 14),
          GoldButton(label: tr(_busy ? 'جارٍ الحفظ…' : 'احفظ'), icon: Sf.check_rounded, onTap: _busy ? () {} : _fillGo),
          TextButton(
              onPressed: _busy
                  ? null
                  : () {
                      FocusManager.instance.primaryFocus?.unfocus();
                      setState(() => _fill = false);
                    },
              child: Text(tr('تخطَّ'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: soft))),
        ]),
      ),
    );
  }

  /// The four parts of the page.
  List<Widget> _part(double w) {
    final ad = PromoStore.I;
    final soft = softInk(context);
    const gap = SizedBox(height: 12);
    switch (_tab) {
      case 1:
        return [
          if (_done) ...[_tasks(), gap, _streakCard(), gap] else ...[
            SoftCard(
              radius: 24,
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(tr('مهام اليوم'), style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, height: 1.5)),
                Text(tr('انضم أولًا، ثم تُحسب لك درجات كل يوم: استعمال التطبيق، والاستماع، والتسميع، واختبار الحفظ، والأذكار.'), style: TextStyle(fontSize: 13, color: soft, height: 1.7)),
                const SizedBox(height: 12),
                SoftButton(label: tr('انضم الآن'), icon: Sf.check_rounded, soft: true, height: 48, onTap: _toForm),
              ]),
            ),
            gap,
          ],
          _howFold(),
        ];
      case 2:
        return [
          _PrizeCards(width: w),
          gap,
          if (ad.winnersShown) ...[_winners(), gap],
          _drawCard(),
          gap,
          SoftCard(
            radius: 24,
            padding: const EdgeInsets.fromLTRB(16, 13, 16, 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _head(tr('كيف تشارك')),
              const SizedBox(height: 4),
              _step(1, tr('انضم إلى المسابقة'), tr('بضغطة واحدة، وتضيف اسمك وبلدك إن شئت.')),
              _step(2, tr('انشر رابطك'), tr('لك رابط خاص بك يفتح صفحة التطبيق في متجر كل هاتف.')),
              _step(3, tr('يُحسب لك كل من نزّل التطبيق برابطك أو كتب رمزك'), tr('حين يفتح التطبيق أول مرة، وكل هاتف مرة واحدة. ولك مثل أجر من قرأ بسببك بإذن الله.')),
              _step(4, tr('ادخل السحب'), tr('إذا بلغت درجتك {n} دخلت السحب، وكلما زادت زادت فرصة فوزك.').replaceAll('{n}', _n(_per))),
            ]),
          ),
          gap,
          SoftCard(
            radius: 24,
            padding: const EdgeInsets.fromLTRB(16, 13, 16, 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _head(tr('شروط المسابقة')),
              const SizedBox(height: 8),
              if (ad.terms.trim().isNotEmpty)
                Text(ad.terms.trim(), style: const TextStyle(fontSize: 14, height: 1.9))
              else
                // he has written none of his own: the contest's conditions as agreed, its days read from his card
                for (final l in _readyTerms(ad)) Padding(padding: const EdgeInsets.only(bottom: 7), child: Text(l, style: const TextStyle(fontSize: 14, height: 1.8))),
              // these stand whatever he writes: the draw again, what comes after, and the stores' word
              for (final l in [
                tr('يجري السحب مطوّر التطبيق ثم تُعلن الأسماء هنا. ومن فاز ولم يردّ على رسالة المطوّر خلال 7 أيام أُعيد السحب على جائزته.'),
                tr('والجوائز مستمرة بإذن الله: بعد كل سحب تبدأ مسابقة جديدة.'),
                tr('هذه المسابقة من مطوّر التطبيق وحده، وليست Apple ولا Google طرفًا فيها ولا راعية لها.'),
              ])
                Padding(padding: const EdgeInsets.only(top: 7), child: Text(l, style: TextStyle(fontSize: 13.5, height: 1.8, color: softInk(context)))),
            ]),
          ),
        ];
      case 3:
        // who has reached the draw is seen by everyone, above the participants
        return [_People(inDraw: true, code: _code), _People(all: true, code: _code)];
      default:
        return [
          const SizedBox(height: 10),
          // his card of taking part, which leans under the finger
          Center(child: _Tilt(child: KiswahCard(width: math.min(w - 56, 350), name: _done ? Refs.label(_as, _no) : tr('اسمك هنا'), code: _code.toUpperCase(), faint: !_done))),
          const SizedBox(height: 30),
          // the day's tasks stand right under his card (they had a section of their own, which few opened)
          if (_done) ...[_meLine(), gap, _tasks(), gap, _shareCard()] else _formCard(),
          if (_askBy && _done) ...[gap, _invited()],
          if (_done) ...[gap, _streakCard()],
          gap,
          _howFold(),
          if (_done) ...[gap, _safeCard()],
        ];
    }
  }

  @override
  Widget build(BuildContext context) {
    final ad = PromoStore.I;
    final soft = softInk(context);
    final brown = brownOf(context);
    final title = ad.title.trim().isEmpty ? tr('مسابقة العمرة') : ad.title.trim();
    final w = MediaQuery.sizeOf(context).width;
    final top = MediaQuery.paddingOf(context).top;
    final days = ad.daysLeft;
    final dark = isDark(context);
    final heroH = math.min(w * 0.94, 410.0) + top * 0.5;
    final part = _part(w);
    final gate = _gate || (!_known && !AppSettings.shots && (PromoStore.I.daysLeft ?? 1) > 0);
    // nothing of the page is shown before it is known whether he has registered
    if (gate) {
      final h = MediaQuery.sizeOf(context).height;
      final picH = h * 0.54;
      return Scaffold(
        extendBodyBehindAppBar: true,
        body: Stack(children: [
          Positioned.fill(child: RepaintBoundary(child: _LiveBack(dark: dark))),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: picH,
            child: IgnorePointer(
              child: ShaderMask(
                blendMode: BlendMode.dstIn,
                shaderCallback: (r) => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.white, Colors.white, Colors.transparent], stops: [0, 0.72, 1]).createShader(r),
                child: ClipRect(child: _Hero(scroll: _sc, height: picH, dark: dark)),
              ),
            ),
          ),
          PositionedDirectional(top: top + 6, end: 14, child: IgnorePointer(child: RepaintBoundary(child: _Joiners(dark: dark, width: math.min(190.0, w * 0.44))))),
          Positioned.fill(
            child: LayoutBuilder(
              builder: (context, box) => SingleChildScrollView(
                reverse: true,
                physics: const ClampingScrollPhysics(),
                padding: EdgeInsets.fromLTRB(14, 0, 14, MediaQuery.viewInsetsOf(context).bottom > 0 ? 14 : barRoom(context) + 10),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: math.max(0, box.maxHeight - barRoom(context) - 10)),
                  child: Align(alignment: Alignment.bottomCenter, child: _known ? ConstrainedBox(constraints: const BoxConstraints(maxWidth: 460), child: AnimatedSwitcher(duration: const Duration(milliseconds: 320), child: KeyedSubtree(key: ValueKey(_fill), child: _fill ? _fillPane() : _gatePane(title)))) : const SizedBox()),
                ),
              ),
            ),
          ),
        ]),
      );
    }
    return Scaffold(
      extendBodyBehindAppBar: true,
      // a place of the bar like the others, so its top has what theirs has, not a way back
      appBar: GlassAppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false,
        leadingWidth: 152,
        leading: Align(
          alignment: AlignmentDirectional.centerStart,
          child: Padding(
            padding: const EdgeInsetsDirectional.only(start: 14),
            child: HeadPane([
              (Sf.search_rounded, tr('البحث'), () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SearchScreen()))),
              bellAct(context),
              (Sf.settings_outlined, tr('الإعدادات'), () {
                Navigator.of(context).popUntil((r) => r.isFirst);
                navRequest.value = kTabSettings;
              }),
            ]),
          ),
        ),
      ),
      body: Stack(children: [
        // behind everything: soft colours of the app's own, moving slowly
        Positioned.fill(child: RepaintBoundary(child: _LiveBack(dark: dark))),
        // the House in a real picture, held to the top of the page: it goes up with the page (slower than it),
        // breathes a little, melts at its foot into what is behind, and when the page is pulled down it grows
        // to fill what opens, so nothing empty ever shows above it
        AnimatedBuilder(
          animation: _sc,
          builder: (context, child) {
            final off = _sc.hasClients ? _sc.offset : 0.0;
            final pull = off < 0 ? -off : 0.0;
            if (off > heroH) return const Positioned(top: 0, left: 0, width: 0, height: 0, child: SizedBox.shrink());
            return Positioned(top: off > 0 ? -off : 0, left: 0, right: 0, height: heroH + pull, child: child!);
          },
          child: IgnorePointer(
            child: ClipRect(
              child: ShaderMask(
                blendMode: BlendMode.dstIn,
                shaderCallback: (r) => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.white, Colors.white, Colors.transparent], stops: [0, 0.58, 0.97]).createShader(r),
                child: ClipRect(child: _Hero(scroll: _sc, height: heroH, dark: dark)),
              ),
            ),
          ),
        ),
        ListView(controller: _sc, padding: EdgeInsets.only(bottom: barRoom(context) + 24), children: [
          // the room of the picture, which stands behind the page; over its corner pass the names of those
          // who have joined
          SizedBox(
            height: heroH,
            child: Align(
              alignment: AlignmentDirectional.topEnd,
              child: Padding(
                padding: EdgeInsetsDirectional.only(top: top + 6, end: 14),
                child: IgnorePointer(child: RepaintBoundary(child: _Joiners(dark: dark, width: math.min(190.0, w * 0.44)))),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Transform.translate(
              offset: const Offset(0, -22),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w800, height: 1.4)),
                if (ad.text.trim().isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Text(ad.text.trim(), textAlign: TextAlign.center, style: TextStyle(color: soft, fontSize: 14.5, height: 1.75)),
                  ),
                if (days != null) ...[
                  const SizedBox(height: 8),
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                      decoration: BoxDecoration(color: brown.withValues(alpha: dark ? 0.22 : 0.10), borderRadius: BorderRadius.circular(14)),
                      child: Text(days > 0 ? '${tr('بقي')} ${ar(days)} ${tr('يومًا')}' : tr('انتهت المسابقة'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: brown, height: 1.3)),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                _rise(0, _scoreCard()),
                const SizedBox(height: 14),
                _rise(1, Seg<int>(values: const [0, 2, 3], selected: _tab, label: (i) => const ['مشاركتي', '', 'الجوائز', 'المشاركون'][i], onChanged: (i) => setState(() {
                          _turned = true;
                          _tab = i;
                        }))),
                const SizedBox(height: 14),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  layoutBuilder: (cur, prev) => Stack(alignment: Alignment.topCenter, children: [...prev, if (cur != null) cur]),
                  transitionBuilder: (child, a) => FadeTransition(opacity: a, child: SlideTransition(position: Tween<Offset>(begin: const Offset(0, 0.03), end: Offset.zero).animate(a), child: child)),
                  child: Column(
                    key: ValueKey(_tab),
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [for (var i = 0; i < part.length; i++) _rise(i + 2, part[i])],
                  ),
                ),
              ]),
            ),
          ),
        ]),
      ]),
    );
  }
}

/// Those who have joined, over the corner of the picture: how many they are, in plain strong figures with a
/// small green light beside them that glows each time a name comes; and under it four names, the newest
/// above. When one comes it drops in from above, the rest step down, and the last fades away; each is
/// fainter than the one over it. They are the names registered, whatever their score; nothing here says when each joined.
/// Cuts only at the top edge: the sides and the foot stay open for the soft edges of the names.
class _TopClip extends CustomClipper<Rect> {
  const _TopClip();
  @override
  Rect getClip(Size size) => Rect.fromLTRB(-60, 0, size.width + 60, size.height + 60);
  @override
  bool shouldReclip(_TopClip oldClipper) => false;
}

class _Joiners extends StatefulWidget {
  final bool dark;
  final double width;
  const _Joiners({required this.dark, required this.width});
  @override
  State<_Joiners> createState() => _JoinersState();
}

class _JoinersState extends State<_Joiners> with SingleTickerProviderStateMixin {
  static const _rows = 4;
  static const _h = 33.0;
  static const _op = [1.0, 0.78, 0.54, 0.30];
  static const _green = Color(0xFF2FA85A);

  /// An even beat, unhurried, however many have joined: one name each time, without end; when the last
  /// has passed they begin again.
  late final AnimationController _beat = AnimationController(vsync: this, duration: const Duration(milliseconds: 1900));

  /// Oldest first, so they come in the order they joined.
  List<(String, String)> _l = const [];
  int _i = _rows - 1;

  /// The number shown, how long it takes to climb there, and the asking for the new number.
  int _shown = 0;
  Duration _climb = const Duration(milliseconds: 1100);

  /// The names and the number as they last stood, while the app is open: opened again they are there at once,
  /// and the number does not climb anew from nothing.
  static List<(String, String)> _lastL = const [];
  static int _lastN = 0, _lastI = 0;
  int _begin = 0;
  static const _every = 45;
  Timer? _poll;
  int _still = 0;
  bool _eyes = true;

  /// So many in a minute make the names pass so much quicker: one or none, at ease; thirty and more, one
  /// after another.
  void _pace() {
    final r = UmrahPeople.rate.clamp(0.0, 30.0);
    final ms = 1900 - 1420 * (math.log(1 + r) / math.log(31));
    _beat.duration = Duration(milliseconds: ms.round());
  }

  /// He has just joined, or given his name: it passes on his own page at once.
  void _mineToo() {
    final e = UmrahPeople.own.value;
    if (e == null || !mounted) return;
    setState(() {
      _l = [..._l, e];
      _i = _l.length - 1;
    });
    if (_l.length > _rows) _beat.forward(from: 0);
    Timer(const Duration(seconds: 2), _ask);
  }

  Future<void> _ask() async {
    // not in sight, or the app is behind another: nothing is asked
    if (!mounted || !_eyes || WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) return;
    // where nobody has come for a while it is asked once in four turns
    if (_still > 6 && _still % 4 != 0) {
      _still++;
      return;
    }
    final was = UmrahPeople.total ?? 0;
    final l = await UmrahPeople.live();
    if (!mounted || l == null) return;
    final now = UmrahPeople.total ?? was;
    final more = math.max(0, now - was);
    _still = more == 0 ? _still + 1 : 0;
    UmrahPeople.rate = was == 0 ? 0 : more * 60 / _every;
    _pace();
    setState(() {
      // the number climbs through the whole wait, one after another, and stands only where it truly is
      _climb = Duration(milliseconds: more == 0 ? 600 : (more * 900).clamp(900, (_every - 5) * 1000));
      _shown = now;
      if (l.isNotEmpty) _l = [..._l, ...l].skip(math.max(0, _l.length + l.length - 60)).toList();
    });
    if (_l.length > _rows && !_beat.isAnimating) _beat.forward(from: 0);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _eyes = TickerMode.of(context);
  }

  @override
  void initState() {
    super.initState();
    _beat.addStatusListener((s) {
      if (s != AnimationStatus.completed || !mounted || _l.isEmpty) return;
      setState(() => _i = (_i + 1) % _l.length);
      _beat.forward(from: 0);
    });
    UmrahPeople.own.addListener(_mineToo);
    final again = _lastL.isNotEmpty && UmrahPeople.peek == null;
    if (again) {
      _l = _lastL;
      _i = _lastI;
      _shown = _begin = _lastN;
      if (_l.length > _rows) _beat.forward(from: 0);
    }
    UmrahPeople.latest().then((l) {
      if (!mounted || l.isEmpty) return;
      if (!again) {
        setState(() {
          _l = l.reversed.toList();
          _shown = UmrahPeople.total ?? 0;
        });
        if (l.length > _rows) _beat.forward(from: 0);
      }
      if (UmrahPeople.peek == null) {
        _poll = Timer.periodic(const Duration(seconds: _every), (_) => _ask());
        Timer(const Duration(seconds: 3), _ask);
      }
    });
  }

  @override
  void dispose() {
    UmrahPeople.own.removeListener(_mineToo);
    if (_l.isNotEmpty && _shown > 0) {
      _lastL = _l;
      _lastN = _shown;
      _lastI = _i;
    }
    _poll?.cancel();
    _beat.dispose();
    super.dispose();
  }

  double _opAt(int k) => k < 0 || k >= _rows ? 0 : _op[k];

  /// The land as its flag alone where it has one, to keep the name short.
  String _land(String c) {
    if (c.isEmpty) return '';
    final first = c.characters.first;
    final r = first.runes.toList();
    if (r.isNotEmpty && r.first >= 0x1F1E6 && r.first <= 0x1F1FF) return first;
    return c.characters.take(12).toString();
  }

  Widget _chip((String, String) e) {
    // a thin smoked glass with light words: it sits on the picture without covering it with a white plate
    const ink = Color(0xFFFFFCF5);
    final land = _land(e.$2);
    return Container(
      height: _h - 6,
      padding: const EdgeInsets.symmetric(horizontal: 11),
      decoration: BoxDecoration(
        color: const Color(0xFF241D14).withValues(alpha: widget.dark ? 0.40 : 0.34),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.13), width: 0.6),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Flexible(child: Text(e.$1, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: ink, height: 1.3))),
        if (land.isNotEmpty) ...[
          const SizedBox(width: 6),
          Text(land, maxLines: 1, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: ink.withValues(alpha: 0.70), height: 1.3)),
        ],
      ]),
    );
  }

  Widget _at((String, String) e, double y, double o) => Positioned(
        top: y,
        left: 0,
        right: 0,
        height: _h - 6,
        child: Opacity(opacity: o.clamp(0.0, 1.0), child: Align(alignment: AlignmentDirectional.centerEnd, child: _chip(e))),
      );

  /// How many have joined, with the light of life beside the number; while they are few, the words alone.
  Widget _head(Color ink) {
    final all = _shown;
    final shade = [Shadow(color: (widget.dark ? Colors.black : Colors.white).withValues(alpha: 0.75), blurRadius: 8)];
    final words = Text(tr('انضمّوا إلى المسابقة'), style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, height: 1.3, color: ink.withValues(alpha: 0.84), shadows: shade));
    if (all < 1) return Padding(padding: const EdgeInsetsDirectional.only(end: 6, bottom: 6), child: words);
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 6, bottom: 8),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
        Row(mainAxisSize: MainAxisSize.min, children: [
          AnimatedBuilder(
            animation: _beat,
            builder: (_, __) {
              final g = _beat.isAnimating ? 1 - (_beat.value / 0.5).clamp(0.0, 1.0) : 0.0;
              return Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(shape: BoxShape.circle, color: _green, boxShadow: [BoxShadow(color: _green.withValues(alpha: 0.22 + 0.45 * g), blurRadius: 4 + 8 * g, spreadRadius: 1 + 2.5 * g)]),
              );
            },
          ),
          const SizedBox(width: 8),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: _begin.toDouble(), end: all.toDouble()),
            duration: _climb,
            curve: _climb.inSeconds > 2 ? Curves.linear : Curves.easeOutCubic,
            builder: (_, v, __) => Text(umrahNum(v.round()),
                textDirection: TextDirection.ltr,
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, height: 1.15, color: ink, shadows: shade, fontFeatures: const [ui.FontFeature.tabularFigures()])),
          ),
        ]),
        words,
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final n = _l.length;
    if (n == 0) return const SizedBox.shrink();
    final ink = widget.dark ? Colors.white : const Color(0xFF2B241B);
    return SizedBox(
      width: widget.width,
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
        _head(ink),
        SizedBox(
          height: _rows * _h,
          width: widget.width,
          child: n <= _rows
              // few names: they stand as they are, nothing made to move
              ? Stack(clipBehavior: Clip.none, children: [for (var k = 0; k < n; k++) _at(_l[n - 1 - k], k * _h, _op[k])])
              : AnimatedBuilder(
                  animation: _beat,
                  builder: (context, _) {
                    final t = Curves.easeOutCubic.transform((_beat.value / 0.28).clamp(0.0, 1.0));
                    // the name coming in rises from under the count, and never passes over its words
                    return ClipRect(
                      clipper: const _TopClip(),
                      child: Stack(clipBehavior: Clip.none, children: [
                        for (var k = 0; k <= _rows; k++) _at(_l[((_i - k) % n + n) % n], (k - 1 + t) * _h, _opAt(k - 1) + (_opAt(k) - _opAt(k - 1)) * t),
                      ]),
                    );
                  }),
        ),
      ]),
    );
  }
}

/// The picture at the head of the page: it goes up slower than the page does, grows when the page is pulled
/// down, and breathes slowly when left alone, so it is never a still thing laid there.
class _Hero extends StatefulWidget {
  final ScrollController scroll;
  final double height;
  final bool dark;
  const _Hero({required this.scroll, required this.height, required this.dark});
  @override
  State<_Hero> createState() => _HeroState();
}

class _HeroState extends State<_Hero> with SingleTickerProviderStateMixin {
  late final AnimationController _breath = AnimationController(vsync: this, duration: const Duration(seconds: 18));
  late final Endless _live = Endless(_breath, this, reverse: true);
  @override
  void initState() {
    super.initState();
    _live;
  }

  @override
  void dispose() {
    _live.dispose();
    _breath.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: Listenable.merge([widget.scroll, _breath]),
        builder: (context, child) {
          final off = widget.scroll.hasClients ? widget.scroll.offset : 0.0;
          final pull = off < 0 ? -off : 0.0;
          // pulled down, its room grows with the pull (the page holds it to the top), and it comes a little nearer
          final scale = 1.05 + 0.05 * Curves.easeInOut.transform(_breath.value) + pull / math.max(1.0, widget.height) * 0.35;
          return Transform.translate(
            offset: Offset(0, off > 0 ? off * 0.42 : 0),
            child: Transform.scale(scale: scale, alignment: const Alignment(0, -0.1), child: child),
          );
        },
        child: Image.asset('assets/images/kaaba.webp',
            fit: BoxFit.cover,
            alignment: const Alignment(0, -0.25),
            filterQuality: FilterQuality.medium,
            color: widget.dark ? const Color(0xFFB4AEA8) : null,
            colorBlendMode: widget.dark ? BlendMode.modulate : null,
            errorBuilder: (_, __, ___) => const SizedBox.shrink()),
      );
}

/// Soft lights of the app's own colours moving slowly behind the page, so the cards seem to float over
/// something alive. Faint: they colour the page, they do not paint it.
class _LiveBack extends StatefulWidget {
  final bool dark;
  const _LiveBack({required this.dark});
  @override
  State<_LiveBack> createState() => _LiveBackState();
}

class _LiveBackState extends State<_LiveBack> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 26));
  late final Endless _live = Endless(_c, this, every: 3);
  @override
  void initState() {
    super.initState();
    _live;
  }

  @override
  void dispose() {
    _live.dispose();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(painter: _LivePaint(_c, widget.dark, Theme.of(context).scaffoldBackgroundColor));
}

class _LivePaint extends CustomPainter {
  final Animation<double> t;
  final bool dark;
  final Color face;
  _LivePaint(this.t, this.dark, this.face) : super(repaint: t);
  @override
  void paint(Canvas canvas, Size s) {
    canvas.drawRect(Offset.zero & s, Paint()..color = face);
    final a = t.value * 2 * math.pi;
    void light(Color c, double x, double y, double r, double alpha) {
      final o = Offset(s.width * x, s.height * y);
      final rad = s.width * r;
      canvas.drawCircle(o, rad, Paint()..shader = ui.Gradient.radial(o, rad, [c.withValues(alpha: alpha), c.withValues(alpha: 0)]));
    }

    final k = dark ? 1.5 : 1.0;
    // one family of colour: the app's gold and its warm kin
    light(const Color(0xFFB8862F), 0.16 + 0.16 * math.sin(a), 0.44 + 0.07 * math.cos(a * 2), 0.95, 0.17 * k);
    light(const Color(0xFFD9B36A), 0.88 + 0.12 * math.cos(a), 0.68 + 0.09 * math.sin(a), 0.85, 0.12 * k);
    light(const Color(0xFF8A5E24), 0.50 + 0.22 * math.sin(a + 2.1), 0.96 + 0.05 * math.cos(a), 0.9, 0.09 * k);
    // fine rings going out from where the House stands, as those who circle it: each a hair's width, fainter
    // the farther it is, all of them drifting outward so slowly that the page is never still
    final c = Offset(s.width * 0.5, s.width * 0.42);
    final gold = dark ? const Color(0xFFE5C78A) : const Color(0xFF9A6B1F);
    const n = 15;
    final step = s.width * 0.115;
    final drift = (t.value * 4) % 1.0;
    for (var i = 0; i < n; i++) {
      final r = step * (i + 1 + drift);
      final far = (r / (step * (n + 1))).clamp(0.0, 1.0);
      final near = (r / (step * 1.6)).clamp(0.0, 1.0);
      final al = (dark ? 0.20 : 0.15) * (1 - far) * near;
      if (al <= 0.004) continue;
      canvas.drawOval(Rect.fromCenter(center: c, width: r * 2, height: r * 2 * 0.62), Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = gold.withValues(alpha: al));
    }
  }

  @override
  bool shouldRepaint(_LivePaint o) => o.dark != dark || o.face != face;
}

/// Each card of the page comes up softly into its place, one after another.
class _Rise extends StatelessWidget {
  final int i;
  final Widget child;
  const _Rise(this.i, {required this.child});
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: Duration(milliseconds: 380 + 70 * math.min(i, 6)),
        curve: Curves.easeOutCubic,
        child: child,
        builder: (_, v, c) => Opacity(opacity: v.clamp(0.0, 1.0), child: Transform.translate(offset: Offset(0, 18 * (1 - v)), child: c)),
      );
}

/// The three prizes: the Umrah wide, over the real picture of the House; the two others under it, side by
/// side, plain and white, each said in large words with no drawn mark.
class _PrizeCards extends StatelessWidget {
  final double width;
  const _PrizeCards({required this.width});

  @override
  Widget build(BuildContext context) {
    final soft = softInk(context);
    final dark = isDark(context);
    Widget small(String no, String big, String under) => SoftCard(
          radius: 24,
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(no, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: brownOf(context), height: 1.3)),
            const SizedBox(height: 12),
            FittedBox(fit: BoxFit.scaleDown, child: Text(big, maxLines: 1, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800, height: 1.3))),
            Text(under, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: soft, height: 1.6)),
          ]),
        );
    return Column(children: [
      Container(
        height: 196,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: const Color(0xFF14110D),
          borderRadius: BorderRadius.circular(28),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: dark ? 0.30 : 0.14), blurRadius: 20, offset: const Offset(0, 8))],
        ),
        child: Stack(fit: StackFit.expand, children: [
          Image.asset('assets/images/kaaba.webp', fit: BoxFit.cover, alignment: const Alignment(0, -0.1), filterQuality: FilterQuality.medium, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00000000), Color(0x26000000), Color(0xD9000000)], stops: [0, 0.42, 1]),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.end, children: [
              Text('${tr('الجائزة')} ${ar(1)}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Colors.white.withValues(alpha: 0.82), height: 1.3)),
              Text(tr('عمرة كاملة'), style: const TextStyle(fontSize: 29, fontWeight: FontWeight.w800, color: Colors.white, height: 1.35)),
              Text(tr('لفائز واحد'), style: TextStyle(fontSize: 13, color: Colors.white.withValues(alpha: 0.82), height: 1.5)),
            ]),
          ),
        ]),
      ),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(child: small('${tr('الجائزة')} ${ar(2)}', tr('تأشيرة عمرة'), tr('التأشيرة وحدها'))),
        const SizedBox(width: 12),
        Expanded(child: small('${tr('الجائزة')} ${ar(3)}', tr('100 دولار'), tr('للفائز الثالث'))),
      ]),
    ]);
  }
}

/// Fine rings going out from a point at or beyond a corner: the circling round the House, a hair's width each.
class _Rings extends CustomPainter {
  final Color color;
  final Alignment from;
  final int count;

  /// The space between two rings, as a part of the width.
  final double step;
  _Rings(this.color, this.from, this.count, this.step);
  @override
  void paint(Canvas canvas, Size s) {
    final c = from.alongSize(s);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;
    for (var i = 1; i <= count; i++) {
      p.color = color.withValues(alpha: color.a * (1 - (i - 1) / count));
      canvas.drawCircle(c, s.width * step * i, p);
    }
  }

  @override
  bool shouldRepaint(_Rings o) => o.color != color || o.from != from || o.count != count || o.step != step;
}

/// The marks of the prizes, drawn by hand in one fine line so they are of one family: the House seen from
/// its corner (0), a traveller's paper with its seal (1), a note of money (2).
class _LineMark extends CustomPainter {
  final int kind;
  final Color color;
  _LineMark(this.kind, this.color);
  @override
  void paint(Canvas canvas, Size z) {
    final s = z.width;
    final pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.026
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final thin = Paint()
      ..color = color.withValues(alpha: color.a * 0.7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.017
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    Path line(List<double> v, {bool close = false}) {
      final p = Path()..moveTo(s * v[0], s * v[1]);
      for (var i = 2; i < v.length; i += 2) {
        p.lineTo(s * v[i], s * v[i + 1]);
      }
      if (close) p.close();
      return p;
    }

    if (kind == 0) {
      canvas.drawPath(line([0.50, 0.13, 0.86, 0.31, 0.86, 0.71, 0.50, 0.89, 0.14, 0.71, 0.14, 0.31], close: true), pen);
      canvas.drawPath(line([0.14, 0.31, 0.50, 0.49, 0.86, 0.31]), pen);
      canvas.drawLine(Offset(s * 0.50, s * 0.49), Offset(s * 0.50, s * 0.89), pen);
      // the belt: two fine lines round both faces
      canvas.drawPath(line([0.14, 0.415, 0.50, 0.595, 0.86, 0.415]), thin);
      canvas.drawPath(line([0.14, 0.475, 0.50, 0.655, 0.86, 0.475]), thin);
      // the door, on one face
      canvas.drawPath(line([0.625, 0.827, 0.625, 0.70, 0.745, 0.64, 0.745, 0.767]), thin);
    } else if (kind == 1) {
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(s * 0.22, s * 0.12, s * 0.78, s * 0.88), Radius.circular(s * 0.07)), pen);
      // its seal: the round of the world, in three fine lines
      final c = Offset(s * 0.50, s * 0.40);
      canvas.drawCircle(c, s * 0.15, thin);
      canvas.drawOval(Rect.fromCenter(center: c, width: s * 0.13, height: s * 0.30), thin);
      canvas.drawLine(Offset(s * 0.35, s * 0.40), Offset(s * 0.65, s * 0.40), thin);
      canvas.drawLine(Offset(s * 0.36, s * 0.67), Offset(s * 0.64, s * 0.67), thin);
      canvas.drawLine(Offset(s * 0.42, s * 0.75), Offset(s * 0.58, s * 0.75), thin);
    } else {
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(s * 0.10, s * 0.27, s * 0.90, s * 0.73), Radius.circular(s * 0.06)), pen);
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(s * 0.16, s * 0.33, s * 0.84, s * 0.67), Radius.circular(s * 0.03)), thin);
      canvas.drawCircle(Offset(s * 0.50, s * 0.50), s * 0.105, thin);
      canvas.drawLine(Offset(s * 0.24, s * 0.50), Offset(s * 0.31, s * 0.50), thin);
      canvas.drawLine(Offset(s * 0.69, s * 0.50), Offset(s * 0.76, s * 0.50), thin);
    }
  }

  @override
  bool shouldRepaint(_LineMark o) => o.kind != kind || o.color != color;
}

/// Those who joined by the reader's own link, by their accounts (the paper umrahBy): among the
/// participants their names stand out for him in green, with «انضم عن طريقك» beside them. Where the
/// rules do not let him read those papers, nothing is marked and nothing else changes.
class MyGuests extends ChangeNotifier {
  MyGuests._();
  static final MyGuests I = MyGuests._();

  /// For the pictures only: names marked as his.
  static Set<String>? peek;

  /// For the pictures only: those who joined by his link, by name and land.
  static List<(String, String)>? peekPeople;
  Set<String> uids = const {};
  List<(String, String, String)> _people = const [];

  /// Those of them who are in the contest, as the participants are shown: a name (or a number), a land.
  List<(String, String, String)> get people => peekPeople == null ? _people : [for (final e in peekPeople!) (e.$1, e.$2, '')];
  String _for = '';
  int _at = 0;
  Future<void>? _f;

  bool has(String uid) => uid.isNotEmpty && uids.contains(uid);

  Future<void> load(String code) {
    if (code.isEmpty || peek != null || peekPeople != null || Cloud.I.part.isEmpty) return Future.value();
    if (code == _for && DateTime.now().millisecondsSinceEpoch - _at < 5 * 60000) return Future.value();
    return _f ??= _load(code).whenComplete(() => _f = null);
  }

  Future<void> _load(String code) async {
    try {
      final q = await FirebaseFirestore.instance.collection('umrahBy').where('r', isEqualTo: code).limit(300).get();
      uids = {for (final d in q.docs) d.id};
      _for = code;
      _at = DateTime.now().millisecondsSinceEpoch;
      notifyListeners();
      // their names, as each wrote his own among the participants (the newest forty of them)
      final docs = [...q.docs]..sort((a, b) => ((b.data()['at'] as num?) ?? 0).compareTo((a.data()['at'] as num?) ?? 0));
      final got = await Future.wait([
        for (final d in docs.take(40)) FirebaseFirestore.instance.collection('umrah').doc(d.id).get().then<DocumentSnapshot<Map<String, dynamic>>?>((v) => v).catchError((_) => null),
      ]);
      for (final d in got) {
        if (d != null) UmrahPeople._keep(d);
      }
      _people = [
        for (final d in got)
          if (d != null && d.data() != null) (Refs.label('${d.data()!['n'] ?? ''}', (d.data()!['k'] as num?)?.toInt() ?? 0), '${d.data()!['c'] ?? ''}'.trim(), d.id),
      ];
      notifyListeners();
    } catch (_) {}
  }
}

/// Those who take part. In the draw's card and wherever room is short: passing one after another, three
/// names in sight, the next rising from below. Under «المشاركون» ([all]): every name, one under another on
/// the page itself, in no card.
class _People extends StatefulWidget {
  /// Only those whose score reached the draw.
  final bool inDraw;
  final bool all;

  /// Only those who joined by the reader's own link, under the count of them in his card: three names in
  /// sight, passing when they are more, as the participants pass. Nothing where none is known by name.
  final bool mine;

  /// The reader's own mark: those who joined by it are marked for him.
  final String code;
  const _People({this.inDraw = false, this.all = false, this.mine = false, this.code = ''});
  @override
  State<_People> createState() => _PeopleState();
}

class _PeopleState extends State<_People> with SingleTickerProviderStateMixin {
  late final AnimationController _beat = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));
  StreamSubscription<List<(String, String, String)>>? _sub;
  List<(String, String, String)> _got = const [];

  /// Under «المشاركون»: the names before the first sixty, read sixty at a time as the reader nears the end
  /// of the list, so that everyone is shown and no one's page reads them all at once.
  final List<(String, String, String)> _rest = [];
  int _restAt = 0;
  bool _restBusy = false, _restEnd = false;
  int _restWait = 0;
  ScrollPosition? _pos;
  List<(String, String, String)> get _l {
    if (widget.mine) return MyGuests.I.people;
    if (_rest.isEmpty) return _got;
    final have = {for (final e in _got) e.$3};
    return [..._got, for (final e in _rest) if (!have.contains(e.$3)) e];
  }
  int _i = 0;
  double _last = 0;

  // the finger on the box of names: how far it has pulled since the last step, and the wait before the box moves again
  double _pull = 0;
  Timer? _resume;
  void _later() {
    _resume?.cancel();
    _resume = Timer(const Duration(seconds: 6), () {
      if (mounted && !widget.all && _l.length > 3 && !_beat.isAnimating) _beat.repeat();
    });
  }

  @override
  void initState() {
    super.initState();
    // for the developer alone: those who came by his own link stand out in green
    DevGuests.I.addListener(_guests);
    unawaited(DevGuests.I.load());
    MyGuests.I.addListener(_guests);
    unawaited(MyGuests.I.load(widget.code));
    if (widget.mine && _l.length > 3) _beat.repeat();
    _sub = widget.mine ? null : UmrahPeople.watch(inDraw: widget.inDraw).listen((l) {
      if (!mounted) return;
      setState(() => _got = l);
      // where every name is in sight nothing passes
      if (!widget.all && l.length > 3 && !_beat.isAnimating) _beat.repeat();
      if (widget.inDraw && l.length >= 60 && !_counted) {
        _counted = true;
        UmrahPeople.countIn().then((_) {
          if (mounted) setState(() {});
        });
      }
      if (widget.all) WidgetsBinding.instance.addPostFrameCallback((_) => _near());
    }, onError: (_) {});
    if (widget.all) {
      UmrahPeople.countAll().then((_) {
        if (mounted) setState(() {});
      });
    }
    // the developer's phone: the points kept from the last count stand beside the names
    if (UmrahPeople._dev) {
      UmrahPeople.scoresKept().then((_) {
        if (mounted && UmrahPeople.scores.isNotEmpty) setState(() {});
      });
    }
    _beat.addListener(() {
      // each time the beat comes round, the names move up by one
      if (_beat.value < _last && mounted) {
        setState(() => _i = (_i + 1) % math.max(1, _l.length));
        if (widget.inDraw && _i > _l.length - 12) unawaited(_moreIn());
      }
      _last = _beat.value;
    });
  }

  void _guests() {
    if (!mounted) return;
    setState(() {});
    if (widget.mine && _l.length > 3 && !_beat.isAnimating) _beat.repeat();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!widget.all) return;
    final p = Scrollable.maybeOf(context)?.position;
    if (identical(p, _pos)) return;
    _pos?.removeListener(_near);
    _pos = p;
    _pos?.addListener(_near);
  }

  /// Near the end of the list the next sixty names are read.
  void _near() {
    final p = _pos;
    if (!mounted || !widget.all || p == null || _restBusy || _restEnd || _got.length < 60) return;
    if (!p.hasContentDimensions || p.pixels < p.maxScrollExtent - 500) return;
    if (DateTime.now().millisecondsSinceEpoch < _restWait) return;
    unawaited(_more());
  }

  /// The next of those in the draw, before the passing names come to the end of what was read.
  bool _counted = false;
  Future<void> _moreIn() async {
    if (_restBusy || _restEnd || _got.length < 60 || DateTime.now().millisecondsSinceEpoch < _restWait) return;
    _restBusy = true;
    final r = await UmrahPeople.moreIn(first: _rest.isEmpty, have: _got.length + _rest.length);
    _restBusy = false;
    if (!mounted) return;
    if (r == null) {
      _restWait = DateTime.now().millisecondsSinceEpoch + 8000;
      return;
    }
    setState(() {
      _rest.addAll(r.$1);
      _restEnd = !r.$2;
    });
  }

  Future<void> _more() async {
    final at = _rest.isEmpty ? UmrahPeople.oldestAt : _restAt;
    if (at <= 0) {
      _restEnd = true;
      return;
    }
    setState(() => _restBusy = true);
    final r = await UmrahPeople.older(at);
    if (!mounted) return;
    setState(() {
      _restBusy = false;
      if (r == null) {
        // not read (no internet): asked again a little later, not at every move of the page
        _restWait = DateTime.now().millisecondsSinceEpoch + 8000;
        return;
      }
      _rest.addAll(r.$1);
      _restAt = r.$2;
      if (r.$2 <= 0 || r.$1.isEmpty) _restEnd = true;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _near());
  }

  @override
  void didUpdateWidget(covariant _People old) {
    super.didUpdateWidget(old);
    if (old.code != widget.code) unawaited(MyGuests.I.load(widget.code));
  }

  @override
  void dispose() {
    MyGuests.I.removeListener(_guests);
    DevGuests.I.removeListener(_guests);
    _pos?.removeListener(_near);
    _resume?.cancel();
    _sub?.cancel();
    _beat.dispose();
    super.dispose();
  }

  /// A name not fit to be shown: any reader may say so; the developer sees how many said it of each name.
  Future<void> _flag((String, String, String) e, BuildContext at) async {
    if (e.$3.isEmpty) return;
    final box = at.findRenderObject() as RenderBox?;
    if (box == null || !box.attached) return;
    final v = await showGlassPick<String>(context, box.localToGlobal(Offset.zero) & box.size, [('flag', tr('بلّغ عن اسم غير لائق'))], '');
    if (v != 'flag' || !mounted) return;
    // he is asked first, and may say why (asked 2027-01-02: «يكون هناك تأكيد… ويستطيع يكتب تحته تعليق»)
    final why = TextEditingController();
    final yes = await showDialog<bool>(
      context: context,
      builder: (x) => GlassDialog(
        title: Text(tr('هل تريد التبليغ عن هذا الاسم؟')),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('«${e.$1}»', textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, height: 1.6)),
            const SizedBox(height: 6),
            Text(tr('يصل بلاغك إلى المطوّر لينظر فيه. البلاغ للأسماء غير اللائقة فقط.'), style: TextStyle(fontSize: 13, height: 1.7, color: softInk(x))),
            const SizedBox(height: 10),
            TextField(controller: why, minLines: 1, maxLines: 3, maxLength: 200, decoration: InputDecoration(hintText: tr('اكتب السبب إن شئت'), counterText: '')),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(x, false), child: Text(tr('إلغاء'))),
          FilledButton(onPressed: () => Navigator.pop(x, true), child: Text(tr('بلّغ'))),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    final r = await UmrahPeople.flag(e.$3);
    // his words go to the developer with his messages (the paper of the reports keeps a count alone)
    final t = why.text.trim();
    if (r == 1 && t.isNotEmpty) {
      final c = Cloud.I, who = c.signedIn ? c.uid : c.part;
      if (who.isNotEmpty) unawaited(c.dmSend(who, '«بلاغ» ${tr('اسم في المسابقة')} «${e.$1}»: $t'));
    }
    if (!mounted) return;
    toast(context, r == 1 ? tr('وصل بلاغك، شكرًا لك') : r == 0 ? tr('سبق أن بلّغت عن هذا الاسم') : r == -1 ? tr('ادخل بحسابك أولًا') : tr('تعذّر الإرسال، تأكد من الإنترنت'));
  }

  /// A press on a name: a reader may say it is not fit to be shown; the developer sees where its points came from
  /// (and says the same by a long press).
  Widget _row((String, String, String) e) => Builder(
      builder: (c) => UmrahPeople._dev
          ? GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => openEntrant(context, e), onLongPress: () => _flag(e, c), child: _rowFace(e))
          : GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => _flag(e, c), child: _rowFace(e)));

  Widget _rowFace((String, String, String) e) {
    final mine = widget.mine || (Cloud.I.isDev && DevGuests.I.has(e.$3)) || MyGuests.I.has(e.$3) || (MyGuests.peek?.contains(e.$1) ?? false);
    final brown = mine ? kGuestGreen : brownOf(context);
    final first = e.$1.characters.isEmpty ? '' : e.$1.characters.first;
    // under the name, for the developer alone: how long ago he registered, and the day and the hour
    final joined = UmrahPeople.of(e);
    return SizedBox(
      height: joined.isEmpty ? 46 : 60,
      child: Row(children: [
        Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(shape: BoxShape.circle, color: brown.withValues(alpha: 0.12)),
          child: Text(first, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: brown, height: 1.2)),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Flexible(child: Text(e.$1, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: mine ? kGuestGreen : null))),
              if (mine && !widget.mine) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(color: kGuestGreen.withValues(alpha: 0.13), borderRadius: BorderRadius.circular(10)),
                  child: Text(tr('انضم عن طريقك'), maxLines: 1, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: kGuestGreen, height: 1.5)),
                ),
              ],
              const SizedBox(width: 8),
            ]),
            if (joined.isNotEmpty) Text(joined, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, height: 1.5, fontWeight: FontWeight.w600, color: softInk(context))),
          ]),
        ),
        // for the developer: his points at the last count, between the name and the land
        if (UmrahPeople._dev && UmrahPeople.scores[e.$3] != null)
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(color: brown.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(10)),
              child: Text(umrahNum(UmrahPeople.scores[e.$3]!), maxLines: 1, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: brown, height: 1.5)),
            ),
          ),
        if (e.$2.isNotEmpty) Text(e.$2, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: softInk(context))),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final soft = softInk(context);
    final n = _l.length;
    final shown = n <= 3 ? _l : [for (var k = 0; k < 3; k++) _l[(_i + k) % n]];
    if ((widget.inDraw || widget.mine) && n == 0) return const SizedBox.shrink();
    if (widget.all) {
      final line = Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.07);
      return Padding(
        padding: const EdgeInsets.fromLTRB(6, 2, 6, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(width: 4, height: 16, decoration: BoxDecoration(color: brownOf(context), borderRadius: BorderRadius.circular(2))),
            const SizedBox(width: 8),
            Expanded(child: Text(tr('المشاركون'), style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800))),
            // how many take part in all, not how many names are on the page yet
            if (n > 0) Text(umrahNum(math.max(n, UmrahPeople.total ?? 0)), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: soft)),
          ]),
          const SizedBox(height: 6),
          if (n == 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(0, 6, 0, 8),
              child: Text(tr('كن أول المشاركين.'), style: TextStyle(fontSize: 13, height: 1.7, color: soft)),
            )
          else
            for (final (k, e) in _l.indexed) ...[
              if (k > 0) Divider(height: 1, thickness: 1, indent: 45, color: line),
              _row(e),
            ],
          if (_restBusy)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Center(child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: brownOf(context)))),
            ),
        ]),
      );
    }
    final inside = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (!widget.mine) Row(children: [
          Container(width: 4, height: 16, decoration: BoxDecoration(color: brownOf(context), borderRadius: BorderRadius.circular(2))),
          const SizedBox(width: 8),
          Expanded(child: Text(widget.inDraw ? tr('دخلوا السحب') : tr('المشاركون'), style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800))),
          if (n > 0) Text(umrahNum(n >= 60 ? math.max(n, UmrahPeople.totalIn ?? 0) : n), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: soft)),
        ]),
        const SizedBox(height: 6),
        if (n == 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(0, 6, 0, 8),
            child: Text(tr('كن أول المشاركين.'), style: TextStyle(fontSize: 13, height: 1.7, color: soft)),
          )
        else
          // a finger moves the names up and down (asked 2027-01-02: «أستطيع تحريكه وأرى الذين فوق أو تحت»); the box
          // waits while it is held and for a while after, then goes on by itself
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onVerticalDragStart: n > 3
                ? (_) {
                    _resume?.cancel();
                    _beat.stop();
                    _pull = 0;
                  }
                : null,
            onVerticalDragUpdate: n > 3
                ? (d) {
                    _pull += d.delta.dy;
                    var by = 0;
                    while (_pull <= -38) {
                      _pull += 38;
                      by++;
                    }
                    while (_pull >= 38) {
                      _pull -= 38;
                      by--;
                    }
                    if (by == 0) return;
                    HapticFeedback.selectionClick();
                    setState(() => _i = ((_i + by) % n + n) % n);
                    if (widget.inDraw && _i > _l.length - 12) unawaited(_moreIn());
                  }
                : null,
            onVerticalDragEnd: n > 3 ? (_) => _later() : null,
            onVerticalDragCancel: n > 3 ? _later : null,
            child: ClipRect(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 520),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              layoutBuilder: (cur, prev) => Stack(alignment: Alignment.topCenter, children: [...prev, if (cur != null) cur]),
              transitionBuilder: (child, a) {
                // the coming names rise from below, the leaving ones go up
                final coming = child.key == ValueKey(_i);
                return SlideTransition(
                  position: Tween<Offset>(begin: Offset(0, coming ? 0.34 : -0.34), end: Offset.zero).animate(a),
                  child: FadeTransition(opacity: a, child: child),
                );
              },
              child: Column(key: ValueKey(_i), mainAxisSize: MainAxisSize.min, children: [for (final e in shown) _row(e)]),
            ),
          ),
          ),
      ]);
    // inside his own card it has no card of its own
    if (widget.mine) return inside;
    return Padding(padding: EdgeInsets.only(bottom: widget.inDraw ? 12 : 0), child: SoftCard(
      radius: 22,
      padding: const EdgeInsets.fromLTRB(16, 13, 16, 10),
      child: inside,
    ));
  }
}

/// Lets what it holds lean under the finger as a card held in the hand does, and come back when let
/// go; a slow breath keeps it alive when left alone.
class _Tilt extends StatefulWidget {
  final Widget child;
  const _Tilt({required this.child});
  @override
  State<_Tilt> createState() => _TiltState();
}

class _TiltState extends State<_Tilt> with TickerProviderStateMixin {
  late final AnimationController _back = AnimationController(vsync: this, duration: const Duration(milliseconds: 620));
  late final AnimationController _breath = AnimationController(vsync: this, duration: const Duration(seconds: 7));
  late final Endless _live = Endless(_breath, this);
  double _x = 0, _y = 0, _x0 = 0, _y0 = 0;
  bool _held = false;

  @override
  void initState() {
    super.initState();
    _live;
    // turned light or back while the card is in sight: its shadow follows
    Lite.on.addListener(_again);
    _back.addListener(() {
      final t = Curves.elasticOut.transform(_back.value);
      setState(() {
        _x = _x0 * (1 - t);
        _y = _y0 * (1 - t);
      });
    });
  }

  void _again() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    Lite.on.removeListener(_again);
    _live.dispose();
    _back.dispose();
    _breath.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
        onPanStart: (_) {
          _back.stop();
          _held = true;
        },
        onPanUpdate: (d) => setState(() {
          _y = (_y + d.delta.dx * 0.008).clamp(-0.55, 0.55);
          _x = (_x - d.delta.dy * 0.008).clamp(-0.45, 0.45);
        }),
        onPanEnd: (_) {
          _held = false;
          _x0 = _x;
          _y0 = _y;
          _back.forward(from: 0);
        },
        onPanCancel: () {
          _held = false;
          _x0 = _x;
          _y0 = _y;
          _back.forward(from: 0);
        },
        child: AnimatedBuilder(
          animation: _breath,
          child: widget.child,
          builder: (context, child) {
            final b = _held ? 0.0 : math.sin(_breath.value * 2 * math.pi);
            final rx = _x + b * 0.025, ry = _y + math.cos(_breath.value * 2 * math.pi) * (_held ? 0 : 0.045) - 0.06;
            return Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
              // its shadow on the wall behind, moving against the lean (a blur drawn again at every frame: a
              // weak phone is spared it)
              if (!Lite.on.value) Positioned.fill(child: Transform.translate(
                offset: Offset(-ry * 46, 26 + rx * 30),
                // a plain rounded shadow of the card's own size: the soft edge hides the lean, and it costs
                // next to nothing, where blurring the card's picture did so at every frame
                child: Transform.scale(
                  scaleX: math.cos(ry),
                  scaleY: math.cos(rx),
                  child: const DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.all(Radius.circular(18)),
                      boxShadow: [BoxShadow(color: Color(0x54000000), blurRadius: 27)],
                    ),
                  ),
                ),
              )),
              Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 0.0013)
                  ..rotateX(rx)
                  ..rotateY(ry)
                  ..rotateZ(-0.035),
                child: child,
              ),
            ]);
          },
        ),
      );
}

/// The card of taking part, made as the cloth of the Kaaba is made: black woven silk, the gold belt
/// round its upper part with its panels and roundels, and the door in gold at its side; the reader's
/// name and the number of his taking part are written on it.
class KiswahCard extends StatelessWidget {
  final double width;
  final String name, code;

  /// No name yet: the place of the name is written faintly.
  final bool faint;
  const KiswahCard({super.key, required this.width, required this.name, required this.code, this.faint = false});
  @override
  Widget build(BuildContext context) {
    final h = width / 1.586;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    const cream = Color(0xFFF3E6C4);
    final r = BorderRadius.circular(width * 0.052);
    return SizedBox(
      width: width,
      height: h,
      child: ClipRRect(
        borderRadius: r,
        child: Stack(fit: StackFit.expand, children: [
          // the face of the card is the cloth itself: a photograph of the belt of the Kaaba, as it was taken
          Image.asset('assets/images/kiswah.webp',
              fit: BoxFit.cover,
              filterQuality: FilterQuality.medium,
              errorBuilder: (_, __, ___) => CustomPaint(painter: _Kiswah(rtl))),
          // a little shade at the head, for the words on it
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [
                Colors.black.withValues(alpha: 0.30),
                Colors.black.withValues(alpha: 0),
              ], stops: const [0, 0.5]),
            ),
          ),
          DecoratedBox(decoration: BoxDecoration(borderRadius: r, border: Border.all(color: const Color(0xFFD9B766).withValues(alpha: 0.75), width: math.max(0.8, width * 0.0042)))),
          Padding(
            padding: EdgeInsets.fromLTRB(width * 0.065, h * 0.085, width * 0.065, h * 0.50),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Text('تبيان القرآن', style: TextStyle(fontSize: width * 0.040, fontWeight: FontWeight.w800, color: cream.withValues(alpha: 0.92), height: 1.2)),
                const Spacer(),
                Text(tr('مسابقة العمرة'), style: TextStyle(fontSize: width * 0.036, fontWeight: FontWeight.w700, color: cream.withValues(alpha: 0.70), height: 1.2)),
              ]),
              const Spacer(),
              SizedBox(
                width: width * 0.80,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(name, maxLines: 1, style: TextStyle(fontSize: width * 0.066, fontWeight: FontWeight.w800, color: cream.withValues(alpha: faint ? 0.45 : 1), height: 1.4)),
                ),
              ),
              if (code.isNotEmpty)
                Text(code, textDirection: TextDirection.ltr, style: TextStyle(fontSize: width * 0.034, fontWeight: FontWeight.w700, color: cream.withValues(alpha: 0.66), letterSpacing: width * 0.006, height: 1.3)),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Kiswah extends CustomPainter {
  final bool rtl;
  _Kiswah(this.rtl);

  static const _g1 = Color(0xFFEFD68C), _g2 = Color(0xFFC29A3C), _g3 = Color(0xFF8F6C22);

  static const _deep = Color(0xFF5E4410);

  Shader _gold(Rect r) => ui.Gradient.linear(r.topLeft, r.bottomRight, const [Color(0xFFF7E6AE), _g1, _g2, _g3, Color(0xFFD8B65C)], const [0, 0.22, 0.52, 0.80, 1]);

  /// A thing worked in raised gold thread: its shade under it, its face, and the light along its upper lip.
  void _raised(Canvas c, Path p, double u) {
    final b = p.getBounds();
    c.drawPath(p.shift(Offset(0, u * 0.9)), Paint()..color = Colors.black.withValues(alpha: 0.65)..maskFilter = MaskFilter.blur(BlurStyle.normal, u * 0.7));
    c.drawPath(p, Paint()..shader = _gold(b));
    c.save();
    c.clipPath(p);
    c.drawPath(p.shift(Offset(0, u * 0.45)), Paint()..style = PaintingStyle.stroke..strokeWidth = u * 0.6..color = const Color(0xFFFFF6D8).withValues(alpha: 0.75));
    c.restore();
  }

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height, u = w * 0.0045;
    final card = RRect.fromRectAndRadius(Offset.zero & s, Radius.circular(w * 0.052));
    canvas.save();
    canvas.clipRRect(card);
    // the black silk, lit from its upper corner
    canvas.drawRect(Offset.zero & s, Paint()..shader = ui.Gradient.radial(Offset(w * 0.78, -h * 0.1), w * 1.05, const [Color(0xFF39342B), Color(0xFF1A1712), Color(0xFF070605)], const [0, 0.45, 1]));
    // its weave: the bands of chevrons the cloth is woven in, one bright and one dull
    final cw = w * 0.052, ch = h * 0.062;
    for (var row = 0; row * ch < h + ch; row++) {
      final y = row * ch, p = Path()..moveTo(-cw, y);
      for (var k = 0; k * cw / 2 <= w + cw; k++) {
        p.lineTo(k * cw / 2, y + (k.isEven ? ch * 0.8 : 0));
      }
      canvas.drawPath(p, Paint()..style = PaintingStyle.stroke..strokeWidth = row.isEven ? ch * 0.30 : ch * 0.10..color = Colors.white.withValues(alpha: row.isEven ? 0.030 : 0.055));
    }
    // the belt: black, between two borders of gold with a row of beads along each
    final top = h * 0.255, bh = h * 0.215;
    canvas.drawRect(Rect.fromLTWH(0, top, w, bh), Paint()..color = const Color(0xFF0B0907));
    for (final y in [top, top + bh * 0.92]) {
      _raised(canvas, Path()..addRect(Rect.fromLTWH(-2, y, w + 4, bh * 0.08)), u * 0.8);
    }
    final beads = Path();
    for (var x = w * 0.012; x < w; x += w * 0.024) {
      beads.addOval(Rect.fromCircle(center: Offset(x, top + bh * 0.145), radius: bh * 0.026));
      beads.addOval(Rect.fromCircle(center: Offset(x, top + bh * 0.855), radius: bh * 0.026));
    }
    canvas.drawPath(beads, Paint()..color = _g2);
    // its long panels, their ends drawn to a point, and in each a stem that winds with its leaves
    final ph = bh * 0.50, pw = w * 0.30, gap = w * 0.105, cy = top + bh / 2;
    final work = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = ph * 0.055
      ..color = _deep;
    for (var x = w * 0.5 - pw / 2 - (pw + gap); x < w; x += pw + gap) {
      Path panel(double d) {
        final l = x + d * 1.6, r = x + pw - d * 1.6, t = cy - ph / 2 + d, b = cy + ph / 2 - d, e = ph * 0.42;
        return Path()
          ..moveTo(l, cy)
          ..quadraticBezierTo(l + e * 0.55, cy - e * 0.15, l + e, t)
          ..lineTo(r - e, t)
          ..quadraticBezierTo(r - e * 0.55, cy - e * 0.15, r, cy)
          ..quadraticBezierTo(r - e * 0.55, cy + e * 0.15, r - e, b)
          ..lineTo(l + e, b)
          ..quadraticBezierTo(l + e * 0.55, cy + e * 0.15, l, cy)
          ..close();
      }

      _raised(canvas, panel(0), u);
      canvas.drawPath(panel(ph * 0.10), Paint()..style = PaintingStyle.stroke..strokeWidth = ph * 0.035..color = _deep.withValues(alpha: 0.8));
      final a = x + ph * 0.75, z = x + pw - ph * 0.75, stem = Path()..moveTo(a, cy);
      const waves = 6;
      final seg = (z - a) / waves;
      for (var k = 0; k < waves; k++) {
        final up = k.isEven ? -1.0 : 1.0, x0 = a + seg * k;
        stem.quadraticBezierTo(x0 + seg / 2, cy + up * ph * 0.42, x0 + seg, cy);
        // a leaf in each bend, on the side the stem leaves empty
        final m = Offset(x0 + seg / 2, cy - up * ph * 0.10);
        canvas.drawPath(
            Path()
              ..moveTo(m.dx - seg * 0.30, m.dy)
              ..quadraticBezierTo(m.dx, m.dy - up * ph * 0.26, m.dx + seg * 0.30, m.dy)
              ..quadraticBezierTo(m.dx, m.dy + up * ph * 0.05, m.dx - seg * 0.30, m.dy)
              ..close(),
            Paint()..color = _deep);
      }
      canvas.drawPath(stem, work);
      // the roundel between two panels: rings, and a flower of eight leaves
      final c = Offset(x + pw + gap / 2, cy), rr = ph * 0.44;
      _raised(canvas, Path()..addOval(Rect.fromCircle(center: c, radius: rr)), u);
      canvas.drawCircle(c, rr * 0.76, Paint()..color = const Color(0xFF0B0907));
      final petals = Path();
      for (var k = 0; k < 8; k++) {
        final m = Matrix4.identity()
          ..translate(c.dx, c.dy)
          ..rotateZ(k * math.pi / 4);
        petals.addPath(Path()..addOval(Rect.fromCenter(center: Offset(0, -rr * 0.40), width: rr * 0.26, height: rr * 0.50)), Offset.zero, matrix4: m.storage);
      }
      canvas.drawPath(petals, Paint()..shader = _gold(Rect.fromCircle(center: c, radius: rr)));
      canvas.drawCircle(c, rr * 0.13, Paint()..color = const Color(0xFFF7E6AE));
    }
    // the door, at the side the page ends on: its frame, its two leaves with their panels, rings and lock
    final dw = w * 0.165, dh = h * 0.415;
    final dx = rtl ? w * 0.07 : w - w * 0.07 - dw;
    final door = Rect.fromLTWH(dx, h - dh, dw, dh + 4);
    _raised(canvas, Path()..addRRect(RRect.fromRectAndCorners(door, topLeft: Radius.circular(w * 0.010), topRight: Radius.circular(w * 0.010))), u);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.0032
      ..color = _deep;
    final light = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.0018
      ..color = const Color(0xFFFFF3CC).withValues(alpha: 0.8);
    void cut(Path p) {
      canvas.drawPath(p.shift(Offset(0, w * 0.0026)), light);
      canvas.drawPath(p, line);
    }

    cut(Path()..addRect(Rect.fromLTRB(door.left + dw * 0.09, door.top + dw * 0.09, door.right - dw * 0.09, door.bottom)));
    final head = Rect.fromLTRB(door.left + dw * 0.17, door.top + dw * 0.17, door.right - dw * 0.17, door.top + dh * 0.27);
    cut(Path()..addRRect(RRect.fromRectAndRadius(head, Radius.circular(head.height / 2))));
    cut(Path()
      ..moveTo(door.center.dx, head.bottom + dh * 0.04)
      ..lineTo(door.center.dx, door.bottom));
    for (final sx in const [-1.0, 1.0]) {
      final x = door.center.dx + sx * dw * 0.205;
      final leaf = Rect.fromLTRB(x - dw * 0.125, head.bottom + dh * 0.06, x + dw * 0.125, door.top + dh * 0.66);
      cut(Path()
        ..moveTo(leaf.left, leaf.bottom)
        ..lineTo(leaf.left, leaf.top + leaf.width * 0.55)
        ..quadraticBezierTo(leaf.left, leaf.top + leaf.width * 0.15, leaf.center.dx, leaf.top)
        ..quadraticBezierTo(leaf.right, leaf.top + leaf.width * 0.15, leaf.right, leaf.top + leaf.width * 0.55)
        ..lineTo(leaf.right, leaf.bottom)
        ..close());
      cut(Path()..addOval(Rect.fromCenter(center: leaf.center.translate(0, leaf.height * 0.08), width: leaf.width * 0.5, height: leaf.height * 0.42)));
      cut(Path()..addRect(Rect.fromLTRB(leaf.left, door.top + dh * 0.80, leaf.right, door.top + dh * 0.94)));
      cut(Path()..addOval(Rect.fromCircle(center: Offset(door.center.dx + sx * dw * 0.07, door.top + dh * 0.73), radius: dw * 0.036)));
    }
    // the light the silk takes, falling across it from corner to corner
    canvas.drawRect(
        Offset.zero & s,
        Paint()
          ..blendMode = BlendMode.screen
          ..shader = ui.Gradient.linear(Offset(w * 0.95, 0), Offset(w * 0.25, h), [Colors.white.withValues(alpha: 0.16), Colors.white.withValues(alpha: 0.02), Colors.white.withValues(alpha: 0.09), Colors.white.withValues(alpha: 0)], const [0, 0.32, 0.46, 0.62]));
    canvas.restore();
    // its edge, bound in a fine thread of gold
    canvas.drawRRect(card.deflate(w * 0.003), Paint()..style = PaintingStyle.stroke..strokeWidth = w * 0.006..shader = _gold(Offset.zero & s));
  }

  @override
  bool shouldRepaint(_Kiswah o) => o.rtl != rtl;
}

/// The Kaaba as the mark of the contest: its black cloth, the gold band round its upper part and its
/// door, on a pale disc rimmed in gold (or, on a dark card, on a disc of pale gold).
class KaabaMark extends StatelessWidget {
  final double size;
  final bool onDark;
  const KaabaMark({super.key, this.size = 52, this.onDark = false});
  @override
  Widget build(BuildContext context) => SizedBox(width: size, height: size, child: CustomPaint(painter: _KaabaPaint(onDark, isDark(context))));
}

class _KaabaPaint extends CustomPainter {
  final bool onDark, night;
  _KaabaPaint(this.onDark, this.night);
  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, c = s.center(Offset.zero);
    const gold = Color(0xFFC9A24A), band = Color(0xFFD9B759);
    canvas.drawCircle(c, w / 2 - 1, Paint()..color = onDark ? const Color(0xFFF6EBD0) : (night ? const Color(0xFF2A251D) : const Color(0xFFFFFBF1)));
    canvas.drawCircle(c, w / 2 - 1, Paint()..style = PaintingStyle.stroke..strokeWidth = w * 0.045..color = gold);
    final kb = Rect.fromCenter(center: c + Offset(0, w * 0.01), width: w * 0.47, height: w * 0.50);
    canvas.drawRRect(RRect.fromRectAndRadius(kb.shift(Offset(0, w * 0.02)), Radius.circular(w * 0.05)), Paint()..color = Colors.black.withValues(alpha: 0.22)..maskFilter = MaskFilter.blur(BlurStyle.normal, w * 0.03));
    canvas.drawRRect(RRect.fromRectAndRadius(kb, Radius.circular(w * 0.05)), Paint()..shader = ui.Gradient.linear(kb.topLeft, kb.bottomRight, const [Color(0xFF2E2A22), Color(0xFF0D0B08)]));
    canvas.drawRect(Rect.fromLTWH(kb.left, kb.top + kb.height * 0.22, kb.width, kb.height * 0.15), Paint()..color = band);
    canvas.drawRect(Rect.fromLTWH(kb.left, kb.top + kb.height * 0.275, kb.width, kb.height * 0.04), Paint()..color = const Color(0xFF8A6A1E));
    for (var i = 0; i < 4; i++) {
      canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(kb.left + kb.width * (0.11 + i * 0.212), kb.top + kb.height * 0.46, kb.width * 0.14, kb.height * 0.07), Radius.circular(w * 0.01)),
          Paint()..color = band.withValues(alpha: 0.85));
    }
    canvas.drawRRect(
        RRect.fromRectAndCorners(Rect.fromLTWH(kb.right - kb.width * 0.40, kb.bottom - kb.height * 0.40, kb.width * 0.22, kb.height * 0.34), topLeft: Radius.circular(w * 0.02), topRight: Radius.circular(w * 0.02)),
        Paint()..color = band);
    canvas.drawRect(Rect.fromLTWH(kb.left + 1, kb.bottom - kb.height * 0.07, kb.width - 2, kb.height * 0.04), Paint()..color = Colors.white.withValues(alpha: 0.2));
  }

  @override
  bool shouldRepaint(_KaabaPaint o) => o.onDark != onDark || o.night != night;
}

/// The ground of the participant's card: a warm dark pane with a fine lattice of eight-pointed forms in
/// faint gold, as the gates of the Two Mosques are worked.
class _Lattice extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final r = Offset.zero & s;
    canvas.drawRect(r, Paint()..shader = ui.Gradient.linear(r.topRight, r.bottomLeft, const [Color(0xFF4A3A22), Color(0xFF2A2116), Color(0xFF1C1610)], const [0, 0.6, 1]));
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = const Color(0xFFD9B759).withValues(alpha: 0.13);
    const u = 34.0;
    for (var y = -u; y < s.height + u; y += u) {
      for (var x = -u; x < s.width + u; x += u) {
        final c = Offset(x + u / 2, y + u / 2);
        // two squares, one turned an eighth of a turn: the eight-pointed form
        canvas.drawRect(Rect.fromCenter(center: c, width: u * 0.62, height: u * 0.62), line);
        final d = u * 0.62 / math.sqrt2;
        canvas.drawPath(
            Path()
              ..moveTo(c.dx, c.dy - d)
              ..lineTo(c.dx + d, c.dy)
              ..lineTo(c.dx, c.dy + d)
              ..lineTo(c.dx - d, c.dy)
              ..close(),
            line);
      }
    }
    canvas.drawRRect(RRect.fromRectAndRadius(r.deflate(5), const Radius.circular(21)), Paint()..style = PaintingStyle.stroke..strokeWidth = 1..color = const Color(0xFFD9B759).withValues(alpha: 0.35));
  }

  @override
  bool shouldRepaint(_Lattice o) => false;
}


/// The lands, each with its flag, for the one who wishes to show his: a list to search, and at its head «بلا بلد».
const List<(String, String)> _kLands = [
  ('SA', 'السعودية'), ('YE', 'اليمن'), ('EG', 'مصر'), ('AE', 'الإمارات'), ('KW', 'الكويت'), ('QA', 'قطر'), ('BH', 'البحرين'), ('OM', 'عُمان'),
  ('IQ', 'العراق'), ('SY', 'سوريا'), ('JO', 'الأردن'), ('PS', 'فلسطين'), ('LB', 'لبنان'), ('LY', 'ليبيا'), ('TN', 'تونس'), ('DZ', 'الجزائر'),
  ('MA', 'المغرب'), ('MR', 'موريتانيا'), ('SD', 'السودان'), ('SO', 'الصومال'), ('DJ', 'جيبوتي'), ('KM', 'جزر القمر'), ('TR', 'تركيا'), ('IR', 'إيران'),
  ('PK', 'باكستان'), ('AF', 'أفغانستان'), ('IN', 'الهند'), ('BD', 'بنغلاديش'), ('ID', 'إندونيسيا'), ('MY', 'ماليزيا'), ('BN', 'بروناي'), ('SG', 'سنغافورة'),
  ('TH', 'تايلاند'), ('PH', 'الفلبين'), ('CN', 'الصين'), ('JP', 'اليابان'), ('KR', 'كوريا الجنوبية'), ('UZ', 'أوزبكستان'), ('KZ', 'كازاخستان'), ('TJ', 'طاجيكستان'),
  ('KG', 'قيرغيزستان'), ('TM', 'تركمانستان'), ('AZ', 'أذربيجان'), ('RU', 'روسيا'), ('BA', 'البوسنة والهرسك'), ('XK', 'كوسوفو'), ('MK', 'مقدونيا الشمالية'),
  ('NG', 'نيجيريا'), ('NE', 'النيجر'), ('TD', 'تشاد'), ('ML', 'مالي'), ('SN', 'السنغال'), ('GM', 'غامبيا'), ('GN', 'غينيا'), ('BF', 'بوركينا فاسو'),
  ('CI', 'ساحل العاج'), ('GH', 'غانا'), ('CM', 'الكاميرون'), ('ET', 'إثيوبيا'), ('ER', 'إريتريا'), ('KE', 'كينيا'), ('TZ', 'تنزانيا'), ('ZA', 'جنوب أفريقيا'),
  ('US', 'الولايات المتحدة'), ('CA', 'كندا'), ('GB', 'بريطانيا'), ('FR', 'فرنسا'), ('DE', 'ألمانيا'), ('NL', 'هولندا'), ('BE', 'بلجيكا'), ('SE', 'السويد'),
  ('NO', 'النرويج'), ('DK', 'الدنمارك'), ('IT', 'إيطاليا'), ('ES', 'إسبانيا'), ('CH', 'سويسرا'), ('AT', 'النمسا'), ('AU', 'أستراليا'), ('NZ', 'نيوزيلندا'), ('BR', 'البرازيل'),
];

String _flagOf(String code) => String.fromCharCodes([for (final c in code.codeUnits) 0x1F1E6 + c - 65]);

/// The lands in a small crystal window with a search, like the app's other small windows: it rises over the
/// page, the page shows through it, and a touch outside closes it.
Future<String?> _pickLand(BuildContext context) {
  HapticFeedback.selectionClick();
  final dir = Directionality.of(context);
  return showGeneralDialog<String>(
    context: context,
    // its glass comes in by itself (GlassComing): the window's own fading would take the frost away on the way
    transitionBuilder: (_, __, ___, child) => child,
    barrierDismissible: true,
    barrierLabel: '',
    barrierColor: Colors.black.withValues(alpha: 0.16),
    transitionDuration: const Duration(milliseconds: 320),
    pageBuilder: (ctx, a, _) {
      final mq = MediaQuery.of(ctx);
      final w = math.min(344.0, mq.size.width - 24);
      // what the keyboard leaves of the screen
      final free = mq.size.height - mq.padding.top - mq.viewInsets.bottom - 24;
      final h = math.min(480.0, math.max(200.0, free - 12));
      return FirstDrawn(child: Stack(children: [
        Positioned(
          left: (mq.size.width - w) / 2,
          width: w,
          top: mq.padding.top + 12 + math.max(0.0, (free - 12 - h) / 2),
          height: h,
          child: GlassComing(a: a, child: AnimatedBuilder(
            animation: a,
            builder: (_, child) {
              final v = Curves.easeOutBack.transform(a.value.clamp(0.0, 1.0));
              return Transform.scale(scale: 0.6 + 0.4 * v, child: child);
            },
            child: Glass(radius: 30, tint: 1.75, child: Directionality(textDirection: dir, child: const _LandPick())),
          )),
        ),
      ]));
    },
  );
}

class _LandPick extends StatefulWidget {
  const _LandPick();
  @override
  State<_LandPick> createState() => _LandPickState();
}

class _LandPickState extends State<_LandPick> {
  String _q = '';
  @override
  Widget build(BuildContext context) {
    final soft = softInk(context);
    final l = [for (final e in _kLands) if (_q.isEmpty || e.$2.contains(_q)) e];
    Widget row(String flag, String name, String sub, String out) => InkWell(
          onTap: () => Navigator.of(context).pop(out),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
            child: Row(children: [
              SizedBox(width: 38, child: Text(flag, style: const TextStyle(fontSize: 24, height: 1.2))),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(name, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, height: 1.5)),
                  if (sub.isNotEmpty) Text(sub, style: TextStyle(fontSize: 12, color: soft, height: 1.4)),
                ]),
              ),
            ]),
          ),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
        child: Text(tr('البلد'), style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800)),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
        child: TextField(
          onChanged: (v) => setState(() => _q = v.trim()),
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(hintText: tr('ابحث عن بلد'), isDense: true, prefixIcon: Icon(Sf.search_rounded, size: 20, color: soft)),
        ),
      ),
      Expanded(
        child: ListView(padding: const EdgeInsets.only(top: 2, bottom: 12), children: [
          if (_q.isEmpty) row('', tr('بلا بلد'), tr('يظهر اسمك وحده'), ''),
          for (final e in l) row(_flagOf(e.$1), e.$2, '', '${_flagOf(e.$1)} ${e.$2}'),
          if (l.isEmpty) Padding(padding: const EdgeInsets.all(26), child: Center(child: Text(tr('لا نتائج'), style: TextStyle(color: soft)))),
        ]),
      ),
    ]);
  }
}
