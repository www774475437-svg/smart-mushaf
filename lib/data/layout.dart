import '../services/quiet_fonts.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'quran.dart';
import 'riwaya.dart';
import '../services/settings.dart';

class LWord {
  final int g;
  final String t;
  final bool end;

  /// Glyph code in the page font (empty when page fonts are not bundled).
  final String c;
  const LWord(this.g, this.t, this.end, this.c);
}

/// One of the 15 lines of a mushaf page.
class LLine {
  /// 'w' words, 's' surah header, 'b' basmala, '' empty.
  final String kind;
  final int surah;
  final List<LWord> words;
  const LLine(this.kind, {this.surah = 0, this.words = const []});
}

Map<String, dynamic> _decodeLayout(Uint8List b) =>
    jsonDecode(utf8.decode(GZipDecoder().decodeBytes(b))) as Map<String, dynamic>;

/// Opens a packed font back to the very same bytes it had before packing.
Uint8List _unpack(Uint8List b) =>
    kIsWeb ? Uint8List.fromList(GZipDecoder().decodeBytes(b)) : Uint8List.fromList(gzip.decode(b));

/// The font of one mushaf page. It is kept packed inside the app (the same font, only smaller to
/// store) and opened here; a build that has the plain font still works as before.
Future<ByteData> _pageFont(int page) async {
  try {
    final z = await rootBundle.load('assets/qcf/p$page.ttf.gz');
    final packed = z.buffer.asUint8List(z.offsetInBytes, z.lengthInBytes);
    // opened away from the screen's own thread, so a page turning is never held up by it
    final open = kIsWeb ? _unpack(packed) : await _FontHand.open(packed);
    return ByteData.sublistView(open);
  } catch (_) {
    return rootBundle.load('assets/qcf/p$page.ttf');
  }
}

/// The one helper that opens the packed page fonts, away from the screen's own thread. It is started once
/// and stays, so a font is opened in the few thousandths of a second its opening takes; before, a new
/// helper was started for every page and let go after it, and on a weak phone the starting took many times
/// longer than the opening itself, which is what a page waited for when the pages were turned quickly or a
/// far page was jumped to. If the helper cannot be started, or does not answer, the font is opened the
/// old way, so no page is ever left without its font.
class _FontHand {
  static SendPort? _to;
  static Future<SendPort?>? _starting;
  static bool _gone = false;
  static int _n = 0;
  static final Map<int, Completer<Uint8List>> _wait = {};

  static Future<SendPort?> _start() async {
    try {
      final from = RawReceivePort();
      final ready = Completer<SendPort?>();
      from.handler = (Object? m) {
        if (m is SendPort) {
          if (!ready.isCompleted) ready.complete(m);
          return;
        }
        if (m is! List || m.length != 2) return;
        final c = _wait.remove(m[0]);
        if (c == null || c.isCompleted) return;
        final d = m[1];
        if (d is TransferableTypedData) {
          c.complete(d.materialize().asUint8List());
        } else {
          c.completeError(StateError('font'));
        }
      };
      await Isolate.spawn(_work, from.sendPort, errorsAreFatal: false, debugName: 'page fonts');
      final to = await ready.future.timeout(const Duration(seconds: 6), onTimeout: () => null);
      if (to == null) {
        _gone = true;
        from.close();
      }
      return to;
    } catch (_) {
      _gone = true;
      return null;
    }
  }

  static void _work(SendPort back) {
    final inbox = ReceivePort();
    back.send(inbox.sendPort);
    inbox.listen((Object? m) {
      if (m is! List || m.length != 2) return;
      try {
        final packed = (m[1] as TransferableTypedData).materialize().asUint8List();
        final open = gzip.decode(packed);
        back.send([m[0], TransferableTypedData.fromList([open is Uint8List ? open : Uint8List.fromList(open)])]);
      } catch (_) {
        back.send([m[0], null]);
      }
    });
  }

  static Future<Uint8List> open(Uint8List packed) async {
    if (!_gone) {
      try {
        final to = _to ??= await (_starting ??= _start());
        if (to != null) {
          final id = _n++;
          final c = Completer<Uint8List>();
          _wait[id] = c;
          to.send([id, TransferableTypedData.fromList([packed])]);
          try {
            return await c.future.timeout(const Duration(seconds: 6));
          } catch (_) {
            _wait.remove(id);
          }
        }
      } catch (_) {}
    }
    return compute(_unpack, packed);
  }
}

/// For the tests alone: a packed font opened by the helper that stays.
@visibleForTesting
Future<Uint8List> openPackedFont(Uint8List packed) => _FontHand.open(packed);

/// The Madinah mushaf layout: which words sit on which line of each page.
class MushafLayout {
  MushafLayout._();
  static final MushafLayout I = MushafLayout._();
  bool ready = false;
  bool qcf = false;
  final Set<String> _fontLoaded = {};
  final Map<String, Future<bool>> _fontLoading = {};

  /// Which print of مصحف المدينة the pages are drawn from: 2 the print of 1421هـ (inside the app),
  /// 1 the first print of 1405هـ (its line layout inside the app, its page fonts brought from the
  /// net page by page, or all at once, and kept on the phone).
  int edition = 2;

  /// The font family of a page in the print shown now.
  String fam(int page) => famOf(page, edition);
  static String famOf(int page, int ed) => ed == 1 ? 'QCFo$page' : 'QCF$page';

  bool fontReady(int page) => _fontLoaded.contains(fam(page));

  /// Loads the printed-mushaf font of one page (each page has its own font), of the print shown
  /// now, or of [ed] when given (to have it ready before that print is shown).
  Future<bool> ensureFont(int page, {int? ed}) {
    if (!qcf || page < 1 || page > 604) return Future.value(false);
    final e = ed ?? edition;
    final f = famOf(page, e);
    if (_fontLoaded.contains(f)) return Future.value(true);
    final old = e == 1;
    return _fontLoading.putIfAbsent(f, () async {
      try {
        final Future<ByteData> data;
        if (old) {
          final b = await _oldFont(page);
          if (b == null) {
            _fontLoading.remove(f);
            return false;
          }
          data = Future.value(ByteData.sublistView(b));
        } else {
          data = _pageFont(page);
        }
        final loader = FontLoader(f)..addFont(data);
        // opened without the whole app being measured again (see TibyanBinding)
        await TibyanBinding.quietly(loader.load);
        _fontLoaded.add(f);
        return true;
      } catch (_) {
        _fontLoading.remove(f);
        return false;
      }
    });
  }

  static const _oldBases = [
    'https://raw.githubusercontent.com/quran/quran.com-frontend-next/production/public/fonts/quran/hafs/v1/ttf/p%d.ttf',
    'https://static.qurancdn.com/fonts/quran/hafs/v1/ttf/p%d.ttf',
    'https://verses.quran.foundation/fonts/quran/hafs/v1/ttf/p%d.ttf',
  ];

  Future<Directory> _oldDir() async => Directory('${(await getApplicationDocumentsDirectory()).path}/qcf1405');

  /// The font of a page of the 1405 print: from the phone if it was brought before, else from the net.
  Future<Uint8List?> _oldFont(int page, {bool keepOnly = false}) async {
    if (kIsWeb) return null;
    try {
      final dir = await _oldDir();
      final z = File('${dir.path}/p$page.ttf.gz');
      if (await z.exists() && await z.length() > 5000) {
        if (keepOnly) return Uint8List(0);
        try {
          return _unpack(await z.readAsBytes());
        } catch (_) {}
      }
      for (final b in _oldBases) {
        try {
          final r = await http.get(Uri.parse(b.replaceFirst('%d', '$page'))).timeout(const Duration(seconds: 25));
          if (r.statusCode == 200 && r.bodyBytes.length > 20000) {
            await dir.create(recursive: true);
            await z.writeAsBytes(gzip.encode(r.bodyBytes), flush: true);
            return r.bodyBytes;
          }
        } catch (_) {}
      }
    } catch (_) {}
    return null;
  }

  /// How many pages of the 1405 print are on the phone.
  Future<int> oldPagesHere() async {
    if (kIsWeb) return 0;
    try {
      final dir = await _oldDir();
      if (!await dir.exists()) return 0;
      return dir.listSync().whereType<File>().where((f) => f.path.endsWith('.ttf.gz')).length;
    } catch (_) {
      return 0;
    }
  }

  /// Brings every page of the 1405 print to the phone, a few at a time; [onPage] counts them.
  Future<bool> downloadOld(void Function(int done) onPage, {bool Function()? stop}) async {
    var done = 0, failed = 0;
    final pages = [for (var p = 1; p <= 604; p++) p];
    while (pages.isNotEmpty) {
      if (stop?.call() ?? false) return false;
      final part = pages.take(6).toList();
      pages.removeRange(0, part.length);
      final r = await Future.wait([for (final p in part) _oldFont(p, keepOnly: true)]);
      for (final x in r) {
        if (x == null) {
          failed++;
        } else {
          done++;
        }
      }
      onPage(done);
    }
    return failed == 0;
  }

  /// Removes the 1405 print's pages from the phone.
  Future<void> removeOld() async {
    try {
      final dir = await _oldDir();
      if (await dir.exists()) await dir.delete(recursive: true);
    } catch (_) {}
  }
  // The same pages with the tajweed colours: the King Fahd Complex coloured fonts, one per page,
  // brought when first asked for and kept on the device. Their words carry the same codes as the
  // plain page font, so a page only changes its font to take the colours.
  final Set<String> _tajLoaded = {};
  final Map<String, Future<bool>> _tajLoading = {};
  final Map<String, DateTime> _tajFail = {};
  static const _tajBases = [
    'https://raw.githubusercontent.com/quran/quran.com-frontend-next/production/public/fonts/quran/hafs/v4/colrv1/ttf/p%d.ttf',
    'https://verses.quran.foundation/fonts/quran/hafs/v4/colrv1/ttf/p%d.ttf',
    'https://static.qurancdn.com/fonts/quran/hafs/v4/colrv1/ttf/p%d.ttf',
  ];

  String tajFamily(int page, bool night) => night ? 'QCTN$page' : 'QCT$page';
  bool tajReady(int page, bool night) => _tajLoaded.contains(tajFamily(page, night));

  Future<bool> ensureTaj(int page, bool night) {
    // the coloured fonts are those of the 1421 print only
    if (!qcf || qcfVersion != 2 || edition == 1 || page < 1 || page > 604) return Future.value(false);
    final fam = tajFamily(page, night);
    if (_tajLoaded.contains(fam)) return Future.value(true);
    // off the net: do not ask again at every redraw
    final failed = _tajFail[fam];
    if (failed != null && DateTime.now().difference(failed).inSeconds < 25) return Future.value(false);
    return _tajLoading.putIfAbsent(fam, () async {
      try {
        final dir = Directory('${(await getApplicationDocumentsDirectory()).path}/tajweed');
        // kept packed on the device (the same font in less space); a font kept plain by an
        // earlier version is packed the first time it is opened again
        final z = File('${dir.path}/p$page.ttf.gz');
        final f = File('${dir.path}/p$page.ttf');
        Uint8List? bytes;
        if (await z.exists() && await z.length() > 5000) {
          try {
            bytes = _unpack(await z.readAsBytes());
          } catch (_) {
            bytes = null;
          }
        }
        if (bytes == null && await f.exists() && await f.length() > 20000) {
          bytes = await f.readAsBytes();
          try {
            await z.writeAsBytes(gzip.encode(bytes), flush: true);
            await f.delete();
          } catch (_) {}
        }
        if (bytes == null) {
          for (final b in _tajBases) {
            try {
              final r = await http.get(Uri.parse(b.replaceFirst('%d', '$page'))).timeout(const Duration(seconds: 20));
              if (r.statusCode == 200 && r.bodyBytes.length > 20000) {
                bytes = r.bodyBytes;
                await dir.create(recursive: true);
                await z.writeAsBytes(gzip.encode(bytes), flush: true);
                break;
              }
            } catch (_) {}
          }
        }
        if (bytes == null) {
          _tajLoading.remove(fam);
          _tajFail[fam] = DateTime.now();
          return false;
        }
        final data = _tune(bytes, night);
        final loader = FontLoader(fam)..addFont(Future.value(ByteData.sublistView(data)));
        await TibyanBinding.quietly(loader.load);
        _tajLoaded.add(fam);
        return true;
      } catch (_) {
        _tajLoading.remove(fam);
        return false;
      }
    });
  }

  /// The font draws with its first palette (black letters). For the night page its own second
  /// palette (white letters, the same tajweed colours tuned for a dark page) is copied over the first.
  /// By day the ayah marks take the mushaf's gold instead of the font's pink. In both, the thin
  /// guide frames the font carries around some small marks (its fifteenth colour) are made clear.
  static Uint8List _tune(Uint8List src, bool night) {
    final b = Uint8List.fromList(src);
    final d = ByteData.sublistView(b);
    try {
      final n = d.getUint16(4);
      for (var i = 0; i < n; i++) {
        final o = 12 + i * 16;
        if (String.fromCharCodes(b.sublist(o, o + 4)) != 'CPAL') continue;
        final t = d.getUint32(o + 8);
        final per = d.getUint16(t + 2), pals = d.getUint16(t + 4);
        final recs = t + d.getUint32(t + 8);
        final p0 = recs + d.getUint16(t + 12) * 4;
        if (night && pals >= 2) {
          final p1 = recs + d.getUint16(t + 14) * 4;
          for (var k = 0; k < per * 4; k++) {
            b[p0 + k] = b[p1 + k];
          }
        }
        void put(int idx, int r, int g, int bl) {
          if (idx >= per) return;
          b[p0 + idx * 4] = bl;
          b[p0 + idx * 4 + 1] = g;
          b[p0 + idx * 4 + 2] = r;
        }

        if (!night) {
          put(10, 138, 94, 36);
          put(11, 165, 128, 58);
          put(12, 247, 240, 222);
        }
        if (per > 14) b[p0 + 14 * 4 + 3] = 0;
        return b;
      }
    } catch (_) {}
    return b;
  }

  /// Loads the fonts of the pages around [page] one after another, while the reader is still.
  Future<void> preload(int page) async {
    for (final p in [page, page + 1, page - 1, page + 2, page + 3, page - 2]) {
      await ensureFont(p);
    }
  }

  String basmala = '';

  /// The calligraphic basmala as glyphs of the page-1 font, of each print.
  String _bg2 = '', _bg1 = '';
  String get basmalaGlyphs => edition == 1 && _bg1.isNotEmpty ? _bg1 : _bg2;
  int qcfVersion = 0;
  final List<List<LLine>> _pages2 = [], _pages1 = [];

  /// The pages of the print shown now.
  /// The pages the open mushaf shows: those of the reading chosen, or of حفص in the print chosen.
  List<List<LLine>> get pages => _pagesRw.length == 604 ? _pagesRw : hafsPages;

  /// The pages of حفص whatever the reading shown: what is recited, filmed and quoted is written from them.
  List<List<LLine>> get hafsPages => edition == 1 && _pages1.length == 604 ? _pages1 : _pages2;

  // ---- another reading in the mushaf's own place ----
  List<List<LLine>> _pagesRw = const [];
  String rwId = 'hafs', rwFamily = '', rwBasmala = '';

  /// True while the mushaf shows a reading other than حفص.
  bool get riwayaOn => _pagesRw.length == 604;

  /// The page fonts of مصحف المدينة write حفص alone: another reading is written in its own font.
  bool get glyphsShown => qcf && !riwayaOn;

  /// The font the page's words are written in when they are not the glyphs of the page fonts.
  String get textFamily => riwayaOn ? rwFamily : 'UthmanicHafs';

  /// Puts the reading [id] in the mushaf's place (حفص takes it back). The reading has to be on the
  /// phone already; false when it could not be opened, and the mushaf stays as it was.
  Future<bool> setRiwaya(String id) async {
    if (id == 'hafs') {
      if (_pagesRw.isEmpty) return true;
      _pagesRw = const [];
      rwId = 'hafs';
      if (qcf) ensureFont(1);
      return true;
    }
    if (!ready) return false;
    try {
      return showBook(await RiwayaService.I.book(id));
    } catch (_) {
      return false;
    }
  }

  /// The pages of a reading already read from its files take the mushaf's place.
  bool showBook(RiwayaBook b) {
    final out = <List<LLine>>[];
    for (var p = 0; p < b.pages.length; p++) {
      final ls = <LLine>[];
      for (final l in b.pages[p]) {
        // the two opening pages keep only their own lines, set as the printed opening is
        if (l.kind.isEmpty && p < 2) continue;
        ls.add(LLine(l.kind, surah: l.surah, words: [for (final w in l.words) LWord(w.$4, w.$2, w.$3, '')]));
      }
      // in شعبة، البزي and قنبل the basmala of الفاتحة is its first ayah, and their pages came with a
      // second basmala where the name of the surah stands: that line is the name
      if (p == 0 && ls.isNotEmpty && ls.first.kind == 'b' && !ls.any((l) => l.kind == 's')) {
        ls[0] = const LLine('s', surah: 1);
      }
      out.add(ls);
    }
    if (out.length != 604) return false;
    _pagesRw = out;
    rwId = b.id;
    rwFamily = b.family;
    rwBasmala = b.basmala;
    return true;
  }

  /// Shows the pages of [e] (1 the 1405 print, 2 the 1421 print): its layout is read the first time,
  /// and each ayah takes the page it is on in that print.
  Future<bool> setEdition(int e, {int? around}) async {
    if (e == 1 && _pages1.length != 604) {
      try {
        final data = await rootBundle.load('assets/data/layout1.json.gz');
        final m = await compute(_decodeLayout, data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
        _pages1
          ..clear()
          ..addAll(_parse(m, 4, null));
        final bg = m['bg'] as List?;
        if (bg != null && bg.length == 2) _bg1 = (bg[1] as String?) ?? '';
      } catch (_) {
        _pages1.clear();
      }
      if (_pages1.length != 604) return false;
    }
    final ne = e == 1 ? 1 : 2;
    // the fonts of the page being read and those beside it are made ready first, so the page shows
    // in the font of the new print at once, never in the plain font while it loads.
    if (qcf && around != null) {
      final ps = [for (final p in [around, around + 1, around - 1, 1]) if (p >= 1 && p <= 604) p];
      try {
        await Future.wait([for (final p in ps) ensureFont(p, ed: ne)]).timeout(const Duration(seconds: 12));
      } catch (_) {}
    }
    edition = ne;
    _placeAyahs();
    if (qcf) {
      ensureFont(1);
      if (around != null) preload(around);
    }
    return true;
  }

  /// Every ayah takes the page its first word is on, in the print shown now (the other readings are
  /// printed on the very same pages, so they change nothing here).
  void _placeAyahs() {
    final q = QuranData.I;
    if (q.ayahs.isEmpty) return;
    final at = List<int>.filled(q.ayahs.length, 0);
    final pages = hafsPages;
    for (var p = 0; p < pages.length; p++) {
      for (final l in pages[p]) {
        for (final w in l.words) {
          if (w.g >= 0 && w.g < at.length && at[w.g] == 0) at[w.g] = p + 1;
        }
      }
    }
    if (at.any((x) => x == 0)) return;
    for (final pa in q.pageAyahs) {
      pa.clear();
    }
    for (var g = 0; g < at.length; g++) {
      q.ayahs[g].page = at[g];
      q.pageAyahs[at[g]].add(g);
    }
  }

  /// The pages of a layout file; [ci] is where each word keeps its glyph code in it, and
  /// [texts] gathers each ayah's words when given.
  List<List<LLine>> _parse(Map<String, dynamic> m, int ci, Map<int, StringBuffer>? texts) {
    final out = <List<LLine>>[];
    for (final pg in (m['p'] as List)) {
      final lines = <LLine>[];
      for (final l in (pg as List)) {
        if (l == null) {
          lines.add(const LLine(''));
          continue;
        }
        final ll = l as List;
        final k = ll[0] as String;
        if (k == 's') {
          lines.add(LLine('s', surah: (ll[1] as num).toInt()));
        } else if (k == 'b') {
          lines.add(const LLine('b'));
        } else {
          final ws = <LWord>[];
          for (final w in (ll[1] as List)) {
            final wl = w as List;
            final g = (wl[0] as num).toInt();
            final t = wl[1] as String;
            final e = (wl[2] as num) == 1;
            ws.add(LWord(g, t, e, (qcfVersion > 0 && wl.length > ci) ? (wl[ci] as String? ?? '') : ''));
            if (!e && texts != null) {
              final b = texts[g] ??= StringBuffer();
              if (b.isNotEmpty) b.write(' ');
              b.write(t);
            }
          }
          lines.add(LLine('w', words: ws));
        }
      }
      out.add(lines);
    }
    return out;
  }

  Future<void> load() async {
    if (ready) return;
    try {
      try {
        final v = jsonDecode(await rootBundle.loadString('assets/data/qcf.json'));
        qcfVersion = v is int ? v : (v == true ? 1 : 0);
      } catch (_) {
        qcfVersion = 0;
      }
      final ci = qcfVersion == 2 ? 3 : 4;
      final data = await rootBundle.load('assets/data/layout2.json.gz');
      final m = await compute(_decodeLayout, data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
      basmala = (m['b'] as String?) ?? '';
      final texts = <int, StringBuffer>{};
      _pages2
        ..clear()
        ..addAll(_parse(m, ci, texts));
      if (_pages2.length == 604) {
        // Use the same King Fahd Complex text everywhere a verse is shown.
        final q = QuranData.I;
        texts.forEach((g, b) {
          if (g >= 0 && g < q.ayahs.length) q.ayahs[g].text = b.toString();
        });
        ready = true;
        qcf = qcfVersion > 0;
        final bg = m['bg'] as List?;
        if (qcf && bg != null && bg.length == 2) {
          _bg2 = (bg[qcfVersion == 2 ? 0 : 1] as String?) ?? '';
        }
        // the print he chose (the 1421 print unless he chose the first one)
        _placeAyahs();
        if (qcfVersion == 2 && AppSettings.I.numOf('mushafEd', 2) == 1) await setEdition(1);
        if (qcf) ensureFont(1);
        // the reading he chose opens in the mushaf's own place, when it is on the phone
        final rw = AppSettings.I.riwaya;
        if (rw != 'hafs' && !kIsWeb) {
          try {
            if (await RiwayaService.I.isDownloaded(rw)) {
              await setRiwaya(rw).timeout(const Duration(seconds: 8));
            } else {
              // chosen before but not whole on the phone: it is brought behind the scenes, and the
              // mushaf shows it as soon as it is ready
              RiwayaService.I.download(riwayaById(rw)).then((_) async {
                if (await setRiwaya(rw)) AppSettings.I.riwaya = rw;
              }).catchError((_) {});
            }
          } catch (_) {}
        }
      }
    } catch (_) {
      ready = false;
    }
  }
}
