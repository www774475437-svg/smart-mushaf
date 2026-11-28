import '../data/quran.dart';

/// Finds the look-alike ayah a reciter slipped into: he read two words that also occur somewhere
/// else in the Quran, and went on with what follows them there instead of what follows here.
class Mutashabih {
  Mutashabih._();
  static final Mutashabih I = Mutashabih._();

  final RegExp _weak = RegExp('[اويء]');
  Map<String, List<int>>? _pairs; // "word word" (skeletons) -> places: ayah * 1000 + the word after the pair
  final Map<int, List<String>> _words = {};

  /// Without the letters that the mushaf and everyday spelling write differently.
  String sk(String w) => normalizeAr(w).replaceAll(_weak, '');

  List<String> _of(int g) => _words[g] ??= QuranData.I.cleanWords(g).map(sk).toList();

  void _build() {
    final m = <String, List<int>>{};
    final n = QuranData.I.ayahs.length;
    for (var g = 0; g < n; g++) {
      final w = _of(g);
      for (var i = 0; i + 2 < w.length + 1; i++) {
        if (i + 1 >= w.length) break;
        if (w[i].length + w[i + 1].length < 4) continue;
        (m['${w[i]} ${w[i + 1]}'] ??= []).add(g * 1000 + i + 2);
      }
    }
    _pairs = m;
  }

  int _lev(String a, String b) {
    var prev = List<int>.generate(b.length + 1, (i) => i);
    for (var i = 1; i <= a.length; i++) {
      final cur = List<int>.filled(b.length + 1, 0);
      cur[0] = i;
      for (var j = 1; j <= b.length; j++) {
        var v = prev[j - 1] + (a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1);
        if (prev[j] + 1 < v) v = prev[j] + 1;
        if (cur[j - 1] + 1 < v) v = cur[j - 1] + 1;
        cur[j] = v;
      }
      prev = cur;
    }
    return prev[b.length];
  }

  double _like(String heard, String there) {
    if (heard.isEmpty || there.isEmpty) return 0;
    final t = there.length > heard.length ? there.substring(0, heard.length) : there;
    final n = heard.length > t.length ? heard.length : t.length;
    return 1 - _lev(heard, t) / n;
  }

  /// [before1], [before2]: the last two words he read right. [expected]: the words that should
  /// come next. [heard]: what he said instead. Returns the ayah he went on with, or null.
  int? find({required int g, required String before1, required String before2, required List<String> expected, required List<String> heard}) {
    final h = heard.map(sk).join();
    if (h.length < 6) return null;
    if (_pairs == null) _build();
    final places = _pairs!['${sk(before1)} ${sk(before2)}'];
    if (places == null || places.length > 400) return null;
    final here = _like(h, expected.map(sk).join());
    int? best;
    var top = 0.0;
    for (final p in places) {
      final g2 = p ~/ 1000, at = p % 1000;
      final w = _of(g2);
      final next = <String>[...w.skip(at), if (g2 + 1 < QuranData.I.ayahs.length) ..._of(g2 + 1)];
      if (next.isEmpty) continue;
      final there = next.take(8).join();
      // the same continuation as here is not a slip
      if (_like(expected.map(sk).join(), there) > 0.85 && g2 == g) continue;
      final s = _like(h, there);
      if (s > top) {
        top = s;
        best = g2;
      }
    }
    return top >= 0.7 && top > here + 0.25 ? best : null;
  }
}
