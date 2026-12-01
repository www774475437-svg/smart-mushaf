import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'quran.dart';
import 'surah_names.dart';

dynamic _unzip(Uint8List b) => jsonDecode(utf8.decode(GZipDecoder().decodeBytes(b)));

Future<dynamic> _asset(String name) async {
  final d = await rootBundle.load('assets/gharib/$name');
  return compute(_unzip, d.buffer.asUint8List(d.offsetInBytes, d.lengthInBytes));
}

/// One remembrance with the number of times it is said.
class Dhikr {
  final String text;
  final int count;
  const Dhikr(this.text, this.count);
}

/// One chapter of «حصن المسلم».
class DhikrCat {
  final int id;
  final String title;
  final List<Dhikr> items;
  const DhikrCat(this.id, this.title, this.items);
}

/// The remembrances of «حصن المسلم» لسعيد بن علي بن وهف القحطاني, chapter by chapter.
class AdhkarData {
  AdhkarData._();
  static final AdhkarData I = AdhkarData._();
  List<DhikrCat> cats = const [];
  Future<void>? _f;
  Future<void> load() => _f ??= _load();

  Future<void> _load() async {
    try {
      final l = await _asset('adhkar.json.gz') as List;
      final out = <DhikrCat>[];
      for (var i = 0; i < l.length; i++) {
        final m = l[i] as Map<String, dynamic>;
        out.add(DhikrCat(i, m['c'] as String, [
          for (final x in m['i'] as List) Dhikr((x as List)[0] as String, (x[1] as num).toInt()),
        ]));
      }
      cats = out;
    } catch (_) {
      _f = null;
    }
  }

  /// The chapters gathered under headings, by their place in the book.
  static const groups = <(String, List<int>)>[
    ('اليوم والليلة', [0, 1, 2, 28, 29, 30]),
    ('الوضوء والمسجد والمنزل', [3, 4, 5, 6, 7, 8, 9, 10, 11, 12]),
    ('اللباس', [13, 14, 15, 16]),
    ('الصلاة', [17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 31, 32]),
    ('الهمّ والكرب والخوف', [33, 34, 35, 36, 37, 38, 39, 40, 41, 42, 43, 44, 45]),
    ('الأهل والأولاد', [46, 47, 78, 79, 80]),
    ('المرض والموت', [48, 49, 50, 51, 52, 53, 54, 55, 56, 57, 58, 59]),
    ('الريح والمطر والهلال', [60, 61, 62, 63, 64, 65, 66]),
    ('الطعام والصيام', [67, 68, 69, 70, 71, 72, 73, 74, 75]),
    ('السفر والركوب', [94, 95, 96, 97, 98, 99, 100, 101, 102, 103, 104]),
    ('الحج والعمرة', [114, 115, 116, 117, 118, 119, 120]),
    ('آداب ومعاملات', [76, 77, 81, 82, 83, 84, 85, 86, 88, 89, 90, 92, 107, 108, 111, 112, 113]),
    ('متفرقات', [87, 91, 93, 105, 109, 110, 121, 122, 123, 124, 125, 126, 127]),
    ('الاستغفار والتسبيح والصلاة على النبي ﷺ', [128, 129, 130, 106, 131]),
  ];

  /// Chapters of supplications from the Sunnah, for the page of supplications.
  static const sunnahDuas = <int>[33, 34, 40, 42, 43, 45, 52, 27, 25, 31, 128, 39, 44, 91, 48, 95];
}

/// One of the Names with its explanation.
class NameOfAllah {
  final String name, plain, meaning, explanation;
  final List<List<String>> quran, hadith;
  const NameOfAllah(this.name, this.plain, this.meaning, this.explanation, this.quran, this.hadith);
}

/// «شرح أسماء الله الحسنى في ضوء الكتاب والسنة» لسعيد بن علي بن وهف القحطاني.
class AsmaData {
  AsmaData._();
  static final AsmaData I = AsmaData._();
  List<NameOfAllah> names = const [];
  Future<void>? _f;
  Future<void> load() => _f ??= _load();

  Future<void> _load() async {
    try {
      final l = await _asset('asma.json.gz') as List;
      List<List<String>> ev(dynamic v) => [
            for (final e in (v as List? ?? const [])) [((e as List)[0] ?? '').toString(), (e[1] ?? '').toString()],
          ];
      names = [
        for (final x in l)
          NameOfAllah((x as Map)['n'] as String, x['p'] as String, x['m'] as String, x['e'] as String, ev(x['q']), ev(x['h'])),
      ];
    } catch (_) {
      _f = null;
    }
  }
}

/// A page of the printed book: its volume and number, its paragraphs and its footnotes.
/// A paragraph that begins with U+0001 is a chapter heading.
class FiqhPage {
  final int vol, no;
  final List<String> paras, notes;
  const FiqhPage(this.vol, this.no, this.paras, this.notes);
}

class FiqhChapter {
  final String title;
  final bool volume;
  final int page;
  const FiqhChapter(this.title, this.volume, this.page);
}

/// «فقه الأدعية والأذكار» لعبد الرزاق بن عبد المحسن البدر، كاملًا بترقيم المطبوع.
class FiqhBook {
  FiqhBook._();
  static final FiqhBook I = FiqhBook._();
  String title = 'فقه الأدعية والأذكار', author = 'عبد الرزاق بن عبد المحسن البدر', info = '';
  List<FiqhChapter> toc = const [];
  List<FiqhPage> pages = const [];
  Future<void>? _f;
  Future<void> load() => _f ??= _load();

  Future<void> _load() async {
    try {
      final m = await _asset('fiqh_adhkar.json.gz') as Map<String, dynamic>;
      info = (m['info'] ?? '') as String;
      toc = [
        for (final t in m['toc'] as List) FiqhChapter((t as List)[0] as String, t[1] == 0, (t[2] as num).toInt()),
      ];
      pages = [
        for (final p in m['pages'] as List)
          FiqhPage(((p as List)[0] as num).toInt(), (p[1] as num).toInt(), List<String>.from(p[2] as List), List<String>.from(p[3] as List)),
      ];
    } catch (_) {
      _f = null;
    }
  }

  /// The chapter a page belongs to.
  String chapterOf(int page) {
    var t = '';
    for (final c in toc) {
      if (c.volume) continue;
      if (c.page > page) break;
      t = c.title;
    }
    return t;
  }

  /// The first chapter whose title holds [part]; -1 when none.
  int pageOfChapter(String part) {
    for (final c in toc) {
      if (!c.volume && c.title.contains(part)) return c.page;
    }
    return -1;
  }
}

/// A supplication of the Quran: the ayahs it runs over and the word it starts from.
class QuranDua {
  final int s, from, to;
  final String mark;
  final int nth;
  const QuranDua(this.s, this.from, this.to, this.mark, [this.nth = 1]);
}

const quranDuas = <QuranDua>[
  QuranDua(2, 127, 128, 'ربنا'),
  QuranDua(2, 201, 201, 'ربنا'),
  QuranDua(2, 250, 250, 'ربنا'),
  QuranDua(2, 285, 285, 'سمعنا'),
  QuranDua(2, 286, 286, 'ربنا'),
  QuranDua(3, 8, 9, 'ربنا'),
  QuranDua(3, 16, 16, 'ربنا'),
  QuranDua(3, 38, 38, 'رب'),
  QuranDua(3, 53, 53, 'ربنا'),
  QuranDua(3, 147, 147, 'ربنا'),
  QuranDua(3, 191, 194, 'ربنا'),
  QuranDua(4, 75, 75, 'ربنا'),
  QuranDua(5, 83, 83, 'ربنا'),
  QuranDua(7, 23, 23, 'ربنا'),
  QuranDua(7, 47, 47, 'ربنا'),
  QuranDua(7, 89, 89, 'ربنا', 3),
  QuranDua(7, 126, 126, 'ربنا', 2),
  QuranDua(7, 151, 151, 'رب'),
  QuranDua(10, 85, 86, 'ربنا'),
  QuranDua(11, 47, 47, 'رب'),
  QuranDua(12, 101, 101, 'فاطر'),
  QuranDua(14, 35, 35, 'رب'),
  QuranDua(14, 40, 41, 'رب'),
  QuranDua(17, 24, 24, 'رب'),
  QuranDua(17, 80, 80, 'رب'),
  QuranDua(18, 10, 10, 'ربنا'),
  QuranDua(20, 25, 28, 'رب'),
  QuranDua(20, 114, 114, 'رب'),
  QuranDua(21, 83, 83, 'اني'),
  QuranDua(21, 87, 87, 'لا'),
  QuranDua(21, 89, 89, 'رب'),
  QuranDua(23, 29, 29, 'رب'),
  QuranDua(23, 97, 98, 'رب'),
  QuranDua(23, 109, 109, 'ربنا'),
  QuranDua(23, 118, 118, 'رب'),
  QuranDua(25, 65, 65, 'ربنا'),
  QuranDua(25, 74, 74, 'ربنا'),
  QuranDua(26, 83, 85, 'رب'),
  QuranDua(27, 19, 19, 'رب'),
  QuranDua(28, 21, 21, 'رب'),
  QuranDua(28, 24, 24, 'رب'),
  QuranDua(29, 30, 30, 'رب'),
  QuranDua(37, 100, 100, 'رب'),
  QuranDua(46, 15, 15, 'رب'),
  QuranDua(59, 10, 10, 'ربنا'),
  QuranDua(60, 4, 5, 'ربنا'),
  QuranDua(66, 8, 8, 'ربنا'),
  QuranDua(66, 11, 11, 'رب'),
  QuranDua(71, 28, 28, 'رب'),
];

final RegExp _marks = RegExp('[\u064B-\u065F\u0670\u06D6-\u06ED\u0640]');
final RegExp _alefs = RegExp('[\u0671\u0623\u0625\u0622]');

String _bare(String w) => w.replaceAll(_marks, '').replaceAll(_alefs, '\u0627').replaceAll('\u0649', '\u064A');

/// The words of the supplication exactly as they stand in the mushaf, from its first word to the end of its ayahs.
/// Empty when the ayah cannot be found or the first word is not where it is expected: nothing is shown then.
String quranDuaText(QuranDua d) {
  final q = QuranData.I;
  if (!q.loaded || d.s < 1 || d.s > 114) return '';
  final g0 = q.surahStart[d.s] + d.from - 1;
  if (g0 < 0 || g0 >= q.ayahs.length || q.ayahs[g0].s != d.s || q.ayahs[g0].a != d.from) return '';
  final w = q.ayahs[g0].text.split(' ');
  var k = 0, at = -1;
  for (var i = 0; i < w.length; i++) {
    if (_bare(w[i]) == d.mark) {
      k++;
      if (k == d.nth) {
        at = i;
        break;
      }
    }
  }
  if (at < 0) return '';
  final b = StringBuffer(w.sublist(at).join(' '));
  for (var a = d.from + 1; a <= d.to; a++) {
    final g = g0 + (a - d.from);
    if (g >= q.ayahs.length || q.ayahs[g].s != d.s) break;
    b.write(' ۝ ');
    b.write(q.ayahs[g].text);
  }
  return b.toString();
}

int quranDuaG(QuranDua d) => QuranData.I.surahStart[d.s] + d.from - 1;

String quranDuaRef(QuranDua d) =>
    'سورة ${surahName(d.s)}: ${d.from == d.to ? toArabicDigits(d.from) : '${toArabicDigits(d.from)}–${toArabicDigits(d.to)}'}';

String toArabicDigits(int n) {
  const d = '٠١٢٣٤٥٦٧٨٩';
  return n.toString().split('').map((c) {
    final i = c.codeUnitAt(0) - 48;
    return i >= 0 && i <= 9 ? d[i] : c;
  }).join();
}

const hijriMonths = [
  'محرّم',
  'صفر',
  'ربيع الأول',
  'ربيع الآخر',
  'جمادى الأولى',
  'جمادى الآخرة',
  'رجب',
  'شعبان',
  'رمضان',
  'شوّال',
  'ذو القعدة',
  'ذو الحجة',
];

/// The Hijri date by reckoning (year, month, day). It can differ from the sighting by a day,
/// so the page lets the reader move it a day forward or back.
int _fd(int a, int b) => (a / b).floor();

(int, int, int) hijriOf(DateTime date, [int shift = 0]) {
  final dt = DateTime(date.year, date.month, date.day + shift);
  var y = dt.year, m = dt.month;
  final d = dt.day;
  if (m < 3) {
    y -= 1;
    m += 12;
  }
  final a = _fd(y, 100);
  final b = 2 - a + _fd(a, 4);
  final jd = (365.25 * (y + 4716)).floor() + (30.6001 * (m + 1)).floor() + d + b - 1524;
  var l = jd - 1948440 + 10632;
  final n = _fd(l - 1, 10631);
  l = l - 10631 * n + 354;
  final j = _fd(10985 - l, 5316) * _fd(50 * l, 17719) + _fd(l, 5670) * _fd(43 * l, 15238);
  l = l - _fd(30 - j, 15) * _fd(17719 * j, 50) - _fd(j, 16) * _fd(15238 * j, 43) + 29;
  final mm = _fd(24 * l, 709);
  final dd = l - _fd(709 * mm, 24);
  final yy = 30 * n + j - 30;
  return (yy, mm, dd);
}
