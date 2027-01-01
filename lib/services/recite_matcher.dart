/// Follows a recitation against the words of the mushaf. Pure Dart (no Flutter), so the same
/// code that runs in the app is measured on real recitations by tool/eval_matcher.dart.

/// Removes tashkeel and unifies letter shapes (same as normalizeAr in data/quran.dart).
String normAr(String s) {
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

int _lev1(String a, String b) {
  if ((a.length - b.length).abs() > 1) return 9;
  final m = a.length, n = b.length;
  var prev = List<int>.generate(n + 1, (i) => i);
  for (var i = 1; i <= m; i++) {
    final cur = List<int>.filled(n + 1, 0);
    cur[0] = i;
    for (var j = 1; j <= n; j++) {
      final c = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
      var v = prev[j - 1] + c;
      if (prev[j] + 1 < v) v = prev[j] + 1;
      if (cur[j - 1] + 1 < v) v = cur[j - 1] + 1;
      cur[j] = v;
    }
    prev = cur;
  }
  return prev[n];
}

int _levFull(String a, String b) {
  var prev = List<int>.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final cur = List<int>.filled(b.length + 1, 0);
    cur[0] = i;
    for (var j = 1; j <= b.length; j++) {
      final c = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
      var v = prev[j - 1] + c;
      if (prev[j] + 1 < v) v = prev[j] + 1;
      if (cur[j - 1] + 1 < v) v = cur[j - 1] + 1;
      cur[j] = v;
    }
    prev = cur;
  }
  return prev[b.length];
}

final RegExp _weak = RegExp('[اويء]');

/// Is the heard word the expected word? (forgiving of how speech engines spell)
bool sameWord(String heard, String expected) {
  if (heard == expected) return true;
  String strip(String w) => (w.startsWith('و') || w.startsWith('ف')) && w.length > 3 ? w.substring(1) : w;
  final h = strip(heard), e = strip(expected);
  if (h == e) return true;
  if (expected.length >= 4 && _lev1(heard, expected) <= 1) return true;
  // the mushaf spelling and the everyday spelling differ mostly in the long vowels
  final a = h.replaceAll(_weak, ''), b = e.replaceAll(_weak, '');
  if (a.length >= 3 && a == b) return true;
  return false;
}

/// A heard word that is near enough to count as an attempt at the expected word.
bool nearWord(String heard, String expected) {
  if (sameWord(heard, expected)) return true;
  final lim = expected.length <= 3 ? 1 : (expected.length <= 6 ? 2 : 3);
  return _levFull(heard, expected) <= lim;
}

/// The strong letters of a word, each with its short vowel (a, u, i) when one is written.
List<List<int>> _vowels(String w) {
  final out = <List<int>>[];
  var tail = false;
  for (final r in w.runes) {
    // a hamza written on the stretch after a letter («بِـَٔايَٰتِنَا»): the models write that letter with the hamza's
    // vowel, so the letter's own is not compared there
    if (tail && r == 0x0654 && out.isNotEmpty) out.last[1] = -1;
    tail = r == 0x0640;
    var v = 0;
    if (r == 0x064E || r == 0x064B || r == 0x08F0) v = 1;
    if (r == 0x064F || r == 0x064C || r == 0x08F1) v = 2;
    if (r == 0x0650 || r == 0x064D || r == 0x08F2) v = 3;
    if (v != 0) {
      if (out.isNotEmpty && out.last[1] == 0) out.last[1] = v;
      continue;
    }
    if (r < 0x0621 || r > 0x064A || r == 0x0640) {
      // a mark that is not a short vowel; a letter outside the alphabet ends the pairing
      if (r >= 0x0671 && r <= 0x06D3) out.add([0, -1]);
      continue;
    }
    // the weak letters and the hamza are written differently in the mushaf: they are left out
    const weak = [0x0621, 0x0622, 0x0623, 0x0624, 0x0625, 0x0626, 0x0627, 0x0648, 0x0649, 0x064A];
    if (weak.contains(r)) {
      out.add([0, -1]);
      continue;
    }
    out.add([r == 0x0629 ? 0x0647 : r, 0]);
  }
  return out.where((e) => e[0] != 0).toList();
}

/// Was the word said with a short vowel other than the mushaf's? Only what is sure is counted:
/// the same strong letters on both sides, and a written vowel on both that differs.
bool tashkeelDiffers(String heard, String mushaf, {bool skipLast = false}) {
  final h = _vowels(heard), m = _vowels(mushaf);
  if (h.length != m.length || h.isEmpty) return false;
  for (var i = 0; i < h.length; i++) {
    if (h[i][0] != m[i][0]) return false;
  }
  final n = skipLast ? h.length - 1 : h.length;
  for (var i = 0; i < n; i++) {
    if (h[i][1] > 0 && m[i][1] > 0 && h[i][1] != m[i][1]) return true;
  }
  return false;
}

class MWord {
  final String key; // line:index on the page
  final int g;
  final String norm; // everyday spelling
  final String text; // as written in the mushaf, with its marks
  MWord(this.key, this.g, this.norm, this.text);

  /// The mushaf's own spelling without marks (السموت): some models write the words this way.
  late final String alt = normAr(text);
}

class MatchOut {
  final int idx;

  /// word key -> 1 read, 2 skipped, 4 read with a wrong vowel
  final Map<String, int> state;

  /// letters heard since the last progress that landed nowhere on the page
  final int junk;

  /// what was heard belongs to another place on the page (the reciter jumped): not followed
  final bool jumped;

  /// word key -> the words heard in its place, for a word marked 2 or 4 (empty when nothing was
  /// heard there). Only told to the reader who asks; nothing is decided by it.
  final Map<String, String> said;
  const MatchOut(this.idx, this.state, [this.junk = 0, this.jumped = false, this.said = const {}]);
}

// How the following works. The letters heard since the last settled point are laid along the
// letters of the mushaf from that point on (the cheapest way of turning one into the other), so
// a word the engine garbled, glued to its neighbour or split in two never stops the following.
// The reciter may go back and repeat (the laying may start up to [_back] words earlier) or the
// engine may have missed some words (the laying may start further on, for a small price). A
// result counts only when enough of what was heard lands on the page; a word counts as skipped
// only when nothing was heard where its letters should be and no stray sounds were heard
// before it. The numbers were chosen on whole pages read by 16 reciters (tool/eval_matcher).
const int _back = 14, _far = 80, _jumpWords = 3, _jumpMin = 8, _cap = 12;
/// The most words that stray letters may explain (a variable so the measuring tool can try others).
int junkJump = 30;
/// Before his first word is heard more is asked of what lands on the page, and it may jump over fewer words,
/// so somebody talking near him is not taken for his beginning. Measured on twenty minutes of ordinary Arabic
/// speech and twenty seven whole pages: words uncovered by the speech 111 → 11, the pages the same.
const int _freshLetters = 8, _freshJump = 8;
const double _freshShare = 0.65, _freshShort = 0.8;
const double _goodShare = 0.6, _accept = 0.5, _acceptJump = 0.7, _tried = 0.5;

// The three levels (forgiving, medium, exact): a word is a mistake when less than this share of
// its letters was heard; a word heard well in this many passing guesses is never a mistake;
// whether stray sounds excuse a word or two that were not heard. Measured with planted mistakes
// (a different word said, a word left out) on clean and room sound: caught 65% / 84% / 90%,
// right words called wrong 0.45% / 1.2% / 2.1%.
const List<double> _redShare = [0.34, 0.6, 0.6];
const List<int> _seenMin = [1, 1, 3];
const List<bool> _nearTry = [true, false, false];

String _fold(String w) => w.replaceAll('ء', '');

class _Lay {
  final int cost, start, end, at;
  final List<int> hit; // per mushaf letter: 0 nothing was said, 1 heard, 2 something else heard
  final List<int> by; // per mushaf letter: the heard letter laid on it, or -1
  final List<int> starts, lens;
  _Lay(this.cost, this.start, this.end, this.at, this.hit, this.by, this.starts, this.lens);
}

_Lay _lay(List<int> h, List<int> e, int at, List<int> starts, List<int> lens) {
  final n = h.length, m = e.length, w = m + 1;
  final d = List<int>.filled((n + 1) * w, 0);
  for (var b = 0; b <= m; b++) {
    d[b] = b < at ? 4 : (b == at ? 0 : 4 + (b - at > _cap ? _cap : b - at));
  }
  for (var a = 1; a <= n; a++) {
    final r = a * w, p = r - w, ha = h[a - 1];
    d[r] = d[p] + 4;
    for (var b = 1; b <= m; b++) {
      var v = d[p + b - 1] + (e[b - 1] == ha ? 0 : 4);
      final x = d[p + b] + 4;
      if (x < v) v = x;
      final y = d[r + b - 1] + 4;
      if (y < v) v = y;
      d[r + b] = v;
    }
  }
  var end = 0;
  final last = n * w;
  for (var b = 1; b <= m; b++) {
    if (d[last + b] <= d[last + end]) end = b;
  }
  final hit = List<int>.filled(m, 0), by = List<int>.filled(m, -1);
  var a = n, b = end;
  while (a > 0 && b > 0) {
    final same = h[a - 1] == e[b - 1];
    final v = d[a * w + b];
    if (v == d[(a - 1) * w + b - 1] + (same ? 0 : 4)) {
      hit[b - 1] = same ? 1 : 2;
      by[b - 1] = a - 1;
      a--;
      b--;
    } else if (v == d[(a - 1) * w + b] + 4) {
      a--;
    } else {
      b--;
    }
  }
  return _Lay(d[last + end], b, end, at, hit, by, starts, lens);
}

/// Follows the words heard since [from] (where the last settled result ended: the caller moves
/// [from], [baseIdx], [baseState] and [junk] forward after every settled result).
/// [quiet]: the last words are still being said and may change.
/// [seen]: how many earlier guesses heard each word well.
MatchOut matchRecitation({
  required List<MWord> words,
  required List<String> heard,
  List<String>? raw,
  int from = 0,
  int baseIdx = 0,
  Map<String, int> baseState = const {},
  bool quiet = false,
  int strict = 1,
  bool tashkeel = true,
  int junk = 0,
  Map<String, int> seen = const {},
  bool fresh = false,
  String? lead,
}) {
  final st = Map<String, int>.of(baseState);
  if (baseIdx >= words.length || from >= heard.length) return MatchOut(baseIdx, st, junk);
  final h = <int>[], tok = <int>[];
  for (var j = from; j < heard.length; j++) {
    for (final c in _fold(heard[j]).codeUnits) {
      h.add(c);
      tok.add(j);
    }
  }
  if (h.isEmpty) return MatchOut(baseIdx, st, junk);
  final wb = baseIdx - _back < 0 ? 0 : baseIdx - _back;
  final b0 = baseIdx - wb;
  _Lay lay(int ahead) {
    var we = baseIdx + (h.length / 2.2).floor() + ahead;
    if (we > words.length) we = words.length;
    _Lay? best;
    for (var sp = 0; sp < 2; sp++) {
      final e = <int>[], s = <int>[], l = <int>[];
      for (var k = wb; k < we; k++) {
        final p = _fold(sp == 0 ? words[k].norm : words[k].alt).codeUnits;
        s.add(e.length);
        l.add(p.length);
        e.addAll(p);
      }
      final x = _lay(h, e, s[b0], s, l);
      if (best == null || x.cost < best.cost) best = x;
    }
    return best!;
  }

  // the word the laying starts in, and whether enough of what was heard landed on the page
  int first(_Lay a) {
    var k = b0;
    while (k + 1 < a.starts.length && a.starts[k + 1] <= a.start) {
      k++;
    }
    return k;
  }

  bool counts(_Lay a) {
    if (a.end <= a.at) return false;
    var got = 0;
    for (var x = a.start; x < a.end; x++) {
      if (a.hit[x] == 1) got++;
    }
    final jump = a.start > a.at ? first(a) - b0 : 0;
    if (jump > _jumpWords && h.length < _jumpMin) return false;
    if (fresh && got / h.length < (h.length < _freshLetters ? _freshShort : _freshShare)) return false;
    return got / h.length >= (jump > _jumpWords ? _acceptJump : _accept);
  }

  var a = lay(10);
  var ok = counts(a);
  if (!ok && h.length >= _jumpMin) {
    final f = lay(_far);
    if (counts(f)) {
      a = f;
      ok = true;
    }
  }
  if (!ok) return MatchOut(baseIdx, st, junk + h.length);
  final starts = a.starts, lens = a.lens;
  final k0 = a.start > a.at ? first(a) : b0;
  bool good(int c, int len) => len <= 1 ? true : (len == 2 ? c >= 1 : c / len >= _goodShare);
  final lv = strict < 0 ? 0 : (strict > 2 ? 2 : strict);
  bool bad(int c, int len) => len <= 2 ? c == 0 : c / len < _redShare[lv];

  // the words jumped over were said but garbled by the engine, when enough stray letters came
  var over = 0;
  for (var k = b0; k < k0; k++) {
    over += lens[k];
  }
  // …but stray sounds never carry him far: noise gathers in a quiet room too
  final explained = junk >= over * _tried && k0 - b0 <= (fresh ? _freshJump : junkJump);
  // a jump to another place is followed only when stray sounds explain the words in between
  if (k0 - b0 > _jumpWords && !explained) return MatchOut(baseIdx, st, junk + h.length, true);
  final tried = k0 > b0 && explained && (k0 - b0 > _jumpWords || _nearTry[lv]);
  // every word the laying reached: [word, letters heard, letters, letters with nothing heard]
  var res = <List<int>>[];
  for (var k = b0; k < starts.length; k++) {
    final s = starts[k], len = lens[k];
    if (s >= a.end) break;
    var c = 0, z = 0;
    for (var x = s; x < s + len; x++) {
      if (a.hit[x] == 1) c++;
      if (a.hit[x] == 0) z++;
    }
    res.add([k + wb, c, len, z]);
  }
  bool red(List<int> r) => !good(r[1], r[2]) && bad(r[1], r[2]);
  if (quiet) {
    // the last words may still be being said: they wait for the next result
    while (res.isNotEmpty && !good(res.last[1], res.last[2])) {
      res.removeLast();
    }
    // and a word is not called skipped until the words after it have settled
    for (var t = res.length - 2 < 0 ? 0 : res.length - 2; t < res.length; t++) {
      if (red(res[t])) {
        res = res.sublist(0, t);
        break;
      }
    }
  } else {
    while (res.isNotEmpty && res.last[1] == 0) {
      res.removeLast();
    }
  }
  final tk = tashkeel && raw != null && raw.length == heard.length;
  final said = <String, String>{};
  var idx = baseIdx;
  // the one heard word that the letters of an expected word were taken from, when they all came from one
  int tokenOf(List<int> r) {
    final s = starts[r[0] - wb];
    var t = -1;
    for (var x = s; x < s + r[2]; x++) {
      final hb = a.by[x];
      if (hb < 0 || hb >= tok.length) continue;
      if (t == -1) t = tok[hb];
      if (tok[hb] != t) return -2;
    }
    return t;
  }

  for (var n = 0; n < res.length; n++) {
    final r = res[n];
    final w = words[r[0]];
    var v = red(r) ? 2 : 1;
    if (v == 2 && ((tried && r[0] - wb < k0) || (seen[w.key] ?? 0) >= _seenMin[lv])) v = 1;
    // Two things the listener does to a word that was said rightly (a reader was blamed for «بسم» and «إياك»,
    // 2026-12-30), neither of them his mistake:
    // the first word after the microphone opens loses its beginning, and is written as something else («قلم»):
    // it is not a mistake when the two words after it were heard well;
    if (v == 2 && lead != null && w.key == lead && n + 2 < res.length && good(res[n + 1][1], res[n + 1][2]) && good(res[n + 2][1], res[n + 2][2])) v = 1;
    // and a word said right after another with no breath between them is written joined to it («الدين إياك» as
    // «الدينك»), its beginning swallowed in the joining: one heard word gave the whole of the word before, heard
    // well, and the end of this one. A word left out, or another said in its place, is never written so.
    if (v == 2 && n > 0 && r[1] >= 1 && a.hit[starts[r[0] - wb] + r[2] - 1] == 1 && good(res[n - 1][1], res[n - 1][2])) {
      final t = tokenOf(r);
      if (t >= 0 && t == tokenOf(res[n - 1])) v = 1;
    }
    if (v == 1 && tk) {
      // the vowels are judged only when the engine wrote this very word, whole, as one word
      final s = starts[r[0] - wb];
      var t = -1, one = r[2] > 0;
      for (var x = s; x < s + r[2] && one; x++) {
        final hb = a.by[x];
        if (hb < 0) continue;
        if (t == -1) t = tok[hb];
        if (tok[hb] != t) one = false;
      }
      if (one && t >= 0 && (!quiet || t < heard.length - 2) && heard[t] == normAr(raw[t]) &&
          (sameWord(heard[t], w.norm) || sameWord(heard[t], w.alt)) &&
          tashkeelDiffers(raw[t], w.text, skipLast: r[0] + 1 >= words.length || words[r[0] + 1].g != w.g)) {
        v = 4;
      }
    }
    st[w.key] = v;
    idx = r[0] + 1;
    if (v == 2 || v == 4) {
      // what was heard on this word's letters, to be shown beside how it is written
      final s0 = starts[r[0] - wb];
      final ts = <int>[];
      for (var x = s0; x < s0 + r[2]; x++) {
        final hb = a.by[x];
        if (hb < 0 || hb >= tok.length) continue;
        if (ts.isEmpty || ts.last != tok[hb]) ts.add(tok[hb]);
      }
      final rawOk = raw != null && raw.length == heard.length;
      said[w.key] = [for (final t in ts) rawOk ? raw[t] : heard[t]].join(' ');
    }
  }
  // a skipped word that is now read again, whole, is no longer red
  for (var k = 0; k < b0; k++) {
    final s = starts[k], len = lens[k];
    if (st[words[k + wb].key] != 2 || len == 0 || s < a.start || s + len > a.end) continue;
    var all = true;
    for (var x = s; x < s + len; x++) {
      if (a.hit[x] != 1) all = false;
    }
    if (all) st[words[k + wb].key] = 1;
  }
  return MatchOut(idx, st, idx > baseIdx ? 0 : junk, false, said);
}

/// The same stretch of recitation, written down by two listeners that were taught apart. A word is called a mistake
/// only when both of them missed it: what one garbled the other usually heard. The vowels are the second one's to
/// judge (it alone writes them), and only on a word that the first heard as well.
MatchOut secondOpinion(MatchOut a, MatchOut b, int baseIdx, List<MWord> words) {
  if (b.idx <= baseIdx) return a;
  if (a.idx <= baseIdx) return b;
  final st = Map<String, int>.of(a.state);
  final said = Map<String, String>.of(a.said);
  for (var k = baseIdx; k < a.idx || k < b.idx; k++) {
    final key = words[k].key;
    final x = k < a.idx ? a.state[key] : null, y = k < b.idx ? b.state[key] : null;
    if (x == null) {
      // the first stopped before this word: the second goes on
      if (y != null) st[key] = y;
      if (b.said[key] != null) said[key] = b.said[key]!;
    } else if (x == 2 && (y == 1 || y == 4)) {
      st[key] = y!;
      said.remove(key);
      if (y == 4 && b.said[key] != null) said[key] = b.said[key]!;
    } else if (x == 1 && y == 4) {
      st[key] = 4;
      if (b.said[key] != null) said[key] = b.said[key]!;
    }
  }
  return MatchOut(a.idx > b.idx ? a.idx : b.idx, st, 0, false, said);
}

/// Where on the page he began (or went on) when it is not the word he is expected at: the
/// beginning of a later ayah that the heard words open with. Null when none clearly fits, or when
/// the expected place fits as well. [need]: the share of the heard letters that must agree.
int? findStart(List<MWord> words, List<String> heard, int at, {double need = 0.72, int minLetters = 8}) {
  // the isti'adha and the basmala said before an ayah are not part of it
  if (at < words.length && words[at].norm != 'بسم') {
    for (final o in const [
      ['اعوذ', 'بالله', 'من', 'الشيطان', 'الرجيم'],
      ['بسم', 'الله', 'الرحمن', 'الرحيم']
    ]) {
      if (heard.length < o.length) continue;
      var same = 0;
      for (var k = 0; k < o.length; k++) {
        if (sameWord(heard[k], o[k])) same++;
      }
      if (same >= o.length - 1) heard = heard.sublist(o.length);
    }
  }
  final hb = StringBuffer();
  for (final w in heard) {
    if (hb.length >= 36) break;
    hb.write(_fold(w));
  }
  final h = hb.toString();
  if (h.length < minLetters || at >= words.length) return null;
  double sim(int p) {
    final e = StringBuffer();
    for (var k = p; k < words.length && e.length < h.length; k++) {
      e.write(_fold(words[k].norm));
    }
    if (e.length < h.length * 0.8) return 0; // the page ends before what was heard does
    final s = e.toString();
    final x = s.length > h.length ? s.substring(0, h.length) : s;
    return 1 - _levFull(h, x) / h.length;
  }

  final here = sim(at);
  var best = -1, bestSim = 0.0, second = 0.0;
  for (var p = at + 1; p < words.length; p++) {
    if (words[p].g == words[p - 1].g) continue;
    final s = sim(p);
    if (s > bestSim) {
      second = bestSim;
      bestSim = s;
      best = p;
    } else if (s > second) {
      second = s;
    }
  }
  if (best < 0 || bestSim < need) return null;
  if (bestSim - here < 0.2) return null; // his own place explains it about as well
  if (bestSim - second < 0.1) return null; // two ayahs open alike: wait for more words
  return best;
}

/// A word said wrong and then said again rightly, with the word after it, is not a mistake:
/// he caught himself. Only the few words said right after the slip are looked at, so that the
/// same words coming again later in the text (a refrain) do not hide a real mistake.
class SelfFix {
  final Map<String, int> redAt = {};
  final Set<String> fixed = {};
  static const int window = 6;

  void reset() {
    redAt.clear();
    fixed.clear();
  }

  /// The listener began a new transcript: the places kept are no longer true.
  void restart() => redAt.updateAll((k, v) => 0);

  /// Lifts the red in [state] from the words he mended. Returns how many are lifted now.
  int apply(List<MWord> words, Map<String, int> state, List<String> heard, int idx) {
    for (var k = (idx - 10).clamp(0, words.length); k < idx && k < words.length; k++) {
      final key = words[k].key;
      if (state[key] != 2 || fixed.contains(key)) continue;
      final at = redAt.putIfAbsent(key, () => heard.length);
      final end = heard.length < at + window ? heard.length : at + window;
      for (var j = at; j < end; j++) {
        if (!sameWord(heard[j], words[k].norm)) continue;
        if (k + 1 >= words.length || (j + 1 < heard.length && sameWord(heard[j + 1], words[k + 1].norm))) {
          fixed.add(key);
          break;
        }
      }
    }
    var n = 0;
    for (final key in fixed) {
      if (state[key] == 2) {
        state[key] = 1;
        n++;
      }
    }
    return n;
  }
}

const List<List<String>> _openers = [
  ['اعوذ', 'بالله', 'من', 'الشيطان', 'الرجيم'],
  ['بسم', 'الله', 'الرحمن', 'الرحيم'],
];

/// What came with no voice in it (a whisper, or nothing at all): whether it is the very words expected at [at],
/// or a word or two about them: three words at least, and nearly all of them, one after another.
bool whisperFits(List<MWord> words, List<String> heard, int at) {
  if (heard.length < 3) return false;
  for (var off = at - 2; off <= at + 2; off++) {
    var same = 0;
    for (var j = 0; j < heard.length; j++) {
      final k = off + j;
      if (k >= 0 && k < words.length && sameWord(heard[j], words[k].norm)) same++;
    }
    if (same >= 3 && same / heard.length >= 0.75) return true;
  }
  return false;
}

/// How many of the words heard from [from] are the isti'adha and the basmala said before an
/// ayah (whole, or as far as they have been said yet): they are not part of what is recited.
int openerLen(List<String> heard, int from) {
  var at = from;
  for (final o in _openers) {
    final left = heard.length - at;
    if (left <= 0) break;
    final n = left < o.length ? left : o.length;
    var same = 0;
    for (var k = 0; k < n; k++) {
      if (sameWord(heard[at + k], o[k])) same++;
    }
    // said whole, one garbled word is forgiven; still being said, every word must agree
    if (sameWord(heard[at], o[0]) && (n == o.length ? same >= n - 1 : same == n)) at += n;
  }
  return at - from;
}

/// A place in the whole Quran that a run of heard words belongs to.
class LocHit {
  /// The ayah and the word in it where the run begins, and where he goes on after it.
  final int g, pos, endG, endPos;

  /// How many words the run holds.
  final int n;
  const LocHit(this.g, this.pos, this.endG, this.endPos, this.n);
}

/// Finds where in the whole Quran he is reciting from, when it is not the page that is open.
/// Only a run that fits one place alone counts: words that come in many places (a refrain, the
/// opening of look-alike ayahs) wait until the words around them settle which place it is.
class QuranLocator {
  final List<String> _flat = [];
  final List<int> _g = [], _pos = [];
  final Map<String, List<int>> _at = {};

  /// [ayahWords]: the everyday spelling of every ayah's words, in the order of the mushaf;
  /// the first ayah is numbered [firstG].
  QuranLocator(List<List<String>> ayahWords, {int firstG = 0}) {
    for (var a = 0; a < ayahWords.length; a++) {
      final ws = ayahWords[a];
      for (var p = 0; p < ws.length; p++) {
        final k = _key(ws[p]);
        if (k.length >= 2) (_at[k] ??= []).add(_flat.length);
        _flat.add(ws[p]);
        _g.add(a + firstG);
        _pos.add(p);
      }
    }
  }

  /// The strong letters of a word: what the speech engines agree on however they spell it.
  static String _key(String w) {
    var x = w;
    if ((x.startsWith('و') || x.startsWith('ف')) && x.length > 3) x = x.substring(1);
    return x.replaceAll(_weak, '');
  }

  /// [heard]: the last words said that landed nowhere on the open page.
  ///
  /// The whole run is tried first, then its later parts one word shorter each time: what came
  /// before them may be of the place he left, or words the engine garbled. A part counts only when
  /// nearly all its words are the Quran's words in a row at one place, and no other place comes near.
  LocHit? find(List<String> heard, {int minWords = 4, int minLetters = 12, int window = 10}) {
    var h = heard;
    // what comes before the last isti'adha or basmala belongs to the place he left
    for (var i = h.length - 1; i >= 0; i--) {
      final o = openerLen(h, i);
      if (o >= 4) {
        h = h.sublist(i + o);
        break;
      }
    }
    if (h.length > window) h = h.sublist(h.length - window);
    final n = h.length;
    if (n < minWords) return null;
    // the places to look at: wherever one of the words stands in the Quran. A word that comes
    // in hundreds of places points nowhere, so it is left out unless nothing rarer was said
    final keys = <int, List<int>>{};
    for (var j = 0; j < n; j++) {
      final k = _key(h[j]);
      final at = k.length >= 2 ? _at[k] : null;
      if (at != null) keys[j] = at;
    }
    if (keys.isEmpty) return null;
    final order = keys.keys.toList()..sort((x, y) => keys[x]!.length.compareTo(keys[y]!.length));
    final use = [
      for (var i = 0; i < order.length; i++)
        if (keys[order[i]]!.length <= (i < 3 ? 1200 : 300)) order[i]
    ];
    // for every part (from its first word [a] to the end): the best place, how many of its
    // words fit there, and how many fit at the next best place
    if (use.isEmpty) return null;
    final parts = n - minWords + 1;
    final best = List<int>.filled(parts, -1);
    final bestN = List<int>.filled(parts, 0), second = List<int>.filled(parts, 0);
    final tried = <int>{};
    final hit = List<bool>.filled(n, false);
    for (final j in use) {
      for (final p in keys[j]!) {
        final s = p - j;
        if (!tried.add(s)) continue;
        // a run that begins before the first word of the Quran, or ends after its last: the
        // words that fall outside fit nothing
        for (var k = 0; k < n; k++) {
          final x = s + k;
          hit[k] = x >= 0 && x < _flat.length && sameWord(h[k], _flat[x]);
        }
        var m = 0;
        for (var a = n - 1; a >= 0; a--) {
          if (hit[a]) m++;
          if (a >= parts) continue;
          if (m > bestN[a]) {
            second[a] = bestN[a];
            bestN[a] = m;
            best[a] = s;
          } else if (m > second[a]) {
            second[a] = m;
          }
        }
      }
    }
    for (var a = 0; a < parts; a++) {
      final len = n - a;
      if (bestN[a] == 0) continue;
      var letters = 0;
      for (var k = a; k < n; k++) {
        letters += h[k].length;
      }
      if (letters < minLetters) continue;
      if (bestN[a] / len < 0.8) continue; // not clearly the Quran's words in a row
      if ((bestN[a] - second[a]) / len < 0.2) continue; // two places fit: wait for more words
      final s = best[a] + a, e = best[a] + n;
      if (s < 0 || s >= _flat.length) continue;
      if (e >= _flat.length) return LocHit(_g[s], _pos[s], _g[s], _pos[s], len);
      return LocHit(_g[s], _pos[s], _g[e], _pos[e], len);
    }
    return null;
  }
}
