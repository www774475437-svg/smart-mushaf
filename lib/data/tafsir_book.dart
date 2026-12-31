import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'quran.dart';
import 'surah_names.dart';
import 'tafsir.dart';

/// A tafsir laid out as a book: its pages, one after another, each ayah written and then what the book says of it.
///
/// The tafsirs of the app are kept ayah by ayah and not by the pages of a print, so the pages here are the app's own:
/// each holds about what a phone's page shows, and is known by its surah and its ayah, never by a printed number.
class TafsirBook {
  /// Of every page: its paragraphs, each with what it is (0 the book's words, 1 the name of a surah, 2 an ayah).
  final List<List<(String, int)>> leaves;

  /// The first and the last ayah a page speaks of (their place in the whole Quran, from 0).
  final List<int> from, to;
  const TafsirBook(this.leaves, this.from, this.to);

  /// The page on which the words about the ayah [g] begin.
  int leafOf(int g) {
    var a = 0, b = from.length - 1;
    // the last page whose own first ayah is not after [g] …
    while (a < b) {
      final m = (a + b + 1) ~/ 2;
      if (from[m] <= g) {
        a = m;
      } else {
        b = m - 1;
      }
    }
    // … and back to where that ayah begins, when its words run over several pages
    while (a > 0 && from[a] == g && to[a - 1] >= g) {
      a--;
    }
    return a;
  }

  static final Map<String, TafsirBook> _made = {};

  /// The book of [t], or null when its text is not on the phone and could not be brought.
  static Future<TafsirBook?> of(TafsirSource t) async {
    final has = _made[t.id];
    if (has != null) return has;
    final svc = TafsirService.I;
    var full = await svc.fullList(t);
    if (full == null && !t.remote && !kIsWeb) full = await svc.bring(t).timeout(const Duration(seconds: 60), onTimeout: () => null);
    final q = QuranData.I;
    if (full == null || full.length < q.ayahs.length) return null;
    final b = await compute(layTafsir, (
      full,
      [for (final a in q.ayahs) (a.s, a.a, a.text)],
      [for (var s = 1; s <= 114; s++) surahName(s)],
    ));
    if (_made.length > 1) _made.clear();
    return _made[t.id] = b;
  }
}

/// How many letters a page takes, and what a new paragraph costs of them. Fixed: what the reader kept of a book (his
/// colours, his marks) is kept by the number of the page, so the same book must always fall into the same pages.
const int _room = 640, _breath = 36, _over = 110;

/// The marks over and under the letters take no width: a page is measured by its letters alone, so a book written with
/// all its vowels is laid as full as one without them.
bool _mark(int c) => (c >= 0x064B && c <= 0x065F) || c == 0x0670 || (c >= 0x06D6 && c <= 0x06ED && c != 0x06DD && c != 0x06DE);

/// Lays the words of a tafsir into pages. No word is left out, added or moved.
TafsirBook layTafsir((List<String>, List<(int, int, String)>, List<String>) job) {
  final (full, ayahs, names) = job;
  final leaves = <List<(String, int)>>[];
  final from = <int>[], to = <int>[];
  var cur = <(String, int)>[];
  var left = _room, first = 0, last = 0;
  void close() {
    if (cur.isEmpty) return;
    leaves.add(cur);
    from.add(first);
    to.add(last);
    cur = [];
    left = _room;
  }

  double weigh(int kind) => kind == 2 ? 1.18 : 1.0;
  int cost(String s, int kind) {
    var n = 0;
    for (var i = 0; i < s.length; i++) {
      if (!_mark(s.codeUnitAt(i))) n++;
    }
    return (n * weigh(kind)).round() + _breath;
  }

  // where in [s] its [n]-th letter ends
  int reach(String s, int n) {
    var k = 0;
    for (var i = 0; i < s.length; i++) {
      if (!_mark(s.codeUnitAt(i)) && ++k > n) return i;
    }
    return s.length;
  }

  void put(int g, String text, int kind) {
    var s = text;
    while (s.isNotEmpty) {
      if (cur.isEmpty) first = g;
      // a paragraph that passes the page's room by a line or two ends on it whole: its last words are not carried
      // alone to the next page (a page was seen cut in the middle of a sentence with half of it empty, 2026-12-31)
      if (cost(s, kind) <= left + (cur.isEmpty ? 0 : _over) || (cur.isEmpty && s.length < 40)) {
        cur.add((s, kind));
        last = g;
        left -= cost(s, kind);
        return;
      }
      // too long for what is left: broken after a full stop if one is near, else after a word
      final fits = ((left - _breath) / weigh(kind)).floor();
      if (fits < 110 && cur.isNotEmpty) {
        close();
        continue;
      }
      final cap = math.min(reach(s, math.max(fits, 60)), s.length - 1);
      var at = -1;
      for (var i = cap; i > cap * 0.72; i--) {
        final c = s[i - 1];
        if ((c == '.' || c == '؟' || c == '!' || c == '؛') && s[i] == ' ') {
          at = i;
          break;
        }
      }
      // no full stop near: after a comma, so that the page still ends where the reader takes a breath
      if (at < 0) {
        for (var i = cap; i > cap * 0.78; i--) {
          final c = s[i - 1];
          if ((c == '،' || c == ',' || c == ':') && s[i] == ' ') {
            at = i;
            break;
          }
        }
      }
      if (at < 0) at = s.lastIndexOf(' ', cap);
      if (at <= 0) at = cap;
      final head = s.substring(0, at).trimRight();
      if (head.isNotEmpty) {
        cur.add((head, kind));
        last = g;
      }
      close();
      s = s.substring(at).trimLeft();
    }
  }

  bool told(int g) => full[g].trim().isNotEmpty && full[g] != kGroupedNote;
  for (var g = 0; g < ayahs.length;) {
    final (s, a, _) = ayahs[g];
    if (a == 1) {
      close();
      first = last = g;
      cur.add(('سورة ${names[s - 1]}', 1));
      left -= 90;
    }
    // the ayahs a tafsir explains together stand together, and its words once after them (the same words are kept
    // again for each of those ayahs)
    var e = g + 1;
    while (e < ayahs.length && ayahs[e].$1 == s && (!told(e) || (full[e] == full[g] && full[g].length > 60))) {
      e++;
    }
    final verse = [for (var k = g; k < e; k++) '${ayahs[k].$3} ﴿${ayahs[k].$2}﴾'].join(' ');
    // an ayah is not left at the foot of a page with its explanation on the next
    if (cur.length > (cur.isNotEmpty && cur.first.$2 == 1 ? 1 : 0) && left < math.min(_room * 0.7, cost(verse, 2) + 110)) close();
    put(g, verse, 2);
    if (told(g)) {
      for (final p in full[g].split(RegExp(r'\n+'))) {
        final t = p.trim();
        if (t.isNotEmpty) put(g, t, 0);
      }
    }
    if (last < e - 1) last = e - 1;
    if (to.isNotEmpty && cur.isEmpty) to[to.length - 1] = e - 1;
    g = e;
  }
  close();
  return TafsirBook(leaves, from, to);
}
