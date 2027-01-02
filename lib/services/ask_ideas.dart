import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import '../data/quran.dart';
import '../data/surah_names.dart';
import 'ask_teach.dart';
import 'kalima.dart';
import 'store.dart';

/// The ready questions over the place of writing (asked 2027-01-01, 19:35: «لا يكون نفس الأسئلة كل مرة، تكون أشياء كثيرة
/// جدًا»): of many kinds, others each time, and one that was shown is not shown again until two hundred others were.
class AskIdeas {
  AskIdeas._();
  static final Random _r = Random();
  static List<String> _seen = const [];
  static SharedPreferences? _p;

  static Future<void> load() async {
    try {
      final p = _p ??= await SharedPreferences.getInstance();
      _seen = p.getStringList('askIdeas') ?? const [];
      await KalimaStore.I.load();
    } catch (_) {}
  }

  /// Ayahs people ask about much.
  static const _ayat = [
    (1, 5), (1, 6), (2, 2), (2, 45), (2, 152), (2, 153), (2, 155), (2, 177), (2, 183), (2, 186), (2, 201), (2, 216), (2, 255), (2, 256), (2, 261), (2, 285), (2, 286), //
    (3, 8), (3, 18), (3, 26), (3, 31), (3, 92), (3, 102), (3, 103), (3, 133), (3, 159), (3, 173), (3, 185), (3, 190), (4, 1), (4, 36), (4, 48), (4, 58), (4, 103), (4, 110), //
    (5, 2), (5, 3), (5, 8), (5, 32), (6, 59), (6, 82), (6, 103), (6, 162), (7, 23), (7, 31), (7, 55), (7, 156), (7, 172), (7, 199), (7, 204), (8, 2), (8, 24), (9, 40), (9, 51), (9, 105), (9, 128), //
    (10, 57), (10, 62), (11, 6), (11, 88), (11, 114), (12, 53), (12, 86), (12, 87), (13, 11), (13, 28), (14, 7), (14, 24), (15, 9), (16, 18), (16, 90), (16, 97), (16, 125), (16, 128), //
    (17, 9), (17, 23), (17, 24), (17, 36), (17, 70), (17, 82), (18, 10), (18, 28), (18, 46), (18, 107), (19, 96), (20, 14), (20, 114), (20, 124), (21, 30), (21, 35), (21, 87), (21, 107), //
    (22, 46), (23, 1), (23, 115), (24, 22), (24, 30), (24, 35), (25, 63), (25, 74), (26, 80), (26, 89), (27, 62), (28, 24), (28, 56), (28, 77), (29, 2), (29, 45), (29, 69), (30, 21), (30, 41), //
    (31, 14), (31, 18), (32, 16), (33, 21), (33, 35), (33, 41), (33, 56), (33, 70), (35, 28), (36, 82), (38, 29), (39, 9), (39, 10), (39, 53), (40, 44), (40, 60), (41, 30), (41, 34), (42, 30), //
    (47, 24), (48, 29), (49, 6), (49, 10), (49, 11), (49, 12), (49, 13), (50, 16), (50, 18), (51, 50), (51, 56), (53, 39), (54, 17), (55, 60), (57, 4), (57, 16), (57, 20), (58, 11), (59, 21), (59, 22), //
    (61, 2), (62, 9), (63, 9), (64, 11), (64, 16), (65, 2), (65, 3), (66, 6), (66, 8), (67, 2), (68, 4), (71, 10), (73, 4), (74, 38), (76, 8), (79, 40), (87, 14), (89, 27), (93, 5), (94, 5), (99, 7), (103, 3), (112, 1), (113, 1), (114, 4),
  ];

  /// What the app's own guide answers.
  static const app = [
    'كيف أبدأ ختمة؟', 'أين أجد معنى كلمة في المصحف؟', 'كيف أسمّع حفظي؟', 'كيف أغيّر القارئ؟', 'كيف أحمّل سورة بلا إنترنت؟', 'كيف أغيّر الرواية؟',
    'كيف أضيف علامة في المصحف؟', 'كيف أغيّر لون الصفحة؟', 'كيف أكبّر الخط؟', 'كيف أبحث في القرآن؟', 'كيف أكرّر الآية للحفظ؟', 'كيف أشارك آية كصورة؟',
    'أين أوقات الصلاة؟', 'كيف أجد اتجاه القبلة؟', 'أين الأذكار؟', 'كيف أفتح التفسير؟', 'أين وضع الأطفال؟', 'كيف أضع خطة للحفظ؟',
  ];

  static T _one<T>(List<T> l) => l[_r.nextInt(l.length)];

  static String _word() {
    final l = [for (final k in KalimaStore.I.items) if (k.words.trim().isNotEmpty && k.words.trim().split(' ').length <= 2) k];
    return l.isEmpty ? '' : 'ما معنى «${_one(l).words.trim()}»؟';
  }

  static String _named(int s, int a) => '${surahName(s)} $a';

  /// [n] questions to begin with, of every kind, none of them shown lately.
  static List<String> fresh({int n = 9}) {
    final data = QuranData.I;
    final out = <String>[];
    void put(String Function() make) {
      for (var k = 0; k < 12; k++) {
        final q = make();
        if (q.isEmpty) return;
        // one shown lately is passed over: a kind with few questions left gives none this time
        if (out.contains(q) || _seen.contains(q)) continue;
        out.add(q);
        return;
      }
    }

    String surah() {
      final s = 1 + _r.nextInt(114), m = surahName(s);
      return _one(['عمّ تتحدث سورة $m؟', 'كم آيات سورة $m؟', 'اشرح لي غريب سورة $m']);
    }

    final offered = [...AskTeach.I.offered]..shuffle(_r);
    for (final q in offered.take(2)) {
      put(() => q);
    }
    final kinds = <String Function()>[
      _word,
      () {
        final (s, a) = _one(_ayat);
        return _one(['ما تفسير ${_named(s, a)}؟', 'ما معنى ${_named(s, a)}؟']);
      },
      () => _one(app),
      if (data.loaded && data.asbab.isNotEmpty)
        () {
          final y = data.ayahs[_one(data.asbab.keys.toList())];
          return 'ما سبب نزول ${_named(y.s, y.a)}؟';
        },
      surah,
      if (data.loaded)
        () {
          // of the page he stopped at
          final ids = data.pageAyahs[UserStore.I.lastPage.clamp(1, 604)];
          if (ids.isEmpty) return '';
          final y = data.ayahs[_one(ids)];
          return 'ما تفسير ${_named(y.s, y.a)}؟';
        },
    ]..shuffle(_r);
    // the meaning of a word comes among the first, and every kind before any kind again
    kinds.remove(_word);
    kinds.insert(_r.nextInt(2), _word);
    for (var i = 0; out.length < n && i < n * 3; i++) {
      put(kinds[i % kinds.length]);
    }
    _mark(out);
    return out;
  }

  /// What may be asked next of the ayah [g] an answer named: the cause, its words, other tafsirs, the ayahs about it.
  /// [said]: what was asked in this talk; [last]: the answer, whose own book is not offered again.
  static List<(String, int?)> after(int g, {required List<String> said, required String last}) {
    final data = QuranData.I, y = data.ayahs[g], n = data.surahCount[y.s];
    final books = [for (final b in const ['السعدي', 'ابن كثير', 'الطبري', 'البغوي', 'القرطبي']) if (!last.contains(b)) b]..shuffle(_r);
    final words = [for (final k in KalimaStore.I.items) if (k.s == y.s && k.a == y.a) k.words.trim()]..shuffle(_r);
    final first = <(String, int?)>[
      if (data.asbab[g] != null && !last.contains('نزول')) ('ما سبب نزول هذه الآية؟', g),
      for (final w in words.take(2)) ('ما معنى «$w»؟', null),
      ('ما معاني كلماتها؟', g),
      for (final b in books.take(2)) ('وما تفسيرها عند $b؟', g),
    ]..shuffle(_r);
    final rest = <(String, int?)>[
      if (y.a < n) ('وما تفسير الآية التي بعدها؟', data.gOf(y.s, y.a + 1)),
      if (y.a > 1) ('وما تفسير الآية التي قبلها؟', data.gOf(y.s, y.a - 1)),
      ('عمّ تتحدث سورة ${surahName(y.s)}؟', null),
    ]..shuffle(_r);
    return [
      for (final x in [...first, ...rest.take(2)])
        if (!said.contains(x.$1) || x.$1.startsWith('وما تفسير الآية')) x,
      if (_word() case final w when w.isNotEmpty) (w, null),
    ];
  }

  static void _mark(List<String> l) {
    _seen = [...l, ..._seen.where((x) => !l.contains(x))].take(200).toList();
    _p?.setStringList('askIdeas', _seen);
  }
}
