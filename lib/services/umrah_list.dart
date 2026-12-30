import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

/// One of those the contest page shows: the name of his paper, his name, his land, his number among those who
/// joined, and the moment he came (or last wrote his name).
class UmrahEntry {
  final String id, n, c;
  final int k, at;
  const UmrahEntry(this.id, {this.n = '', this.c = '', this.k = 0, this.at = 0});

  static String _cut(Object? v) {
    final s = '${v ?? ''}'.trim();
    return s.length > 40 ? s.substring(0, 40) : s;
  }

  /// From his own paper (umrah/{id}).
  factory UmrahEntry.of(String id, Map<String, dynamic> m) =>
      UmrahEntry(id, n: _cut(m['n']), c: _cut(m['c']), k: (m['k'] as num?)?.toInt() ?? 0, at: (m['at'] as num?)?.toInt() ?? 0);

  /// From the kept list; null where it is not one of them.
  static UmrahEntry? from(Object? x) {
    if (x is! Map) return null;
    final id = x['u'];
    if (id is! String || id.isEmpty || id.length > 128) return null;
    return UmrahEntry(id, n: _cut(x['n']), c: _cut(x['c']), k: (x['k'] as num?)?.toInt() ?? 0, at: (x['at'] as num?)?.toInt() ?? 0);
  }

  Map<String, dynamic> get map => {'u': id, 'n': n, 'c': c, 'k': k, 'at': at};
  UmrahEntry as(String to) => UmrahEntry(to, n: n, c: c, k: k, at: at);
  bool same(UmrahEntry o) => id == o.id && n == o.n && c == o.c && k == o.k && at == o.at;
}

/// The kept list as it was read: the names, when it was last read whole from everyone's papers, and whether
/// there are more names than it holds.
class UmrahKept {
  final List<UmrahEntry> l;
  final int full;
  final bool more;
  const UmrahKept(this.l, this.full, this.more);
}

/// The names the contest page shows, kept together in one paper (umrahList/last: the last sixty who came;
/// umrahList/in: the first sixty of those in the draw), so that one who opens the page reads one paper and
/// not sixty. Each who joins writes his own line into it at that moment. It is made, and mended, only by a
/// whole reading of everyone's papers ([fill]), so it never stands a part for the whole: one who joined by
/// an older version of the app is not in it until the next mending, at most [fresh] later.
class UmrahList {
  static const int keep = 60;

  /// After this long one who takes part reads it whole again; after [old] one who cannot mend it reads the
  /// papers themselves, as before.
  static const int fresh = 30 * 60000, old = 60 * 60000;

  static FirebaseFirestore? peekDb;
  static FirebaseFirestore get _db => peekDb ?? FirebaseFirestore.instance;
  static DocumentReference<Map<String, dynamic>> doc(bool inDraw) => _db.collection('umrahList').doc(inDraw ? 'in' : 'last');

  /// Null where the paper is not there or is not what it should be.
  static UmrahKept? read(Map<String, dynamic>? m) {
    if (m == null || m['l'] is! List) return null;
    final seen = <String>{};
    final l = <UmrahEntry>[];
    for (final x in (m['l'] as List).take(keep)) {
      final e = UmrahEntry.from(x);
      if (e != null && seen.add(e.id)) l.add(e);
    }
    return UmrahKept(l, (m['full'] as num?)?.toInt() ?? 0, m['more'] == true);
  }

  // ---- what the list becomes (nothing is read or written here)

  /// The last sixty: the newest first. Those in the draw: by the name of the paper, as the server gives them.
  static List<UmrahEntry> sorted(Iterable<UmrahEntry> l, bool inDraw) {
    final out = [...l];
    inDraw ? out.sort((a, b) => a.id.compareTo(b.id)) : out.sort((a, b) => b.at != a.at ? b.at.compareTo(a.at) : a.id.compareTo(b.id));
    return out.take(keep).toList();
  }

  /// [e] comes into the list, or his line in it is written again. [there]: only where he is in it already,
  /// and then the moment he came stays as it was unless [e] brings one.
  static List<UmrahEntry> withOne(List<UmrahEntry> l, UmrahEntry e, {required bool inDraw, bool there = false}) {
    final was = l.where((x) => x.id == e.id).firstOrNull;
    if (there && was == null) return l;
    final one = e.at > 0 || was == null ? e : UmrahEntry(e.id, n: e.n, c: e.c, k: e.k, at: was.at);
    return sorted([for (final x in l) if (x.id != e.id) x, one], inDraw);
  }

  static List<UmrahEntry> without(List<UmrahEntry> l, String id) => [for (final x in l) if (x.id != id) x];

  /// The place under [from] went over to [to]: the line goes with it, and no one stands twice.
  static List<UmrahEntry> moved(List<UmrahEntry> l, String from, String to, bool inDraw) {
    final was = l.where((x) => x.id == from).firstOrNull;
    if (was == null) return l;
    final had = l.any((x) => x.id == to);
    return sorted([for (final x in l) if (x.id != from && x.id != to) x, if (!had) was.as(to) else l.firstWhere((x) => x.id == to)], inDraw);
  }

  static bool _eq(List<UmrahEntry> a, List<UmrahEntry> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!a[i].same(b[i])) return false;
    }
    return true;
  }

  // ---- writing

  /// One change written into the kept paper, where there is one. It never makes the paper, and it never
  /// fails the one who called it: the contest goes on without it.
  static Future<void> _change(bool inDraw, List<UmrahEntry> Function(List<UmrahEntry>) f, {bool refill = false}) async {
    try {
      final ref = doc(inDraw);
      await _db.runTransaction((tx) async {
        final d = await tx.get(ref);
        final k = read(d.data());
        if (!d.exists || k == null) return;
        final now = f(k.l);
        if (_eq(k.l, now)) return;
        // a line taken out of a full list leaves a gap: the next one who takes part reads it whole again
        tx.set(ref, {'l': [for (final e in now) e.map], 'full': refill && k.more ? 0 : k.full, 'more': k.more});
      }).timeout(const Duration(seconds: 15));
    } catch (_) {}
  }

  /// He joined, or wrote his name anew: he comes first among the last sixty.
  static Future<void> came(UmrahEntry e) => _change(false, (l) => withOne(l, e, inDraw: false));

  /// His name or land changed and nothing else: his line is written again wherever he stands.
  static Future<void> wrote(UmrahEntry e) =>
      Future.wait([for (final d in const [false, true]) _change(d, (l) => withOne(l, e, inDraw: d, there: true))]);

  /// His score reached the draw.
  static Future<void> reached(UmrahEntry e) => _change(true, (l) => withOne(l, e, inDraw: true));

  /// He left, or his name was taken off.
  static Future<void> left(String id) => Future.wait([for (final d in const [false, true]) _change(d, (l) => without(l, id), refill: true)]);

  static Future<void> went(String from, String to) => Future.wait([for (final d in const [false, true]) _change(d, (l) => moved(l, from, to, d))]);

  /// The list read whole from everyone's papers and kept: sixty reads, by one who takes part (the server's
  /// rule lets no one else write it). A line written into it while the papers were being read stays.
  static Future<bool> fill(bool inDraw) async {
    try {
      final began = DateTime.now().millisecondsSinceEpoch;
      final c = _db.collection('umrah');
      final q = await (inDraw ? c.where('in', isEqualTo: true).limit(keep) : c.orderBy('at', descending: true).limit(keep))
          .get(const GetOptions(source: Source.server))
          .timeout(const Duration(seconds: 20));
      final got = [for (final d in q.docs) UmrahEntry.of(d.id, d.data())];
      final ref = doc(inDraw);
      await _db.runTransaction((tx) async {
        final k = read((await tx.get(ref)).data());
        final have = {for (final e in got) e.id};
        // one who came while the papers were on their way is not in what was read, and is not lost
        final late = inDraw || k == null ? const <UmrahEntry>[] : [for (final e in k.l) if (!have.contains(e.id) && e.at >= began - 3000) e];
        tx.set(ref, {'l': [for (final e in sorted([...got, ...late], inDraw)) e.map], 'full': max(began, 1), 'more': q.docs.length >= keep});
      }).timeout(const Duration(seconds: 15));
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Before the whole reading: the paper is marked as being read, so of all who look at it at the same moment
  /// one alone reads the sixty. 1: this one is to read; 0: it is fresh, or another reads it now; -1: could not.
  static Future<int> claim(bool inDraw) async {
    try {
      final ref = doc(inDraw);
      return await _db.runTransaction<int>((tx) async {
        final d = await tx.get(ref);
        if (!d.exists) return 1;
        final m = d.data() ?? const {};
        final now = DateTime.now().millisecondsSinceEpoch;
        if (now - ((m['full'] as num?)?.toInt() ?? 0) <= fresh) return 0;
        tx.set(ref, {'l': m['l'] is List ? m['l'] : const [], 'full': now, 'more': m['more'] == true});
        return 1;
      }).timeout(const Duration(seconds: 15));
    } catch (_) {
      return -1;
    }
  }

  /// True where the paper is whole and fresh after it.
  static Future<bool> mend(bool inDraw) async {
    final c = await claim(inDraw);
    return c == 0 || (c == 1 && await fill(inDraw));
  }
}
