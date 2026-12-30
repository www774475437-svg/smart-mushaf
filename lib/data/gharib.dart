import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'layout.dart';
import 'quran.dart';

/// What one book says about a word at its ayah.
class GharibRef {
  final String book, author, edition, title;
  final List<String> paragraphs;

  /// The paragraph that quotes the ayah (root dictionaries); 0 for the others.
  final int at;

  /// Where, inside that paragraph, the book quotes this very ayah (start == end: nowhere).
  final int start, end;
  const GharibRef(this.book, this.author, this.edition, this.title, this.paragraphs, this.at, this.start, this.end);
}

/// A word found by a search: its name, what is said of it, its ayah (or -1) and, from a dictionary, the whole entry.
class GharibHit {
  final String word, text;
  final int g;
  final GharibRef? ref;
  const GharibHit(this.word, this.text, this.g, this.ref);
}

dynamic _decode(Uint8List b) => jsonDecode(utf8.decode(GZipDecoder().decodeBytes(b)));

/// A word that the reader pressed and that has no meaning in the books:
/// the pages that show its ayah colour their explained words for a moment.
final ValueNotifier<int> gharibFlash = ValueNotifier<int>(-1);

/// Meanings of the uncommon words (غريب القرآن), taken only from printed books:
/// المفردات للراغب (تحقيق الداودي)، عمدة الحفاظ للسمين الحلبي، التبيان لابن الهائم.
class Gharib {
  Gharib._();
  static final Gharib I = Gharib._();
  List<dynamic> _books = const [], _entries = const [], _words = const [], _counts = const [];
  Future<void>? _f;
  bool ready = false;

  Future<void> load() => _f ??= _load();

  Future<void> _load() async {
    try {
      final d = await rootBundle.load('assets/gharib/gharib.json.gz');
      final m = await compute(_decode, d.buffer.asUint8List(d.offsetInBytes, d.lengthInBytes)) as Map<String, dynamic>;
      _books = m['books'] as List;
      _entries = m['e'] as List;
      _words = m['w'] as List;
      _counts = m['n'] as List;
      ready = true;
    } catch (_) {}
  }

  int _before(int g, int page) {
    // words of the ayah printed on the pages before [page]
    final lay = MushafLayout.I;
    var n = 0;
    for (var p = QuranData.I.ayahs[g].page; p < page && p <= lay.pages.length; p++) {
      for (final l in lay.pages[p - 1]) {
        for (final x in l.words) {
          if (x.g == g && !x.end) n++;
        }
      }
    }
    return n;
  }

  bool _sameSplit(int g) {
    // the page layout and the books' word list must cut the ayah into the same words
    final lay = MushafLayout.I;
    final start = QuranData.I.ayahs[g].page;
    var n = 0;
    for (var p = start; p <= start + 2 && p <= lay.pages.length; p++) {
      for (final l in lay.pages[p - 1]) {
        for (final x in l.words) {
          if (x.g == g && !x.end) n++;
        }
      }
    }
    return g < _counts.length && n == _counts[g];
  }

  /// The place of every explained word of the page: 'line:index' keys.
  Set<String> pageKeys(int page) {
    final out = <String>{};
    if (!ready || !MushafLayout.I.ready) return out;
    final lines = MushafLayout.I.pages[page - 1];
    final pos = <int, int>{};
    final ok = <int, bool>{};
    for (var i = 0; i < lines.length; i++) {
      for (var k = 0; k < lines[i].words.length; k++) {
        final w = lines[i].words[k];
        if (w.end || w.g < 0 || w.g >= _words.length) continue;
        final idx = pos[w.g] ??= _before(w.g, page);
        pos[w.g] = idx + 1;
        if (!(ok[w.g] ??= _sameSplit(w.g))) continue;
        if ((_words[w.g] as Map).containsKey('$idx')) out.add('$i:$k');
      }
    }
    return out;
  }

  /// What the books say about this word of the page.
  List<GharibRef> refs(LWord w) {
    if (!ready || w.end || w.g < 0 || w.g >= _words.length || !_sameSplit(w.g)) return const [];
    final lay = MushafLayout.I;
    final start = QuranData.I.ayahs[w.g].page;
    var idx = -1, n = 0;
    for (var p = start; p <= start + 2 && p <= lay.pages.length && idx < 0; p++) {
      for (final l in lay.pages[p - 1]) {
        for (final x in l.words) {
          if (x.g != w.g || x.end) continue;
          if (identical(x, w)) idx = n;
          n++;
        }
      }
    }
    if (idx < 0) return const [];
    final l = (_words[w.g] as Map)['$idx'] as List?;
    if (l == null) return const [];
    final out = <GharibRef>[];
    for (final r in l) {
      final e = _entries[(r as List)[0] as int] as List;
      final b = _books[e[0] as int] as Map;
      out.add(GharibRef(b['name'] as String, b['author'] as String, b['ed'] as String, e[1] as String,
          (e[2] as String).split('\n'), r[1] as int, r.length > 3 ? r[2] as int : 0, r.length > 3 ? r[3] as int : 0));
    }
    out.sort((a, b) => _order(a.book).compareTo(_order(b.book)));
    return out;
  }

  /// What «التبيان في تفسير غريب القرآن» لابن الهائم (the shortest of the books, a line or two for a word) says
  /// of a word asked by its letters: the ayah it is in, the word as it is written there, and the book's words.
  /// [near] tells how near two words are (0: not the same). [g]: the ayah it was asked from comes first.
  ({int g, String word, String book, String author, String text})? short(List<String> asked, int Function(String, String) near, {int? g}) {
    if (!ready || asked.isEmpty) return null;
    final q = QuranData.I;
    var top = 0, tg = -1, ti = -1, te = -1;
    for (var x = 0; x < _words.length && x < q.ayahs.length; x++) {
      final m = _words[x] as Map;
      if (m.isEmpty) continue;
      final ws = q.ayahs[x].text.split(' ');
      if (ws.length != _counts[x]) continue;
      for (final k in m.keys) {
        final i = int.parse('$k');
        if (i >= ws.length) continue;
        var e = -1;
        for (final r in m[k] as List) {
          if ((_entries[(r as List)[0] as int] as List)[0] == 2) e = r[0] as int;
        }
        if (e < 0) continue;
        // the small alef of the mushaf's writing is a letter in the common one («غشٰوة»: «غشاوة»)
        final full = ws[i].replaceAll('\u0670', 'ا');
        var s = 0;
        for (final a in asked) {
          final n1 = near(ws[i], a), n2 = near(full, a);
          final n = n1 > n2 ? n1 : n2;
          if (n > s) s = n;
        }
        if (s == 0) continue;
        s *= 10;
        if (x == g) s += 15;
        if (s > top) {
          top = s;
          tg = x;
          ti = i;
          te = e;
        }
      }
    }
    if (te < 0) return null;
    final e = _entries[te] as List, b = _books[2] as Map;
    return (g: tg, word: q.ayahs[tg].text.split(' ')[ti], book: '${b['name']}', author: '${b['author']}', text: '${e[2]}'.trim());
  }

  // ---- searched by «البحث» ----

  /// The first ayah (and the word in it) of every entry of «التبيان», in the order of the mushaf.
  List<({int g, int word, int e})>? _places;
  List<({int g, int word, int e})> get _byAyah {
    final had = _places;
    if (had != null) return had;
    final out = <({int g, int word, int e})>[];
    final seen = <int>{};
    for (var g = 0; g < _words.length && g < QuranData.I.ayahs.length; g++) {
      final m = _words[g] as Map;
      if (m.isEmpty) continue;
      final ks = [for (final k in m.keys) int.parse('$k')]..sort();
      for (final k in ks) {
        for (final r in m['$k'] as List) {
          final e = (r as List)[0] as int;
          if ((_entries[e] as List)[0] == 2 && seen.add(e)) out.add((g: g, word: k, e: e));
        }
      }
    }
    return _places = out;
  }

  /// The words of the mushaf that «التبيان في تفسير غريب القرآن» explains, whose name or meaning holds what is
  /// searched; those whose name holds it come first.
  /// The entries' titles and opening lines in the plain spelling the search compares with. Made once, away from the
  /// screen's thread, when the search page opens; until then each is worked out as it is met.
  List<String> _plainT = const [], _plainX = const [];
  Future<void>? _easing;
  Future<void> easeSearch() => _easing ??= () async {
        await load();
        if (!ready || kIsWeb) return;
        final (t, x) = await compute(_plainAll, [for (final e in _entries) ((e as List)[0] as int, '${e[1]}', '${e[2]}')]);
        _plainT = t;
        _plainX = x;
      }();
  String _titleOf(int i, String t) => i < _plainT.length ? _plainT[i] : normalizeAr(t);

  List<GharibHit> findWords(String query, {int limit = 200}) {
    final n = normalizeAr(query);
    if (!ready || n.length < 2) return const [];
    final first = <GharibHit>[], then = <GharibHit>[];
    for (final p in _byAyah) {
      final e = _entries[p.e] as List;
      final title = '${e[1]}', text = '${e[2]}';
      final named = _titleOf(p.e, title).contains(n);
      if (!named && !(p.e < _plainX.length ? _plainX[p.e] : normalizeAr(text)).contains(n)) continue;
      (named ? first : then).add(GharibHit(title, text.replaceAll('\n', ' ').trim(), p.g, null));
      if (first.length >= limit) break;
    }
    return [...first, ...then].take(limit).toList();
  }

  /// The entries of the two dictionaries («المفردات» للراغب و«عمدة الحفاظ») whose root holds what is searched, then
  /// those that speak of it in their opening lines.
  List<GharibHit> findRoots(String query, {int limit = 120}) {
    final n = normalizeAr(query);
    if (!ready || n.length < 2) return const [];
    final bare = n.startsWith('ال') && n.length > 4 ? n.substring(2) : n;
    final first = <GharibHit>[], then = <GharibHit>[];
    for (var i = 0; i < _entries.length; i++) {
      final e = _entries[i] as List;
      final bk = e[0] as int;
      if (bk == 2) continue;
      final title = '${e[1]}', text = '${e[2]}';
      final t = _titleOf(i, title);
      final own = t == n || t == bare;
      final b = _books[bk] as Map;
      final ref = GharibRef('${b['name']}', '${b['author']}', '${b['ed']}', title, text.split('\n'), 0, 0, 0);
      if (own) {
        first.insert(0, GharibHit(title, text.replaceAll('\n', ' ').trim(), -1, ref));
      } else if (t.contains(bare) && bare.length > 2) {
        first.add(GharibHit(title, text.replaceAll('\n', ' ').trim(), -1, ref));
      } else if (then.length < limit && n.length > 2) {
        final head = text.length > 700 ? text.substring(0, 700) : text;
        if (head.contains(query.trim()) || (i < _plainX.length ? _plainX[i] : normalizeAr(head)).contains(n)) then.add(GharibHit(title, text.replaceAll('\n', ' ').trim(), -1, ref));
      }
    }
    return [...first, ...then].take(limit).toList();
  }

  int _order(String book) {
    for (var i = 0; i < _books.length; i++) {
      if ((_books[i] as Map)['name'] == book) return i;
    }
    return 99;
  }
}

/// Of every entry: its title, and its text (of the two dictionaries the opening lines alone), in the plain spelling.
(List<String>, List<String>) _plainAll(List<(int, String, String)> l) => (
      [for (final e in l) normalizeAr(e.$2)],
      [for (final e in l) normalizeAr(e.$1 != 2 && e.$3.length > 700 ? e.$3.substring(0, 700) : e.$3)],
    );
