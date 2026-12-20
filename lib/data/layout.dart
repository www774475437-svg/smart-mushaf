import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'quran.dart';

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
    final open = kIsWeb ? _unpack(packed) : await compute(_unpack, packed);
    return ByteData.sublistView(open);
  } catch (_) {
    return rootBundle.load('assets/qcf/p$page.ttf');
  }
}

/// The Madinah mushaf layout: which words sit on which line of each page.
class MushafLayout {
  MushafLayout._();
  static final MushafLayout I = MushafLayout._();
  bool ready = false;
  bool qcf = false;
  final Set<int> _fontLoaded = {};
  final Map<int, Future<bool>> _fontLoading = {};

  bool fontReady(int page) => _fontLoaded.contains(page);

  /// Loads the printed-mushaf font of one page (each page has its own font).
  Future<bool> ensureFont(int page) {
    if (!qcf || page < 1 || page > 604) return Future.value(false);
    if (_fontLoaded.contains(page)) return Future.value(true);
    return _fontLoading.putIfAbsent(page, () async {
      try {
        final loader = FontLoader('QCF$page')..addFont(_pageFont(page));
        await loader.load();
        _fontLoaded.add(page);
        return true;
      } catch (_) {
        _fontLoading.remove(page);
        return false;
      }
    });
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
    if (!qcf || qcfVersion != 2 || page < 1 || page > 604) return Future.value(false);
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
        await loader.load();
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

  /// The calligraphic basmala as glyphs of the page-1 font.
  String basmalaGlyphs = '';
  int qcfVersion = 0;
  final List<List<LLine>> pages = [];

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
              if (!e) {
                final b = texts[g] ??= StringBuffer();
                if (b.isNotEmpty) b.write(' ');
                b.write(t);
              }
            }
            lines.add(LLine('w', words: ws));
          }
        }
        pages.add(lines);
      }
      if (pages.length == 604) {
        // Use the same King Fahd Complex text everywhere a verse is shown.
        final q = QuranData.I;
        texts.forEach((g, b) {
          if (g >= 0 && g < q.ayahs.length) q.ayahs[g].text = b.toString();
        });
        ready = true;
        qcf = qcfVersion > 0;
        final bg = m['bg'] as List?;
        if (qcf && bg != null && bg.length == 2) {
          basmalaGlyphs = (bg[qcfVersion == 2 ? 0 : 1] as String?) ?? '';
          ensureFont(1);
        }
      }
    } catch (_) {
      ready = false;
    }
  }
}
