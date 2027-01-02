import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../data/quran.dart' show normalizeAr;

/// A place in a book that speaks of what was asked: the book's own words, and where they stand.
class BookHit {
  final String id, title, who, printed, words;
  final int page;
  final double score;
  const BookHit(this.id, this.title, this.who, this.page, this.printed, this.words, this.score);

  /// «عدة الصابرين»، 2/15 as a source is written.
  String get source => '«$title»${printed.isEmpty ? '' : '، ص $printed'}';

  /// The button under the answer that opens the book there.
  String get act => 'book|$id|$page|$printed';
}

/// The library's books as «اسأل تبيان» searches them (asked 2027-01-01: «ابن القيم… يستطيع أن يسألها»، «ليس ضروريًا
/// أن ينزّله»). Nothing is downloaded: an index of words lies beside the books cut in 256 small parts, and a question
/// brings the part of each of its words and the few pages it points to, some tens of KB in all. What is given is the
/// book's own text, never a summary. Built by tool/build_ask_books.py, whose cutting of words is the same as here.
class AskBooks {
  AskBooks._();
  static final AskBooks I = AskBooks._();
  static const int part = 40, ent = 80, shards = 256;

  /// For the tests on the computer: the parts are read from a folder.
  @visibleForTesting
  static Future<Uint8List?> Function(String)? testGet;

  List<Map<String, dynamic>> books = const [];
  final Map<String, Object?> _kept = {};
  final http.Client _net = http.Client();

  /// Where the parts lie: on the app's own store (Cloudflare), a few files with all the parts end to end, and a list
  /// of where each part is. A part is asked for by its bytes alone.
  static const String kBase = 'https://kalima.tibyanalquran.com/ask', kPack = 'askq1';
  Map<String, dynamic>? _dir;

  Future<Uint8List?> _bytes(String f) async {
    final t = testGet;
    if (t != null) return t(f);
    var dir = _dir;
    if (dir == null) {
      final r = await _net.get(Uri.parse('$kBase/$kPack.dir')).timeout(const Duration(seconds: 8));
      if (r.statusCode != 200) throw Exception('dir ${r.statusCode}');
      dir = _dir = jsonDecode(utf8.decode(GZipDecoder().decodeBytes(r.bodyBytes))) as Map<String, dynamic>;
    }
    final w = dir[f] as List?;
    if (w == null) return null;
    final at = (w[1] as num).toInt(), len = (w[2] as num).toInt();
    final r = await _net.get(Uri.parse('$kBase/$kPack.${w[0]}'), headers: {'Range': 'bytes=$at-${at + len - 1}'}).timeout(const Duration(seconds: 8));
    if (r.statusCode == 206 && r.bodyBytes.length == len) return r.bodyBytes;
    // a store that gave the whole file: the part is cut out of it
    if (r.statusCode == 200 && r.bodyBytes.length >= at + len) return Uint8List.sublistView(r.bodyBytes, at, at + len);
    throw Exception('part ${r.statusCode}');
  }

  /// A part, kept while the app is open (the last eighty of them). Throws where the net did not answer.
  Future<dynamic> _part(String f) async {
    if (_kept.containsKey(f)) {
      final v = _kept.remove(f);
      return _kept[f] = v;
    }
    final b = await _bytes(f);
    if (b == null) return null;
    final v = jsonDecode(utf8.decode(f.endsWith('.gz') ? GZipDecoder().decodeBytes(b) : b));
    _kept[f] = v;
    while (_kept.length > 80) {
      _kept.remove(_kept.keys.first);
    }
    return v;
  }

  Future<bool> load() async {
    if (books.isNotEmpty) return true;
    final m = await _part('meta.json');
    if (m is Map) books = [for (final b in m['books'] as List) Map<String, dynamic>.from(b as Map)];
    return books.isNotEmpty;
  }

  // ---------------- words (the same as in tool/build_ask_books.py)
  static final _word = RegExp('[\u0621-\u063A\u0641-\u064A]+');
  static final _stop = 'من في على علي الى الي عن ان لا ما هو هي هذا هذه ذلك تلك الذي التي الذين كان كانت قال قالت قد ثم او ام لم لن اذا اذ كل بل له لها لهم به بها بهم فيه فيها منه منها عليه عليها عنه الله تعالي رسول النبي وهو وهي وان ولا وما ومن وفي وقال فان فلا فقال يا كما حتي بين بعد قبل عند مع غير ابن ابي ابو بن انه انها وقد ولم اي ايضا نحو ليس هل كيف لماذا ماذا'
      .split(' ')
      .toSet();

  static String stem(String w) {
    var s = w;
    var cut = false;
    for (final p in const ['وال', 'فال', 'بال', 'كال']) {
      if (s.length >= 6 && s.startsWith(p)) {
        s = s.substring(3);
        cut = true;
        break;
      }
    }
    if (!cut) {
      if (s.length >= 5 && (s.startsWith('ال') || s.startsWith('لل'))) {
        s = s.substring(2);
      } else if (s.length >= 5 && s[0] == 'و') {
        s = s.substring(1);
      }
    }
    for (final x in const ['ها', 'ان', 'ات', 'ون', 'ين', 'يه', 'هم', 'وا', 'نا', 'كم']) {
      if (s.length >= 5 && s.endsWith(x)) {
        s = s.substring(0, s.length - 2);
        break;
      }
    }
    if (s.length >= 4 && (s.endsWith('ه') || s.endsWith('ي'))) s = s.substring(0, s.length - 1);
    return s;
  }

  static int shard(String w) {
    var h = 0;
    for (final c in w.codeUnits) {
      h = (h * 31 + c) & 0xFFFFFF;
    }
    return h % shards;
  }

  /// The words of a question that say what it is about.
  static List<String> termsOf(String q) {
    final out = <String>[];
    for (final m in _word.allMatches(normalizeAr(q))) {
      final w = m[0]!;
      if (w.length < 2 || _stop.contains(w)) continue;
      final s = stem(w);
      if (s.length > 1 && !out.contains(s)) out.add(s);
    }
    return out;
  }

  /// Where the books speak of [about], best first. [kinds]: 'q' ابن القيم, 'h' الحديث, 'f' آداب القرآن وفضائله; empty
  /// for all. A page counts only if it holds the words asked of (all of one or two, most of more).
  Future<List<BookHit>> find(String about, {String kinds = '', int most = 2}) async {
    final terms = termsOf(about).take(6).toList();
    if (terms.isEmpty || !await load()) return const [];
    final ok = {for (final (i, b) in books.indexed) if (kinds.isEmpty || kinds.contains('${b['k']}')) i};
    final all = ok.fold<int>(0, (n, i) => n + (books[i]['n'] as num).toInt());
    final parts = await Future.wait([for (final t in terms) _part('ix/${shard(t)}.json.gz')]);
    final score = <int, double>{}, seen = <int, int>{};
    for (final (k, t) in terms.indexed) {
      final l = (parts[k] is Map ? ((parts[k] as Map)['t'] as Map)[t] : null) as List?;
      if (l == null) continue;
      final post = <(int, int)>[];
      for (final e in l) {
        final r = e as List, b = (r[0] as num).toInt();
        if (!ok.contains(b)) continue;
        var at = 0;
        for (var i = 1; i < r.length; i++) {
          final v = (r[i] as num).toInt();
          at += v ~/ 10;
          post.add((b * 100000 + at, v % 10));
        }
      }
      if (post.isEmpty) continue;
      final idf = math.log(1 + (all - post.length + 0.5) / (post.length + 0.5));
      for (final (key, tf) in post) {
        score[key] = (score[key] ?? 0) + idf * tf * 2.2 / (tf + 1.2);
        seen[key] = (seen[key] ?? 0) + 1;
      }
    }
    final need = terms.length <= 2 ? terms.length : (terms.length * 0.67).ceil();
    final top = [for (final e in score.entries) if (seen[e.key]! >= need) e]..sort((a, b) => b.value.compareTo(a.value));
    final out = <BookHit>[];
    await Future.wait([
      for (final e in top.take(6))
        () async {
          final b = books[e.key ~/ 100000], p = e.key % 100000;
          final x = await _part('pg/${b['id']}/${p ~/ part}.json.gz');
          if (x is! Map) return;
          final text = '${(x['p'] as List)[p % part]}', v = '${(x['v'] as List)[p % part]}';
          final (words, near) = about2(text, terms, whole: b['k'] == 'h');
          if (words.isEmpty) return;
          out.add(BookHit('${b['id']}', '${b['t']}', '${b['a']}', p, v.startsWith('/') ? v.substring(1) : v, words, e.value * (0.6 + 0.4 * near)));
        }()
    ]);
    out.sort((a, b) => b.score.compareTo(a.score));
    // two places of one book that follow each other say the same thing: the second is from elsewhere
    final give = <BookHit>[];
    for (final h in out) {
      if (give.any((g) => g.id == h.id && (g.page - h.page).abs() <= 1)) continue;
      give.add(h);
      if (give.length == most) break;
    }
    return give;
  }

  static final _ends = RegExp(r'[.؟!\n]');

  /// The words of [text] about the place where [terms] stand nearest to each other, cut at the ends of sentences where
  /// there are any, and never inside an ayah; and how much of what was asked stands together there (0 to 1).
  static (String, double) about2(String text, List<String> terms, {bool whole = false}) {
    final t = text.trim();
    final at = <(int, int, int)>[];
    for (final m in RegExp('[\u0621-\u0670\u06D6-\u06ED]+').allMatches(t)) {
      final n = normalizeAr(m[0]!);
      if (n.length < 2) continue;
      final k = terms.indexOf(stem(n));
      if (k >= 0) at.add((m.start, m.end, k));
    }
    if (at.isEmpty) return ('', 0);
    const span = 520;
    var best = 0, kinds = 0, count = 0;
    for (var i = 0; i < at.length; i++) {
      final ks = <int>{};
      var c = 0;
      for (var j = i; j < at.length && at[j].$2 - at[i].$1 <= span; j++) {
        ks.add(at[j].$3);
        c++;
      }
      if (ks.length > kinds || (ks.length == kinds && c > count)) {
        best = i;
        kinds = ks.length;
        count = c;
      }
    }
    final near = kinds / terms.length;
    if (t.length <= (whole ? 1100 : 760)) return (t, near);
    var a = at[best].$1, b = math.min(t.length, a + 640);
    // back to the head of its sentence, or to a word
    final back = math.max(0, a - 220);
    final e = a == 0 ? -1 : t.lastIndexOf(_ends, a - 1);
    a = e >= back ? e + 1 : (back == 0 ? 0 : t.indexOf(' ', back) + 1);
    final f = b >= t.length ? -1 : t.lastIndexOf(_ends, b);
    if (b < t.length) b = f > at[best].$2 + 160 ? f + 1 : t.lastIndexOf(' ', b);
    // an ayah is given whole
    int count2(String s, String c) => c.allMatches(s).length;
    if (count2(t.substring(0, a), '﴿') > count2(t.substring(0, a), '﴾')) a = t.lastIndexOf('﴿', a);
    if (b < t.length && count2(t.substring(0, b), '﴿') > count2(t.substring(0, b), '﴾')) {
      final z = t.indexOf('﴾', b);
      b = z < 0 ? t.length : z + 1;
    }
    final s = t.substring(a, b).trim();
    return ('${a > 0 ? '… ' : ''}$s${b < t.length ? ' …' : ''}', near);
  }

  /// What «مختار الصحاح» says of a word: the root it stands under, and the entry as it is. Null: it is not there.
  Future<(String, String)?> word(String w) async {
    final n = normalizeAr(w).replaceAll(RegExp('[^\u0621-\u064A]'), '');
    if (n.length < 2) return null;
    final bare = n.length >= 5 && n.startsWith('ال') ? n.substring(2) : n;
    for (final k in {n, bare, 'ال$bare', stem(n)}) {
      if (k.length < 2) continue;
      final x = await _part('ix/${shard(k)}.json.gz');
      final l = (x is Map ? (x['w'] as Map)[k] : null) as List?;
      if (l == null || l.isEmpty) continue;
      // of several entries, the one whose root is in the word
      (String, String)? first;
      for (final i in l.take(4)) {
        final id = (i as num).toInt();
        final d = await _part('dict/${id ~/ ent}.json.gz');
        if (d is! List) continue;
        final e = d[id % ent] as List;
        final got = ('${e[0]}', '${e[1]}');
        first ??= got;
        final root = normalizeAr(got.$1).replaceAll(RegExp(r'[\sـ]'), '');
        var p = 0;
        for (final c in bare.split('')) {
          if (p < root.length && c == root[p]) p++;
        }
        if (p == root.length) return got;
      }
      if (first != null) return first;
    }
    return null;
  }

  // ---------------- what a question asks of the books
  static final _said = RegExp(r'(^| )(قال|قاله|يقول|ذكر|ذكره|يذكر|كلام|كلامه|راي|قول|اقوال|كتب|كتاب|شرح|فوائد|عند)( |$)');
  static final _noise = RegExp(
      r'(^| )(ماذا|ما|هل|ايش|وش|اعطني|هات|اريد|ابي|ابغي|اذكر|اذكرلي|لي|قال|قاله|يقول|ذكر|ذكره|يذكر|كلام|كلامه|راي|قول|اقوال|كتب|كتاب|شرح|الامام|الشيخ|العلامه|شيخ|الاسلام|ابن|القيم|قيم|الجوزيه|رحمه|الله|الحديث|حديث|حديثا|احاديث|الاحاديث|النبويه|النبوي|نبوي|نبويه|الشريف|الشريفه|صحيح|صحيحه|الصحيحين|البخاري|مسلم|رياض|الصالحين|ورد|وردت|جاء|رسول|الرسول|النبي|صلي|عليه|وسلم|عن|في|من|حول|بخصوص|تبيان|فضلك|لو|سمحت|عند|بها|فيها)(?= |$)');

  /// The kinds of books a question asks for by name, and what it asks them about; null: it names none.
  static (String, String)? askedOf(String q) {
    final n = normalizeAr(q.replaceAll(RegExp(r'[.،,!؟?~:؛«»"()\[\]]+'), ' ')).replaceAll(RegExp(r'\s+'), ' ').trim();
    final qayyim = n.contains('ابن القيم') || n.contains('ابن قيم');
    final hadith = RegExp(r'(^| )(حديث|احاديث|حديثا|الاحاديث)( |$)|(ماذا|ما) قال (النبي|الرسول|رسول الله)|(صحيح البخاري|صحيح مسلم|رياض الصالحين|الصحيحين)').hasMatch(n);
    if (!qayyim && !hadith) return null;
    if (qayyim && !_said.hasMatch(n.replaceAll(RegExp('ابن (ال)?قيم'), ''))) return null;
    var s = ' $n ';
    for (var i = 0; i < 4; i++) {
      s = s.replaceAll(_noise, ' ');
    }
    return (qayyim ? 'q' : 'h', s.replaceAll(RegExp(r'\s+'), ' ').trim());
  }

  /// The sheikhs whose books are not here: nothing is given in their name.
  static String? notHere(String q) {
    final n = ' ${normalizeAr(q)} ';
    for (final (k, name) in const [('عثيمين', 'الشيخ ابن عثيمين'), ('ابن تيميه', 'شيخ الإسلام ابن تيمية'), ('ابن باز', 'الشيخ ابن باز'), ('الالباني', 'الشيخ الألباني'), ('الفوزان', 'الشيخ الفوزان'), ('ابن رجب', 'ابن رجب'), ('ابن الجوزي ', 'ابن الجوزي')]) {
      if (n.contains(k) && RegExp(r'(قال|يقول|ذكر|كلام|راي|قول|اقوال|شرح|فتوي|افتي|كتب|كتاب|تفسير)').hasMatch(n.replaceAll(k, ''))) return name;
    }
    return null;
  }

  static final _lang = RegExp(r'(في اللغه|لغه|لغويا|في المعجم|المعجم|معجم|القاموس|قاموس|مختار الصحاح)');

  /// The word a question asks the dictionary of; null: it does not ask it.
  static String? askedWord(String q) {
    final n = normalizeAr(q.replaceAll(RegExp(r'[.،,!؟?~:؛«»"()\[\]]+'), ' ')).replaceAll(RegExp(r'\s+'), ' ').trim();
    if (!_lang.hasMatch(n) || n.split(' ').length > 9 || n.contains('لغه التطبيق') || n.contains('اللغه العربيه')) return null;
    final w = n
        .replaceAll(_lang, ' ')
        .split(' ')
        .where((x) => x.isNotEmpty && !const {'ما', 'ماذا', 'معني', 'معناها', 'معنا', 'كلمه', 'لفظ', 'في', 'من', 'عن', 'اصل', 'ابحث', 'تعني', 'يعني', 'هو', 'هي', 'لي', 'هات', 'اعطني', 'العرب', 'عند'}.contains(x))
        .toList();
    return w.length == 1 && w.first.length > 1 ? w.first : null;
  }
}
