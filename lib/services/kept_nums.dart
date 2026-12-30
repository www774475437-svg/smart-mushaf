import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import 'use_time.dart' show arenaDay;

/// The developer's own numbers as they were last brought, kept on his phone with their hour: where one of them
/// cannot be brought it stays as it was, and never turns to a nought or a dash that is not true. They are of one
/// day alone: on another day they are not taken up again.
class KeptNums {
  /// When every one of them was true at the latest.
  final int at;
  final List<int> n;

  /// Some of them could not be brought now, and stand as they were at [at].
  final bool part;
  const KeptNums(this.at, this.n, {this.part = false});

  /// What is to be shown after bringing [now] (-1: could not be brought) over what was [was].
  static KeptNums over(KeptNums? was, List<int> now, int at) {
    if (was == null || was.n.length != now.length) return KeptNums(at, now);
    var part = false;
    final out = <int>[];
    for (final (i, v) in now.indexed) {
      if (v < 0 && was.n[i] >= 0) {
        part = true;
        out.add(was.n[i]);
      } else {
        out.add(v);
      }
    }
    return KeptNums(part ? min(was.at, at) : at, out, part: part);
  }

  static Future<KeptNums?> read(String key) async {
    try {
      final m = jsonDecode((await SharedPreferences.getInstance()).getString(key) ?? '') as Map;
      if (m['d'] != arenaDay()) return null;
      return KeptNums((m['at'] as num).toInt(), [for (final x in m['n'] as List) (x as num).toInt()]);
    } catch (_) {
      return null;
    }
  }

  Future<void> keep(String key) async {
    try {
      await (await SharedPreferences.getInstance()).setString(key, jsonEncode({'d': arenaDay(), 'at': at, 'n': n}));
    } catch (_) {}
  }
}
