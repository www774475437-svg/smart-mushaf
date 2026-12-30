import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show FontLoader;
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'dart:typed_data';

class Riwaya {
  final String id, name;
  final String? edition;
  const Riwaya(this.id, this.name, this.edition);
}

const List<Riwaya> kRiwayat = [
  Riwaya('hafs', 'حفص عن عاصم', null),
  Riwaya('warsh', 'ورش عن نافع', 'ara-quranwarsh'),
  Riwaya('qaloon', 'قالون عن نافع', 'ara-quranqaloon'),
  Riwaya('shouba', 'شعبة عن عاصم', 'ara-quranshouba'),
  Riwaya('doori', 'الدوري عن أبي عمرو', 'ara-qurandoori'),
  Riwaya('soosi', 'السوسي عن أبي عمرو', 'ara-quransoosi'),
  Riwaya('bazzi', 'البزي عن ابن كثير', 'ara-quranbazzi'),
  Riwaya('qumbul', 'قنبل عن ابن كثير', 'ara-quranqumbul'),
];

Riwaya riwayaById(String id) => kRiwayat.firstWhere((r) => r.id == id, orElse: () => kRiwayat.first);

/// One line of a page of a reading other than حفص: a surah's header, the basmala, words, or nothing.
class RLine {
  final String kind; // 's', 'b', 'w', ''
  final int surah;

  /// (the ayah's place in [RiwayaBook.ayahs], the word, whether it is the ayah's number, and the
  /// ayah the word belongs to in the app's own counting, that of حفص)
  final List<(int, String, bool, int)> words;
  const RLine(this.kind, {this.surah = 0, this.words = const []});
}

/// A reading printed by مجمع الملك فهد: its 604 pages of 15 lines, its ayahs, and its own font.
class RiwayaBook {
  final String id, basmala, family;
  final List<List<RLine>> pages;

  /// [surah, ayah, juz] of each ayah, in order.
  final List<List<int>> ayahs;

  /// The page each ayah begins on.
  final List<int> pageOf;
  const RiwayaBook(this.id, this.basmala, this.family, this.pages, this.ayahs, this.pageOf);

  /// The page of [surah]:[ayah] in this reading (its counting of ayahs may differ a little from حفص).
  int pageAt(int surah, int ayah) {
    var best = 1;
    for (var k = 0; k < ayahs.length; k++) {
      final x = ayahs[k];
      if (x[0] < surah || (x[0] == surah && x[1] <= ayah)) {
        best = pageOf[k];
      } else {
        break;
      }
    }
    return best;
  }
}

RiwayaBook? parseRiwayaBook(List<Object> args) {
  final id = args[0] as String;
  final bytes = args[1] as Uint8List;
  final m = jsonDecode(utf8.decode(gzip.decode(bytes))) as Map<String, dynamic>;
  final ayahs = [for (final a in (m['a'] as List)) [for (final v in (a as List)) (v as num).toInt()]];
  final pageOf = List<int>.filled(ayahs.length, 0);
  final pages = <List<RLine>>[];
  // every word is tied to its ayah in the app's own counting by a short file beside the pages:
  // [g, n, g, n, ...], each ayah and how many words (and numbers) of the reading belong to it, in order
  final runs = [for (final v in (jsonDecode(utf8.decode(gzip.decode(args[2] as Uint8List))) as List)) (v as num).toInt()];
  var p = 0;
  var g = 0, ri = 0, left = 0;
  for (final pg in (m['p'] as List)) {
    p++;
    final lines = <RLine>[];
    for (final l in (pg as List)) {
      if (l == null) {
        lines.add(const RLine(''));
        continue;
      }
      final ll = l as List;
      final k = ll[0] as String;
      if (k == 's') {
        lines.add(RLine('s', surah: (ll[1] as num).toInt()));
      } else if (k == 'b') {
        lines.add(const RLine('b'));
      } else {
        final ws = <(int, String, bool, int)>[];
        for (final w in (ll[1] as List)) {
          final wl = w as List;
          final i = (wl[0] as num).toInt();
          if (pageOf[i] == 0) pageOf[i] = p;
          while (left == 0) {
            if (ri + 1 >= runs.length) return null;
            g = runs[ri];
            left = runs[ri + 1];
            ri += 2;
          }
          left--;
          ws.add((i, wl[1] as String, (wl[2] as num) == 1, g));
        }
        lines.add(RLine('w', words: ws));
      }
    }
    pages.add(lines);
  }
  if (pages.length != 604 || left != 0 || ri != runs.length) return null;
  return RiwayaBook(id, m['b'] as String? ?? '', 'RW_$id', pages, ayahs, pageOf);
}

/// The readings other than حفص, as مجمع الملك فهد printed each: every page as it is in its print,
/// in its own font of the Complex (from qurancomplex.gov.sa/techquran/dev), brought once and kept.
class RiwayaService {
  RiwayaService._();
  static final RiwayaService I = RiwayaService._();
  static const _base = 'https://www774475437-svg.github.io/smart-mushaf/riwaya/v1/';

  /// What a reading is made of: its pages, its font, and the tie of its words to the app's ayahs.
  static const _files = ['json.gz', 'ttf', 'g.gz'];
  final Map<String, RiwayaBook> _books = {};
  final Map<String, Map<int, List<String>>> _cache = {};
  final Set<String> _fonts = {};

  Future<Directory> _dir() async {
    if (kIsWeb) throw UnsupportedError('web');
    final d = Directory('${(await getApplicationDocumentsDirectory()).path}/riwaya_v1');
    await d.create(recursive: true);
    return d;
  }

  /// Its files are leaving the phone: what was read of them is let go, and it is brought anew when asked for.
  void forget(String id) {
    _books.remove(id);
    _cache.remove(id);
  }

  Future<bool> isDownloaded(String id) async {
    if (id == 'hafs' || _books.containsKey(id)) return true;
    try {
      final d = await _dir();
      for (final x in _files) {
        if (!await File('${d.path}/$id.$x').exists()) return false;
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Brings what is not yet on the phone of a reading: its pages and its font. Nothing is opened
  /// until both are whole, so the reading is entered ready.
  Future<void> download(Riwaya r, {void Function(double done)? onProgress}) async {
    if (r.id == 'hafs') return;
    final d = await _dir();
    var k = 0;
    for (final x in _files) {
      final keep = File('${d.path}/${r.id}.$x');
      if (!(await keep.exists() && await keep.length() > 1000)) {
        final res = await http.get(Uri.parse('$_base${r.id}.$x')).timeout(const Duration(minutes: 2));
        if (res.statusCode != 200 || res.bodyBytes.length < 1000) throw Exception('http ${res.statusCode}');
        final f = File('${keep.path}.part');
        await f.writeAsBytes(res.bodyBytes, flush: true);
        await f.rename(keep.path);
      }
      k++;
      onProgress?.call(k / _files.length);
    }
  }

  /// The pages of a reading brought before, with its font made ready.
  Future<RiwayaBook> book(String id) async {
    final have = _books[id];
    if (have != null) return have;
    final d = await _dir();
    final raw = await File('${d.path}/$id.json.gz').readAsBytes();
    final tie = await File('${d.path}/$id.g.gz').readAsBytes();
    final b = await compute(parseRiwayaBook, <Object>[id, raw, tie]);
    if (b == null) throw Exception('bad book');
    if (_fonts.add(b.family)) {
      final font = await File('${d.path}/$id.ttf').readAsBytes();
      final loader = FontLoader(b.family)..addFont(Future.value(ByteData.sublistView(font)));
      await loader.load();
    }
    return _books[id] = b;
  }

  /// The ayahs of each surah as text, in the reading's own spelling.
  Future<Map<int, List<String>>> load(String id) async {
    if (_cache.containsKey(id)) return _cache[id]!;
    final b = await book(id);
    final words = List<List<String>>.generate(b.ayahs.length, (_) => []);
    for (final pg in b.pages) {
      for (final l in pg) {
        for (final w in l.words) {
          if (!w.$3) words[w.$1].add(w.$2);
        }
      }
    }
    final out = <int, List<String>>{};
    for (var k = 0; k < b.ayahs.length; k++) {
      (out[b.ayahs[k][0]] ??= []).add(words[k].join(' '));
    }
    return _cache[id] = out;
  }
}
