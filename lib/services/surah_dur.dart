import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../data/reciters.dart';

/// How long each surah lasts in the voice of a reciter, shown on its picture as a video's length.
/// Known once the surah has played, or read from the head of its file on the net (the first few
/// thousand bytes say how the sound is packed and how many frames it has), then kept on the phone.
class SurahDur extends ChangeNotifier {
  SurahDur._();
  static final SurahDur I = SurahDur._();

  final Map<String, Map<int, int>> _secs = {};
  final Set<String> _asked = {};
  final List<(Reciter, int)> _wait = [];
  int _running = 0;
  SharedPreferences? _p;

  Future<SharedPreferences> get _prefs async => _p ??= await SharedPreferences.getInstance();

  Map<int, int> _of(String rid) => _secs.putIfAbsent(rid, () {
        final m = <int, int>{};
        _p?.getString('sd:$rid')?.let((s) {
          try {
            (jsonDecode(s) as Map).forEach((k, v) => m[int.parse(k as String)] = (v as num).toInt());
          } catch (_) {}
        });
        return m;
      });

  /// The length in seconds, or null while it is not known (asking for it in the background).
  int? of(Reciter r, int surah) {
    if (_p == null) {
      _prefs.then((_) {
        _secs.remove(r.id);
        notifyListeners();
      });
      return null;
    }
    final v = _of(r.id)[surah];
    if (v != null) return v;
    // one file for the whole surah: its head tells its length
    if (!r.perAyah && r.hasSurah(surah)) {
      final k = '${r.id}|$surah';
      if (_asked.add(k)) {
        _wait.add((r, surah));
        _pump();
      }
    }
    return null;
  }

  /// Kept when a surah has been heard, from the player's own reckoning.
  void record(Reciter r, int surah, Duration d) {
    final s = d.inSeconds;
    if (s < 3) return;
    final m = _of(r.id);
    if (m[surah] == s) return;
    m[surah] = s;
    _save(r.id);
    notifyListeners();
  }

  void _save(String rid) {
    final m = _of(rid);
    _prefs.then((p) => p.setString('sd:$rid', jsonEncode({for (final e in m.entries) '${e.key}': e.value})));
  }

  void _pump() {
    while (_running < 3 && _wait.isNotEmpty) {
      final (r, n) = _wait.removeLast();
      _running++;
      _probe(r.surahUrl(n)).then((s) {
        if (s != null) {
          _of(r.id)[n] = s;
          _save(r.id);
          notifyListeners();
        }
      }).whenComplete(() {
        _running--;
        _pump();
      });
    }
  }

  static Future<(Uint8List, int?)?> _range(String url, int from, int to) async {
    try {
      final res = await http.get(Uri.parse(url), headers: {'Range': 'bytes=$from-$to'}).timeout(const Duration(seconds: 15));
      if (res.statusCode != 206 && res.statusCode != 200) return null;
      int? total;
      final cr = res.headers['content-range'];
      if (cr != null && cr.contains('/')) total = int.tryParse(cr.split('/').last.trim());
      if (res.statusCode == 200) total = res.bodyBytes.length;
      return (res.bodyBytes, total);
    } catch (_) {
      return null;
    }
  }

  /// Reads the length of an mp3 from its head: the Xing/Info or VBRI frame count when it has one,
  /// else its size by its rate.
  static Future<int?> _probe(String url) async {
    final got = await _range(url, 0, 16383);
    if (got == null) return null;
    var (b, total) = got;
    var start = 0;
    if (b.length >= 10 && b[0] == 0x49 && b[1] == 0x44 && b[2] == 0x33) {
      start = 10 + ((b[6] & 0x7f) << 21 | (b[7] & 0x7f) << 14 | (b[8] & 0x7f) << 7 | (b[9] & 0x7f));
      if (b[5] & 0x10 != 0) start += 10;
      if (start + 4096 > b.length) {
        final more = await _range(url, start, start + 8191);
        if (more == null) return null;
        b = more.$1;
        total ??= more.$2;
        return _fromFrames(b, 0, total, start);
      }
    }
    return _fromFrames(b, start, total, 0);
  }

  static const _br1 = [0, 32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320];
  static const _br2 = [0, 8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160];

  static int? _fromFrames(Uint8List b, int i, int? total, int base) {
    // the first frame: eleven bits set
    while (i + 4 < b.length && !(b[i] == 0xFF && (b[i + 1] & 0xE0) == 0xE0)) {
      i++;
    }
    if (i + 4 >= b.length) return null;
    final ver = (b[i + 1] >> 3) & 3; // 3: MPEG1, 2: MPEG2, 0: MPEG2.5
    final layer = (b[i + 1] >> 1) & 3; // 1: layer III
    final bri = (b[i + 2] >> 4) & 15;
    final sri = (b[i + 2] >> 2) & 3;
    if (layer != 1 || bri == 0 || bri == 15 || sri == 3) return null;
    final mpeg1 = ver == 3;
    final kbps = (mpeg1 ? _br1 : _br2)[bri];
    final rate = [44100, 48000, 32000][sri] ~/ (mpeg1 ? 1 : (ver == 2 ? 2 : 4));
    final mono = ((b[i + 3] >> 6) & 3) == 3;
    final perFrame = mpeg1 ? 1152 : 576;
    // Xing / Info
    final side = mpeg1 ? (mono ? 17 : 32) : (mono ? 9 : 17);
    final x = i + 4 + side;
    if (x + 12 < b.length) {
      final tag = String.fromCharCodes(b.sublist(x, x + 4));
      if ((tag == 'Xing' || tag == 'Info') && (b[x + 7] & 1) != 0) {
        final frames = b[x + 8] << 24 | b[x + 9] << 16 | b[x + 10] << 8 | b[x + 11];
        if (frames > 0) return (frames * perFrame / rate).round();
      }
    }
    // VBRI
    final v = i + 36;
    if (v + 18 < b.length && String.fromCharCodes(b.sublist(v, v + 4)) == 'VBRI') {
      final frames = b[v + 14] << 24 | b[v + 15] << 16 | b[v + 16] << 8 | b[v + 17];
      if (frames > 0) return (frames * perFrame / rate).round();
    }
    if (total == null || kbps == 0) return null;
    final audio = total - (base + i);
    return (audio * 8 / (kbps * 1000)).round();
  }
}

/// A length as a video shows it: 4:07, 1:02:15.
String durLabel(int secs) {
  final h = secs ~/ 3600, m = (secs % 3600) ~/ 60, s = secs % 60;
  final ss = s.toString().padLeft(2, '0');
  return h > 0 ? '$h:${m.toString().padLeft(2, '0')}:$ss' : '$m:$ss';
}

extension _Let<T> on T {
  R let<R>(R Function(T) f) => f(this);
}
