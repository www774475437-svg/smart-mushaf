import 'package:flutter/services.dart';

import '../data/reciter_surahs.dart';

/// Where each ayah begins and ends in the recordings of all the reciters, kept inside the app
/// (assets/timing, one small file for each, written by tool/pack_timing.py), so that following the ayahs
/// asks nothing of the network and waits for no one.
class AyahTimes {
  AyahTimes._();

  static final Map<int, List<List<List<int>>>> _in = {};

  /// The surah's times by the reading's number: [ayah, startMs, endMs]; null when the app does not hold them.
  static Future<List<List<int>>?> of(int? read, int s) async {
    if (read == null || !kTimedInside.contains(read) || s < 1 || s > 114) return null;
    var all = _in[read];
    if (all == null) {
      try {
        final d = await rootBundle.load('assets/timing/$read.bin');
        all = unpack(d.buffer.asUint8List(d.offsetInBytes, d.lengthInBytes));
      } catch (_) {
        return null;
      }
      // a few reciters at a time are enough to keep at hand
      if (_in.length > 5) _in.remove(_in.keys.first);
      _in[read] = all;
    }
    final t = all[s - 1];
    return t.isEmpty ? null : t;
  }

  static List<List<List<int>>> unpack(Uint8List u) {
    if (u.length < 3 || u[0] != 65 || u[1] != 84 || u[2] != 49) throw const FormatException('times');
    var p = 3;
    int v() {
      var n = 0, shift = 0, b = 0;
      do {
        b = u[p++];
        n |= (b & 127) << shift;
        shift += 7;
      } while (b > 127);
      return n;
    }

    int z() {
      final n = v();
      return n.isEven ? n ~/ 2 : -(n + 1) ~/ 2;
    }

    final out = <List<List<int>>>[];
    for (var s = 0; s < 114; s++) {
      final n = v(), t = <List<int>>[];
      if (n > 0) {
        if (v() == 1) {
          var a = v(), at = v();
          for (var i = 0; i < n; i++) {
            final e = at + v();
            t.add([a++, at * 10, e * 10]);
            at = e;
          }
        } else {
          var a = 0, e = 0;
          for (var i = 0; i < n; i++) {
            a += z();
            final b = e + z();
            e = b + z();
            t.add([a, b * 10, e * 10]);
          }
        }
      }
      out.add(t);
    }
    return out;
  }
}
