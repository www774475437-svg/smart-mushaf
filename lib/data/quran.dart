import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'surah_names.dart';

dynamic decodeJson(String s) => jsonDecode(s);

/// Removes tashkeel and unifies letter shapes so that searching and
/// comparing recitation is forgiving.
final Map<String, String> _normKept = {};

/// [normalizeAr] for the app's own fixed texts (names, titles, adhkar), which every letter typed in the search asks
/// for again: each is worked out once and kept. Not for what the reader types.
String normKept(String s) => _normKept[s] ??= normalizeAr(s);

String normalizeAr(String s) {
  final b = StringBuffer();
  for (final r in s.runes) {
    if ((r >= 0x064B && r <= 0x065F) || r == 0x0670 || (r >= 0x06D6 && r <= 0x06ED) || r == 0x0640) {
      continue;
    }
    var c = r;
    if (c == 0x0623 || c == 0x0625 || c == 0x0622 || c == 0x0671) {
      c = 0x0627;
    } else if (c == 0x0649 || c == 0x0626) {
      c = 0x064A;
    } else if (c == 0x0629) {
      c = 0x0647;
    } else if (c == 0x0624) {
      c = 0x0648;
    }
    b.writeCharCode(c);
  }
  return b.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// The letters of [s] made one as [normalizeAr] makes them, each with its place in [s].
(String, List<int>) _letters(String s) {
  final b = StringBuffer();
  final at = <int>[];
  var i = 0;
  for (final r in s.runes) {
    final w = r > 0xFFFF ? 2 : 1;
    final n = String.fromCharCode(r) == ' ' ? ' ' : normalizeAr(String.fromCharCode(r));
    for (var k = 0; k < n.length; k++) {
      at.add(i);
    }
    b.write(n);
    i += w;
  }
  return (b.toString(), at);
}

/// Where [query] stands in [text], whatever the marks on either: from where to where, in [text]'s own letters.
List<(int, int)> placesOf(String text, String query) {
  final q = normalizeAr(query);
  if (q.isEmpty) return const [];
  final (n, at) = _letters(text);
  final out = <(int, int)>[];
  var from = 0;
  while (true) {
    final i = n.indexOf(q, from);
    if (i < 0) break;
    final last = i + q.length;
    // with the marks that stand on its last letter
    out.add((at[i], last < at.length ? at[last] : text.length));
    from = last;
  }
  return out;
}

/// The words of [text] about the place where [query] stands in it: cut at spaces, with dots where it was cut.
String wordsAbout(String text, String query, {int before = 60, int after = 130}) {
  final t = text.replaceAll('\n', ' ').trim();
  final p = placesOf(t, query);
  if (p.isEmpty) return t.length <= before + after ? t : '${t.substring(0, _space(t, before + after))}…';
  var a = p.first.$1 - before, b = p.first.$2 + after;
  a = a <= 0 ? 0 : _space(t, a) + 1;
  b = b >= t.length ? t.length : _space(t, b);
  return '${a > 0 ? '…' : ''}${t.substring(a, b)}${b < t.length ? '…' : ''}';
}

int _space(String t, int at) {
  final i = t.lastIndexOf(' ', at);
  return i <= 0 ? at : i;
}

/// Removes tashkeel only (for copying text without diacritics).
String stripTashkeel(String s) {
  final b = StringBuffer();
  for (final r in s.runes) {
    if ((r >= 0x064B && r <= 0x065F) || r == 0x0670 || (r >= 0x06D6 && r <= 0x06ED) || r == 0x0640) {
      continue;
    }
    b.writeCharCode(r == 0x0671 ? 0x0627 : r);
  }
  return b.toString();
}

class Ayah {
  final int g, s, a, juz, hq;

  /// The page the ayah begins on, in the print of the mushaf shown now.
  int page;
  final bool sajda;
  String text;
  Ayah(this.g, this.s, this.a, this.page, this.juz, this.hq, this.sajda, this.text);
  int get hizb => ((hq - 1) ~/ 4) + 1;
  String get ref => 'سورة ${surahName(s)}: $a';
}

class QuranData {
  QuranData._();
  static final QuranData I = QuranData._();

  final List<Ayah> ayahs = [];
  List<String> clean = [];
  List<String>? _norm;
  List<String>? _translation;
  final List<List<int>> pageAyahs = List.generate(605, (_) => <int>[]);
  final List<int> surahStart = List.filled(115, 0);
  final List<int> surahCount = List.filled(115, 0);
  final List<bool> surahMeccan = List.filled(115, true);
  final List<int> juzStartG = List.filled(31, -1);
  bool loaded = false;
  Map<int, List<int>> similar = {};

  /// The look-alike ayahs that trouble those who memorize, gathered by hand (Waqar144/Quran_Mutashabihat_Data, CC0,
  /// built on the work of Qari Idrees Al Asim). They also stand first in [similar].
  Map<int, List<int>> hard = {};
  Map<int, String> asbab = {};

  Future<void> load() async {
    if (loaded) return;
    final raw = await rootBundle.loadString('assets/data/quran.json');
    final m = (await compute(decodeJson, raw)) as Map<String, dynamic>;
    final a = m['a'] as List;
    final c = m['c'] as List;
    final t = m['t'] as List;
    for (var i = 0; i < a.length; i++) {
      final r = a[i] as List;
      final ay = Ayah(i, r[0] as int, r[1] as int, r[2] as int, r[3] as int, r[4] as int, (r[5] as int) == 1,
          r[6] as String);
      ayahs.add(ay);
      if (ay.page >= 1 && ay.page <= 604) pageAyahs[ay.page].add(i);
      if (ay.a == 1) surahStart[ay.s] = i;
      surahCount[ay.s] = ay.a;
      if (ay.juz >= 1 && ay.juz <= 30 && juzStartG[ay.juz] == -1) juzStartG[ay.juz] = i;
    }
    clean = List<String>.from(c);
    for (var i = 0; i < t.length && i < 114; i++) {
      surahMeccan[i + 1] = t[i] == 'Meccan';
    }
    try {
      final sm = (await compute(decodeJson, await rootBundle.loadString('assets/data/similar.json'))) as Map<String, dynamic>;
      similar = sm.map((k, v) => MapEntry(int.parse(k), List<int>.from(v as List)));
    } catch (_) {}
    try {
      final hm = jsonDecode(await rootBundle.loadString('assets/hifz/mutashabih.json')) as Map<String, dynamic>;
      final both = <int, Set<int>>{};
      hm.forEach((k, v) {
        final g = int.parse(k);
        for (final x in (v as List).cast<int>()) {
          if (g < 0 || x < 0 || g >= ayahs.length || x >= ayahs.length || x == g) continue;
          (both[g] ??= {}).add(x);
          (both[x] ??= {}).add(g);
        }
      });
      hard = {for (final e in both.entries) e.key: e.value.toList()};
      for (final e in hard.entries) {
        similar[e.key] = [...e.value, for (final x in similar[e.key] ?? const <int>[]) if (!e.value.contains(x)) x];
      }
    } catch (_) {}
    try {
      final ab = jsonDecode(await rootBundle.loadString('assets/data/asbab.json')) as Map<String, dynamic>;
      asbab = ab.map((k, v) => MapEntry(int.parse(k), honorWords(v as String)));
    } catch (_) {}
    loaded = true;
  }

  List<String> get norm => _norm ??= clean.map(normalizeAr).toList();

  Future<List<String>> translation() async {
    if (_translation != null) return _translation!;
    final raw = await rootBundle.loadString('assets/data/en.json');
    _translation = List<String>.from((await compute(decodeJson, raw)) as List);
    return _translation!;
  }

  Ayah at(int s, int a) => ayahs[surahStart[s] + a - 1];
  int gOf(int s, int a) => surahStart[s] + a - 1;
  int surahEndG(int s) => surahStart[s] + surahCount[s] - 1;
  int surahPage(int s) => ayahs[surahStart[s]].page;
  int surahOfPage(int p) => pageAyahs[p].isEmpty ? 1 : ayahs[pageAyahs[p].first].s;
  int juzOfPage(int p) => pageAyahs[p].isEmpty ? 1 : ayahs[pageAyahs[p].first].juz;
  int hizbOfPage(int p) => pageAyahs[p].isEmpty ? 1 : ayahs[pageAyahs[p].first].hizb;
  int juzPage(int j) => ayahs[juzStartG[j]].page;

  /// Words of the ayah without tashkeel, for comparing a recitation.
  List<String> cleanWords(int g) =>
      normalizeAr(clean[g]).split(' ').where((w) => w.isNotEmpty).toList();

  /// Forgiving search for spoken words: ranks ayahs by how many of the words they hold.
  List<int> looseSearch(String query, {int limit = 40}) {
    final ws = normalizeAr(query).split(' ').where((w) => w.length > 1).toSet().toList();
    if (ws.isEmpty) return [];
    final need = ws.length <= 2 ? ws.length : (ws.length * 0.6).ceil();
    final n = norm;
    final hits = <List<int>>[];
    for (var i = 0; i < n.length; i++) {
      final line = ' ${n[i]} ';
      var c = 0;
      for (final w in ws) {
        if (line.contains(' $w ')) c++;
      }
      if (c >= need) hits.add([i, c]);
    }
    hits.sort((a, b) => b[1] != a[1] ? b[1].compareTo(a[1]) : a[0].compareTo(b[0]));
    return [for (final h in hits.take(limit)) h[0]];
  }

  List<int> search(String query, {int limit = 400}) {
    final q = normalizeAr(query);
    if (q.isEmpty) return [];
    final out = <int>[];
    final n = norm;
    for (var i = 0; i < n.length; i++) {
      if (n[i].contains(q)) {
        out.add(i);
        if (out.length >= limit) break;
      }
    }
    return out;
  }
}

/// The marks of respect that the newer Unicode writes as one letter each (﵀ ﵁ ﷿ and their sisters):
/// neither the app's letters nor the phone's have them, so each showed as a boxed question mark in the
/// books. Each is written out here in the words it stands for.
const Map<int, String> _honor = {
  0xFD40: 'رَحِمَهُ الله',
  0xFD41: 'رضي الله عنه',
  0xFD42: 'رضي الله عنها',
  0xFD43: 'رضي الله عنهم',
  0xFD44: 'رضي الله عنهما',
  0xFD45: 'رضي الله عنهن',
  0xFD46: 'صلى الله عليه وآله',
  0xFD47: 'عليه السلام',
  0xFD48: 'عليهم السلام',
  0xFD49: 'عليهما السلام',
  0xFD4A: 'عليه الصلاة والسلام',
  0xFD4B: 'قدّس سرّه',
  0xFD4C: 'صلى الله عليه وآله وسلم',
  0xFD4D: 'عليها السلام',
  0xFD4E: 'تبارك وتعالى',
  0xFD4F: 'رحمهم الله',
  0xFDFE: 'سبحانه وتعالى',
  0xFDFF: 'عز وجل',
};
final RegExp _honorRe = RegExp('[\uFD40-\uFD4F\uFDFE\uFDFF]');

String honorWords(String s) {
  if (!s.contains(_honorRe)) return s;
  bool letter(int c) => (c >= 0x0621 && c <= 0x0652) || (c >= 0xFD40 && c <= 0xFD4F) || c == 0xFDFE || c == 0xFDFF;
  return s.replaceAllMapped(_honorRe, (m) {
    final w = _honor[m[0]!.codeUnitAt(0)];
    if (w == null) return m[0]!;
    final before = m.start > 0 ? s.codeUnitAt(m.start - 1) : 0x20;
    final after = m.end < s.length ? s.codeUnitAt(m.end) : 0x20;
    return '${letter(before) ? ' ' : ''}$w${letter(after) ? ' ' : ''}';
  });
}
