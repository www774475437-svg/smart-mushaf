import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'cloud.dart';
import 'readers.dart';

/// One version of the app and those who have it.
class VerUse {
  final String ver;
  final List<ReaderUse> who;
  const VerUse(this.ver, this.who);
}

/// Every reader's paper, kept on the developer's own phone: what the server cannot count by itself (who has which
/// version, who has moved to a newer one, who came back) is counted here, and the names stand behind each number.
/// All of them are brought once; after that only the papers that have changed since. Once in a week the whole is
/// brought afresh, so that a paper taken away by its owner is not kept here either.
class ReadersBook extends ChangeNotifier {
  ReadersBook._();
  static final ReadersBook I = ReadersBook._();

  static List<ReaderUse>? peek;

  List<ReaderUse> all = const [];
  final Map<String, Map<String, dynamic>> _raw = {};

  /// When the whole was last brought, and the time on the newest paper here.
  int _whole = 0, _upTo = 0;
  bool _read = false;
  bool busy = false, failed = false;
  bool get ready => all.isNotEmpty;
  static const _week = 7 * 86400000;
  static const _part = 1000;

  /// The way the file is kept. Those kept before 2 may lack readers (a phone whose clock runs ahead had hidden all who
  /// came after it), so they are brought afresh once.
  static const _form = 2;

  /// The time up to which nothing newer needs asking for: never past [now], for a phone whose clock runs ahead writes an
  /// hour that has not come, and the papers of all the others are still to be asked for.
  static int upToOf(Iterable<int> times, int now) => times.fold(0, (a, t) => t <= now && t > a ? t : a);

  /// When the numbers here were last brought.
  int at = 0;

  static const _keys = ['u', 'n', 'o', 'm', 'v', 'f', 'l', 'at', 'dy', 'rd', 'ls', 'ts', 'h'];

  Future<File> _file() async => File('${(await getApplicationSupportDirectory()).path}/readers_book.json');

  Future<void> load() async {
    if (peek != null) {
      all = peek!;
      newest = latest(versions())?.ver ?? '';
      notifyListeners();
      return;
    }
    if (busy || !Cloud.I.isDev) return;
    busy = true;
    failed = false;
    notifyListeners();
    try {
      if (!_read) {
        _read = true;
        try {
          final f = await _file();
          if (f.existsSync()) {
            final m = await compute(_open, await f.readAsString());
            _whole = m['form'] == _form ? (m['whole'] as num?)?.toInt() ?? 0 : 0;
            at = (m['got'] as num?)?.toInt() ?? 0;
            _upTo = (m['upTo'] as num?)?.toInt() ?? 0;
            for (final e in (m['p'] as Map).entries) {
              _raw['${e.key}'] = Map<String, dynamic>.from(e.value as Map);
            }
            _make();
          }
        } catch (_) {}
      }
      final now = DateTime.now().millisecondsSinceEpoch;
      final afresh = now - _whole > _week;
      final got = <String, Map<String, dynamic>>{};
      // some minutes before the newest here, for phones whose clocks are a little late
      final from = afresh ? 0 : max(0, min(_upTo, now) - 10 * 60000);
      final ask = FirebaseFirestore.instance.collection('use').where('at', isGreaterThan: from).orderBy('at').limit(_part);
      DocumentSnapshot<Map<String, dynamic>>? after;
      while (true) {
        final q = await (after == null ? ask : ask.startAfterDocument(after)).get();
        for (final d in q.docs) {
          final m = d.data();
          got[d.id] = {for (final k in _keys) k: m[k]};
        }
        if (q.docs.length < _part) break;
        after = q.docs.last;
      }
      if (afresh) {
        _raw.clear();
        _whole = now;
      }
      _raw.addAll(got);
      _upTo = upToOf(_raw.values.map((m) => (m['at'] as num?)?.toInt() ?? 0), now);
      at = now;
      _make();
      final text = await compute(jsonEncode, {'form': _form, 'whole': _whole, 'upTo': _upTo, 'got': at, 'p': _raw});
      await (await _file()).writeAsString(text, flush: true);
    } catch (_) {
      failed = true;
    }
    busy = false;
    notifyListeners();
  }

  void _make() {
    all = [for (final e in _raw.entries) if (((e.value['l'] as num?)?.toInt() ?? 0) > 0) ReaderUse.of(e.key, e.value)]..sort((a, b) => b.at.compareTo(a.at));
    newest = latest(versions())?.ver ?? '';
  }

  /// The name of the latest version that is out ([latest]).
  String newest = '';

  // ---- what is counted

  /// Those for whom this is the first day.
  List<ReaderUse> fresh(int day) => [for (final r in all) if (r.first == day && r.last == day && !r.began(day).$2) r];

  /// Those who had the app before this day and opened it on it.
  List<ReaderUse> back(int day) {
    final f = {for (final r in fresh(day)) r.id};
    return [for (final r in all) if (r.last == day && !f.contains(r.id)) r];
  }

  /// Those who still have it, as near as the app can tell: it was opened in the last thirty days. A copy that was
  /// deleted says nothing of it.
  List<ReaderUse> having(int day) => [for (final r in all) if (day - r.last < 30) r];

  static List<int> _nums(String v) => [for (final m in RegExp(r'\d+').allMatches(v)) int.parse(m[0]!)];

  /// Which of two versions is the later.
  static int compareVer(String a, String b) {
    final x = _nums(a), y = _nums(b);
    // the first numbering («1.0.12») came before that of the years
    for (var i = 0; i < max(x.length, y.length); i++) {
      final p = i < x.length ? x[i] : 0, q = i < y.length ? y[i] : 0;
      if (p != q) return p.compareTo(q);
    }
    return 0;
  }

  /// The versions in people's hands, the newest first.
  List<VerUse> versions() {
    final m = <String, List<ReaderUse>>{};
    for (final r in all) {
      m.putIfAbsent(r.ver, () => []).add(r);
    }
    final l = [for (final e in m.entries) VerUse(e.key, e.value)]..sort((a, b) => a.ver.isEmpty ? 1 : (b.ver.isEmpty ? -1 : compareVer(b.ver, a.ver)));
    return l;
  }

  /// The latest version that is out for people: the newest one in the hands of several (one that two or three have is
  /// being tried before it goes out).
  static VerUse? latest(List<VerUse> l) {
    final named = [for (final v in l) if (v.ver.isNotEmpty) v];
    if (named.isEmpty) return null;
    final most = named.fold<int>(0, (n, v) => max(n, v.who.length));
    final enough = min(5, max(1, most));
    return named.firstWhere((v) => v.who.length >= enough, orElse: () => named.first);
  }

  /// Of those who have [v], the ones who had the app before it and moved to it: they began before the first day on
  /// which someone began with it.
  static List<ReaderUse> moved(VerUse v) {
    final day = v.who.where((r) => r.days <= 1 && r.first == r.last).fold<int>(1 << 30, (d, r) => min(d, r.first));
    if (day == 1 << 30) return [for (final r in v.who) if (r.days > 1) r];
    return [for (final r in v.who) if (r.first < day) r];
  }
}

Map<String, dynamic> _open(String s) => jsonDecode(s) as Map<String, dynamic>;
