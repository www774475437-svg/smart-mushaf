import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../data/reciters.dart';

/// When each word of an ayah is said, for the reciters «القرآن كروما» has timed word by word.
/// The times are the ones the Chroma site serves (chromaquran.com/timings): measured from the
/// recordings themselves, or from quran-align (CC BY 4.0). They are kept on the device once brought.
class WordTiming {
  WordTiming._();
  static final WordTiming I = WordTiming._();

  static const _base = 'https://chromaquran.com/timings/';

  /// Reciters measured from MP3Quran's whole-surah recordings: its reading number → the file.
  /// ay: the same reciter's ayah-by-ayah files were measured too (their times fit those files).
  static const Map<int, String> _byRead = {
    102: 'mq102', 92: 'Yasser_Ad-Dussary_128kbps', 81: 'mq81', 137: 'mq137', 20: 'mq20', 76: 'mq76', 243: 'mq243',
    86: 'mq86', 109: 'mq109', 30: 'mq30', 62: 'mq62', 5: 'mq5', 21: 'mq21', 46: 'mq46', 60: 'mq60', 12: 'mq12',
    107: 'mq107', 152: 'mq152', 231: 'mq231', 10906: 'mq10906', 273: 'mq273', 74: 'mq74',
  };
  static const Set<String> _ayahFiles = {'Yasser_Ad-Dussary_128kbps'};

  /// Ayah-by-ayah reciters (everyayah folders) timed by quran-align, one file per surah.
  static const Set<String> _alignFolders = {
    'Alafasy_128kbps', 'Abdurrahmaan_As-Sudais_192kbps', 'Saood_ash-Shuraym_128kbps', 'Abu_Bakr_Ash-Shaatree_128kbps',
    'Hani_Rifai_192kbps', 'Minshawy_Murattal_128kbps', 'Mohammad_al_Tablaway_128kbps', 'Abdul_Basit_Mujawwad_128kbps',
    'Abdul_Basit_Murattal_192kbps', 'Husary_128kbps',
  };

  /// The reciters Chroma has timed, as its own list says (chromaquran.com/timings/list.json): read at
  /// start, kept on the phone, and brought again each day, so a reciter timed in Chroma later shows here
  /// by itself, with the very same file — nothing is copied twice.
  final Map<int, String> _live = {};
  bool _listAsked = false;

  Future<void> init() async {
    if (_listAsked) return;
    _listAsked = true;
    try {
      final dir = Directory('${(await getApplicationDocumentsDirectory()).path}/wordtiming');
      await dir.create(recursive: true);
      final f = File('${dir.path}/list.json');
      void take(String body) {
        final m = jsonDecode(body) as Map<String, dynamic>;
        m.forEach((k, v) {
          final id = int.tryParse(k);
          if (id != null && v is String && v.isNotEmpty) _live[id] = v;
        });
      }

      var fresh = false;
      if (await f.exists()) {
        try {
          take(await f.readAsString());
          fresh = DateTime.now().difference(await f.lastModified()).inHours < 20;
        } catch (_) {}
      }
      if (!fresh) {
        final res = await http.get(Uri.parse('${_base}list.json')).timeout(const Duration(seconds: 20));
        if (res.statusCode == 200) {
          final body = utf8.decode(res.bodyBytes);
          take(body);
          await f.writeAsString(body, flush: true);
        }
      }
    } catch (_) {}
  }

  /// The reading number the Chroma site gives a recitation of its own (الشيخ يحيى الحجوري: 90001).
  static int? _ownRead(Reciter r) => r.id == 'st:hajuri' ? 90001 : null;

  /// For a reciter, where its word times come from; null when it has none.
  String? sourceOf(Reciter r) {
    final own = _ownRead(r);
    if (own != null) return _live[own] ?? 'mq$own';
    if (r.timed && r.readId != null) return _live[r.readId] ?? _byRead[r.readId];
    if (r.perAyah && r.id.startsWith('ea:')) {
      final f = r.id.substring(3);
      if (_alignFolders.contains(f)) return 'align:$f';
      if (_ayahFiles.contains(f)) return f;
    }
    return null;
  }

  bool has(Reciter r) => sourceOf(r) != null;

  // what is in memory: "source|surah" → ayah → (words [start,end] in ms, repeats [word,start,end])
  final Map<String, Map<int, _Ayah>> _cache = {};
  final Map<String, Future<void>> _loading = {};
  final Set<String> _failed = {};

  /// The word (counted from 0) the reciter is saying at [ms] of the file being played, or null;
  /// -1 when he has not begun the ayah's words yet (the isti'adha, a silence): no word is lit then.
  /// [whole]: the file is the whole surah (a continuous recitation); otherwise it is this ayah alone.
  int? wordAt(Reciter r, int surah, int ayah, int ms, {required bool whole}) {
    final src = sourceOf(r);
    if (src == null) return null;
    final key = '$src|$surah';
    final d = _cache[key];
    if (d == null) {
      _bring(src, surah);
      return null;
    }
    final a = d[ayah];
    if (a == null) return null;
    int t;
    if (whole) {
      if (a.absolute) {
        t = ms;
      } else if (a.offset != null) {
        t = ms - a.offset!;
      } else {
        return null;
      }
    } else {
      // an ayah's own file: times that belong to the whole recording do not fit it
      if (a.absolute) return null;
      t = ms;
    }
    // «أعوذ بالله من الشيطان الرجيم» is no ayah: before the basmala truly begins nothing is lit.
    // Where the measuring took the isti'adha for a first run of the basmala, the true one is its last
    // beginning; and a recitation that opens with silence or the isti'adha lights nothing until its first word.
    if (a.words.isNotEmpty) {
      var t0 = a.words[0][0];
      if (surah == 1 && ayah == 1) {
        for (final rp in a.repeats) {
          if (rp[0] == 0 && rp[1] > t0) t0 = rp[1];
        }
      }
      if (t < t0) return -1;
    }
    for (final rp in a.repeats) {
      if (t >= rp[1] && t < rp[2]) return rp[0];
    }
    for (var i = 0; i < a.words.length; i++) {
      final w = a.words[i];
      if (t >= w[0] && t < w[1]) return i;
    }
    // a pause between two words (a breath, a stop): the light stays on the word just said, until the
    // next one begins — it never wanders back to an earlier word
    for (var i = a.words.length - 1; i >= 0; i--) {
      if (t >= a.words[i][0]) return i;
    }
    return null;
  }

  /// The word times of a surah brought to be heard with no network are brought to the phone with it.
  Future<void> keep(Reciter r, int surah) async {
    final src = sourceOf(r);
    if (src == null) return;
    final key = src.startsWith('align:') ? '$src|$surah' : src;
    if (_cache.containsKey('$src|$surah')) return;
    _bring(src, surah);
    await _loading[key];
  }

  void _bring(String src, int surah) {
    final align = src.startsWith('align:');
    final key = align ? '$src|$surah' : src;
    if (_failed.contains(key) || _loading.containsKey(key)) return;
    _loading[key] = () async {
      try {
        final dir = Directory('${(await getApplicationDocumentsDirectory()).path}/wordtiming');
        await dir.create(recursive: true);
        final name = align ? '${src.substring(6)}_$surah.json' : '$src.bin';
        final f = File('${dir.path}/$name');
        Uint8List? bytes;
        var old = true;
        if (await f.exists() && await f.length() > 2) {
          bytes = await f.readAsBytes();
          // Chroma's times are mended now and then: a copy older than three days is asked for again
          old = DateTime.now().difference(await f.lastModified()).inDays >= 3;
        }
        if (bytes == null || old) {
          final url = align ? '$_base${src.substring(6)}/$surah.json' : '$_base$src.bin';
          try {
            final res = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 30));
            if (res.statusCode == 200 && res.bodyBytes.length > 2) {
              bytes = res.bodyBytes;
              await f.writeAsBytes(bytes, flush: true);
            } else if (bytes == null) {
              throw Exception('http ${res.statusCode}');
            }
          } catch (e) {
            if (bytes == null) rethrow;
          }
        }
        if (align) {
          _cache['$src|$surah'] = _fromAlign(jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>);
        } else {
          final all = await compute(_unpack, bytes);
          for (var s = 0; s < all.length; s++) {
            _cache['$src|${s + 1}'] = all[s];
          }
        }
      } catch (_) {
        _failed.add(key);
        // tried again later, not at every tick
        Future.delayed(const Duration(minutes: 2), () => _failed.remove(key));
      } finally {
        _loading.remove(key);
      }
    }();
  }

  /// quran-align: per ayah, groups of [last word, start, end] in hundredths of a second; the words
  /// of one group share its time evenly.
  static Map<int, _Ayah> _fromAlign(Map<String, dynamic> j) {
    final out = <int, _Ayah>{};
    j.forEach((k, v) {
      final a = int.tryParse(k);
      if (a == null || v is! List) return;
      out[a] = _Ayah(_spread([for (final x in v) (x as num).toInt()]), const [], null, false);
    });
    return out;
  }

  static List<List<int>> _spread(List<int> flat) {
    final out = <List<int>>[];
    var ws = 0;
    for (var k = 0; k + 2 < flat.length; k += 3) {
      final we = flat[k], s = flat[k + 1] * 10, e = flat[k + 2] * 10;
      if (we <= ws || e < s) break;
      final c = we - ws;
      for (var j = 0; j < c; j++) {
        out.add([s + (e - s) * j ~/ c, s + (e - s) * (j + 1) ~/ c]);
      }
      ws = we;
    }
    return out;
  }
}

class _Ayah {
  /// [start, end] of each word, in ms.
  final List<List<int>> words;

  /// [word, start, end] where the reciter went back over a word.
  final List<List<int>> repeats;

  /// Where this ayah starts inside the whole-surah file (ms), when known.
  final int? offset;

  /// The times are already counted from the start of the whole-surah file.
  final bool absolute;
  const _Ayah(this.words, this.repeats, this.offset, this.absolute);
}

/// The packed file of a reciter ("QT1", numbers of varying length), the same reading as the Chroma site's.
List<Map<int, _Ayah>> _unpack(Uint8List u) {
  if (u.length < 3 || u[0] != 81 || u[1] != 84 || u[2] != 49) throw Exception('bad file');
  var p = 3;
  int n() {
    var v = 0, m = 1, b = 0;
    do {
      if (p >= u.length) throw Exception('short file');
      b = u[p++];
      v += (b & 127) * m;
      m *= 128;
    } while (b > 127);
    return v;
  }

  int z() {
    final v = n();
    return v.isOdd ? -(v + 1) ~/ 2 : v ~/ 2;
  }

  List<List<int>> ws() {
    final c = n();
    final o = <List<int>>[];
    var e = 0;
    for (var k = 1; k <= c; k++) {
      final s = e + z();
      e = s + n();
      o.add([s * 10, e * 10]);
    }
    return o;
  }

  List<List<int>> rs() {
    final c = n();
    final o = <List<int>>[];
    for (var k = 0; k < c; k++) {
      final w = n(), s = n();
      o.add([w - 1, s * 10, (s + n()) * 10]);
    }
    return o;
  }

  final out = <Map<int, _Ayah>>[];
  for (var s = 0; s < 114; s++) {
    final d = <int, _Ayah>{};
    final cnt = n();
    var pc = 0;
    for (var a = 1; a <= cnt; a++) {
      final f = n();
      final w = ws();
      var r = <List<int>>[];
      int? c;
      if (f & 1 != 0) r = rs();
      if (f & 2 != 0) {
        pc += z();
        c = pc * 10;
      }
      if (f & 4 != 0) {
        final xw = ws(), xr = rs();
        d[a] = _Ayah(xw, xr, null, true);
        continue;
      }
      d[a] = _Ayah(w, r, c, false);
    }
    out.add(d);
  }
  return out;
}
