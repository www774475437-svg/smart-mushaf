import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'quran.dart';
import 'surah_names.dart';
import 'tafsir.dart' show kLibraryUrl;

/// The library's sections, in the order they are shown.
const kKutubSections = <String, String>{
  'hadith': 'الحديث',
  'fadail': 'فضائل القرآن وآداب حملته',
  'usul': 'أصول التفسير',
  'tajweed': 'التجويد',
  'asbab': 'أسباب النزول',
  'lugha': 'غريب القرآن',
  'qayyim': 'كتب ابن القيم',
  'mujam': 'المعاجم',
};

/// Books moved to an edition that belongs to no one today (صحيح مسلم to the old Istanbul print,
/// رياض الصالحين to Dr. Maher al-Fahl's edition, which he gave freely): what was kept from the old copy
/// opens in the new one.
const Map<String, String> kKitabMoved = {'muslim': 'muslim2', 'riyad': 'riyad2'};

/// Where words stand in a book: the page that holds them, found by their letters alone
/// (no marks, no spaces), so a quotation from another edition still finds its page.
int? kitabPageOf(Kitab k, String words) {
  String bare(String s) => s.replaceAll(RegExp(r'[^\u0621-\u063A\u0641-\u064A]'), '');
  final w = bare(words);
  if (w.length < 12) return null;
  final key = w.substring(0, w.length.clamp(0, 40));
  for (var i = 0; i < k.pages.length; i++) {
    if (bare(k.pages[i]).contains(key)) return i;
  }
  return null;
}

/// «الصحيح المسند من أسباب النزول» للوادعي: the app already carries its narrations under their ayahs,
/// so it is read as a book from that same copy (nothing is downloaded, nothing is kept twice).
const kAsbabBook = 'asbab_wadii';
const kAsbabTitle = 'الصحيح المسند من أسباب النزول';
const kAsbabAuthor = 'مقبل بن هادي الوادعي';

class KitabInfo {
  final String id, sec, title, author;
  final int pages, kb;

  /// The book's printed copy, one file a volume, on the publisher's own server (may be empty).
  final List<String> pdf;
  const KitabInfo(this.id, this.sec, this.title, this.author, this.pages, this.kb, [this.pdf = const []]);
  factory KitabInfo.of(Map m) => KitabInfo('${m['id']}', '${m['sec']}', '${m['t']}', '${m['a']}', (m['pages'] as num).toInt(), (m['kb'] as num).toInt(),
      [for (final u in (m['pdf'] as List?) ?? const []) '$u']);
}

class Kitab {
  final String title, author, info;
  final List<String> pages, vols;

  /// title, level, page
  final List<(String, int, int)> heads;
  Kitab(this.title, this.author, this.info, this.pages, this.vols, this.heads);

  /// The chapter a page belongs to.
  String chapterOf(int p) {
    var t = title;
    for (final h in heads) {
      if (h.$3 > p) break;
      if (h.$2 <= 2) t = h.$1;
    }
    return t;
  }
}

/// A place in a book that a search found.
class KitabHit {
  final String id;
  final Kitab book;
  final int page;
  final String words;
  const KitabHit(this.id, this.book, this.page, this.words);
}

/// The pages that hold [q] (its letters alone), each with the words about it as the book writes them.
List<(int, String)> _findPages((List<String>, String, int) a) {
  final (pages, q, most) = a;
  final out = <(int, String)>[];
  for (var i = 0; i < pages.length && out.length < most; i++) {
    if (!normalizeAr(pages[i]).contains(q)) continue;
    // the line that holds it, cut about the place
    final line = pages[i].split('\n').firstWhere((l) => normalizeAr(l).contains(q), orElse: () => pages[i]);
    out.add((i, wordsAbout(line, q)));
  }
  return out;
}

/// Opened away from the page (in compute): unpacked, read, and its pages cleaned of their source's marks there too.
/// The cleaning of a long book's thousands of pages used to run on the page itself after the reading, and held a weak
/// phone still for seconds as the book opened (told among the faults as «تجمّد» in KitabScreen, 2027-01-02).
Map<String, dynamic> _decode(Uint8List b) {
  final m = jsonDecode(utf8.decode(GZipDecoder().decodeBytes(b))) as Map<String, dynamic>;
  m['p'] = [for (final x in m['p'] as List) bookPlain('$x')];
  return m;
}

final _bookImg = RegExp(r"\|?<img\b[^>]*>\|?");
final _bookTag = RegExp(r"</?(?:span|a|p|hadeeth)\b[^>]*>|<hadeeth-\d+>");

/// A page of a book as it is read: the marks its source left around names, headings and hadiths
/// (`<a …>`, `<span …>`, `<hadeeth-9>`) are no part of the book's words and are taken out.
String bookPlain(String s) {
  if (!s.contains('<')) return s;
  return s
      .replaceAll(_bookImg, '')
      .replaceAll(RegExp(r'<hr\s*/?>'), '\n')
      .replaceAll(_bookTag, '')
      .replaceAllMapped(RegExp(r' +([،؛:.])'), (m) => m[1]!)
      .replaceAll(RegExp(r'[ \t]{2,}'), ' ')
      .replaceAll(RegExp(r' *\n *'), '\n');
}

/// The books are not inside the app: they are fetched from the project's library files when he
/// downloads one, and then stay on the phone.
class Kutub extends ChangeNotifier {
  Kutub._();
  static final Kutub I = Kutub._();

  List<KitabInfo> list = [];
  Set<String> have = {};
  final Map<String, double> busy = {};
  final Map<String, Kitab> _open = {};
  String _last = '';

  /// The phone's memory is short: the books opened before the last one are let go (a long book is many megabytes
  /// once read), and are read again from their files when opened.
  void letGo() => _open.removeWhere((k, _) => k != _last);
  final Map<String, Uint8List> _web = {};
  bool loading = false;
  String? error;

  /// Notes he wrote on a book's page: "book|page" -> text.
  Map<String, String> notes = {};
  SharedPreferences? _p;

  String _url(String f) => '$kLibraryUrl/books/$f';

  Future<String> _dir() async {
    final d = Directory('${(await getApplicationDocumentsDirectory()).path}/kutub');
    if (!await d.exists()) await d.create(recursive: true);
    return d.path;
  }

  Future<void> load() async {
    if (loading) return;
    loading = true;
    error = null;
    // pages ask for this while they are being put up: what listens is told after that, never in the middle of it
    await Future<void>.value();
    final p = _p ??= await SharedPreferences.getInstance();
    have = (p.getStringList('kutubHave') ?? const []).toSet();
    try {
      notes = Map<String, String>.from(jsonDecode(p.getString('kutubNotes') ?? '{}') as Map);
    } catch (_) {}
    try {
      final cached = p.getString('kutubIndex');
      if (cached != null) list = [for (final m in jsonDecode(cached) as List) KitabInfo.of(m as Map)];
      notifyListeners();
      final r = await http.get(Uri.parse(_url('index.json'))).timeout(const Duration(seconds: 20));
      if (r.statusCode == 200) {
        final body = utf8.decode(r.bodyBytes);
        list = [for (final m in jsonDecode(body) as List) KitabInfo.of(m as Map)];
        p.setString('kutubIndex', body);
      } else if (list.isEmpty) {
        error = 'تعذّر جلب قائمة الكتب';
      }
    } catch (_) {
      if (list.isEmpty) error = 'تعذّر جلب قائمة الكتب. تأكد من الاتصال.';
    }
    loading = false;
    notifyListeners();
  }

  /// Opens the phone's store of notes without fetching the list of books.
  Future<void> ensure() async {
    if (_p != null) return;
    final p = _p = await SharedPreferences.getInstance();
    try {
      notes = Map<String, String>.from(jsonDecode(p.getString('kutubNotes') ?? '{}') as Map);
    } catch (_) {}
    notifyListeners();
  }

  void _saveHave() => _p?.setStringList('kutubHave', have.toList());

  Future<bool> download(KitabInfo b) async {
    if (busy.containsKey(b.id)) return false;
    busy[b.id] = 0;
    notifyListeners();
    try {
      final req = http.Request('GET', Uri.parse(_url('${b.id}.json.gz')));
      final res = await http.Client().send(req).timeout(const Duration(seconds: 30));
      if (res.statusCode != 200) throw Exception('${res.statusCode}');
      final total = res.contentLength ?? b.kb * 1024;
      final bytes = <int>[];
      await for (final c in res.stream) {
        bytes.addAll(c);
        busy[b.id] = total > 0 ? (bytes.length / total).clamp(0, 1).toDouble() : 0;
        notifyListeners();
      }
      final data = Uint8List.fromList(bytes);
      if (kIsWeb) {
        _web[b.id] = data;
      } else {
        await File('${await _dir()}/${b.id}.json.gz').writeAsBytes(data, flush: true);
      }
      have.add(b.id);
      _saveHave();
      return true;
    } catch (_) {
      return false;
    } finally {
      busy.remove(b.id);
      notifyListeners();
    }
  }

  /// The book's file is leaving the phone from the storage page.
  void forget(String id) {
    if (!have.remove(id)) return;
    _open.remove(id);
    _saveHave();
    notifyListeners();
  }

  Future<void> remove(KitabInfo b) async {
    have.remove(b.id);
    _open.remove(b.id);
    _web.remove(b.id);
    _saveHave();
    if (!kIsWeb) {
      try {
        await File('${await _dir()}/${b.id}.json.gz').delete();
      } catch (_) {}
    }
    notifyListeners();
  }

  /// The book of أسباب النزول, made of what the app holds: a page for every place, in the order of the
  /// mushaf as the book itself is ordered, and a heading at the first place of every surah.
  Kitab _asbab() {
    final q = QuranData.I;
    final gs = q.asbab.keys.toList()..sort();
    final heads = <(String, int, int)>[];
    var surah = 0;
    for (var i = 0; i < gs.length; i++) {
      final s = q.ayahs[gs[i]].s;
      if (s != surah) {
        surah = s;
        heads.add(('سورة ${surahName(s)}', 1, i));
      }
    }
    return Kitab(
      kAsbabTitle,
      kAsbabAuthor,
      'الكتاب: $kAsbabTitle\nالمؤلف: الشيخ مقبل بن هادي الوادعي رحمه الله\nمرتّب على سور المصحف وآياته كما رتّبه مؤلفه، وهو النص نفسه الذي يظهر تحت الآيات في المصحف.',
      [for (final g in gs) q.asbab[g]!],
      const [],
      heads,
    );
  }

  /// Where the books on this phone speak of what is searched: the book, its page, and the words about it.
  ///
  /// [alive] says whether the answer is still wanted: a search left behind by the next letter stops before its next
  /// book. Every book is handed whole to a helper to be searched, and with a book of eleven thousand pages a search
  /// for each letter typed, all running at once, froze weak phones for seconds and filled their memory (seen on
  /// 2026.12.95 and 2026.12.100 in the search page).
  Future<List<KitabHit>> findInside(String query, {int each = 40, bool Function()? alive}) async {
    final n = normalizeAr(query);
    if (n.length < 3) return const [];
    final out = <KitabHit>[];
    final ids = [kAsbabBook, for (final b in list) if (have.contains(b.id)) b.id];
    for (final id in ids) {
      if (alive != null && !alive()) return out;
      try {
        final k = await open(id);
        if (k == null) continue;
        for (final (p, words) in await compute(_findPages, (k.pages, n, each))) {
          out.add(KitabHit(id, k, p, words));
        }
      } catch (_) {}
    }
    return out;
  }

  Future<Kitab?> open(String id) async {
    if (id == kAsbabBook) {
      await ensure();
      if (QuranData.I.asbab.isEmpty) return null;
      return _open[id] ??= _asbab();
    }
    final moved = kKitabMoved[id];
    if (moved != null && !have.contains(id)) return open(moved);
    _last = id;
    final hit = _open[id];
    if (hit != null) return hit;
    Uint8List? b;
    if (kIsWeb) {
      b = _web[id];
    } else {
      final f = File('${await _dir()}/$id.json.gz');
      if (await f.exists()) b = await f.readAsBytes();
    }
    if (b == null) {
      have.remove(id);
      _saveHave();
      return null;
    }
    final m = await compute(_decode, b);
    final k = Kitab(
      '${m['t']}',
      '${m['a']}',
      '${m['info'] ?? ''}',
      List<String>.from(m['p'] as List),
      List<String>.from(m['v'] as List? ?? const []),
      [for (final h in (m['h'] as List)) ('${(h as List)[0]}', (h[1] as num).toInt(), (h[2] as num).toInt())],
    );
    return _open[id] = k;
  }

  /// Where he stopped in each book.
  int lastPage(String id) => _p?.getInt('kutubAt_$id') ?? 0;
  void setLast(String id, int p) => _p?.setInt('kutubAt_$id', p);

  String? noteOf(String id, int p) => notes['$id|$p'];

  void setNote(String id, int p, String text) {
    if (text.trim().isEmpty) {
      notes.remove('$id|$p');
    } else {
      notes['$id|$p'] = text.trim();
    }
    _p?.setString('kutubNotes', jsonEncode(notes));
    notifyListeners();
  }

  KitabInfo? info(String id) {
    if (id == kAsbabBook) return KitabInfo(kAsbabBook, 'asbab', kAsbabTitle, kAsbabAuthor, QuranData.I.asbab.length, 0);
    for (final b in list) {
      if (b.id == id) return b;
    }
    return null;
  }
}
