import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'layout.dart' show LLine;

/// One ayah of a handwritten page: where its mark is (far off the page when the ayah ends on the
/// next one), and the rectangle of each of its lines (in the page's own units).
class HandAyah {
  final int s, a;
  final double mx, my;
  final List<ui.Rect> rects;
  const HandAyah(this.s, this.a, this.mx, this.my, this.rects);
}

/// A line of words of a handwritten page, with the stretch of each ayah on it, the rightmost first.
class HandBand {
  final double y1;
  double y2;
  final List<(double, double, int)> segs = [];
  HandBand(this.y1, this.y2);
}

/// What is known of one handwritten page: the frame its picture fills, where its ink lies, and its ayahs.
class HandPageInfo {
  final ui.Rect vb, bb;
  final List<HandAyah> ayahs;
  HandPageInfo(this.vb, this.bb, this.ayahs);

  /// The lines of words, top to bottom.
  late final List<HandBand> bands = () {
    final all = <(ui.Rect, int)>[
      for (var i = 0; i < ayahs.length; i++)
        for (final r in ayahs[i].rects) (r, i),
    ]..sort((a, b) => a.$1.top.compareTo(b.$1.top));
    final out = <HandBand>[];
    for (final (r, i) in all) {
      // the pieces of one line may begin a hair apart: what begins this close is the same line
      if (out.isEmpty || r.top - out.last.y1 >= 8) out.add(HandBand(r.top, r.bottom));
      out.last.segs.add((r.left, r.right, i));
      if (r.bottom > out.last.y2) out.last.y2 = r.bottom;
    }
    for (final b in out) {
      b.segs.sort((a, c) => c.$2.compareTo(a.$2));
    }
    return out;
  }();

  /// The height of one line of the page (the middle one of its lines of words).
  late final double lineH = () {
    if (bands.isEmpty) return 0.0;
    final hs = [for (final b in bands) b.y2 - b.y1]..sort();
    return hs[hs.length ~/ 2];
  }();
}

/// A reading as مجمع الملك فهد printed it in the hand of its calligrapher: its 604 pages.
class HandBook {
  final String id;

  /// Where the writing lies in every full page: the page is fitted by it, so the words fill the width.
  final ui.Rect box;
  final List<HandPageInfo?> pages;
  const HandBook(this.id, this.box, this.pages);
}

/// The two pictures of a page: its writing, and the marks at the ends of its ayahs. Both are
/// see-through and take the colour they are drawn with.
class HandPics {
  final ui.Image text, marks;
  const HandPics(this.text, this.marks);
}

HandBook? _parseHandBook(List<Object> args) {
  try {
    final m = jsonDecode(utf8.decode(gzip.decode(args[1] as Uint8List))) as Map<String, dynamic>;
    ui.Rect rect(List v) =>
        ui.Rect.fromLTRB((v[0] as num).toDouble(), (v[1] as num).toDouble(), (v[2] as num).toDouble(), (v[3] as num).toDouble());
    final pages = <HandPageInfo?>[];
    for (final p in (m['p'] as List)) {
      if (p == null) {
        pages.add(null);
        continue;
      }
      final pm = p as Map<String, dynamic>;
      final vbl = pm['vb'] as List;
      final vb = ui.Rect.fromLTWH(
          (vbl[0] as num).toDouble(), (vbl[1] as num).toDouble(), (vbl[2] as num).toDouble(), (vbl[3] as num).toDouble());
      final ayahs = <HandAyah>[];
      for (final a in (pm['a'] as List)) {
        final al = a as List;
        final rl = al[4] as List;
        ayahs.add(HandAyah((al[0] as num).toInt(), (al[1] as num).toInt(), (al[2] as num?)?.toDouble() ?? -99999, (al[3] as num?)?.toDouble() ?? -99999,
            [for (var i = 0; i + 3 < rl.length; i += 4) rect(rl.sublist(i, i + 4))]));
      }
      pages.add(HandPageInfo(vb, rect(pm['bb'] as List), ayahs));
    }
    if (pages.length != 604) return null;
    return HandBook(args[0] as String, rect(m['box'] as List), pages);
  } catch (e) {
    RiwayaHand.lastError = 'index: $e';
    return null;
  }
}

final RegExp _handLetter = RegExp('[\u0621-\u064A\u0671-\u06D3]');

/// Where each word of the page's lines sits on the handwritten page, line by line as [lines] has them
/// (a line without words gets the one rectangle of the line itself). The ayahs' places are exact; the
/// words inside an ayah's stretch share it by their length. Null when the page's lines are not the
/// ones the app knows of it: the page is then written in the font, as before.
List<List<ui.Rect>>? handCells(HandPageInfo info, List<LLine> lines) {
  final bands = info.bands;
  final wl = [for (var i = 0; i < lines.length; i++) if (lines[i].kind == 'w') i];
  if (bands.isEmpty || wl.length != bands.length) return null;
  final out = List<List<ui.Rect>>.generate(lines.length, (_) => <ui.Rect>[]);
  for (var n = 0; n < wl.length; n++) {
    final words = lines[wl[n]].words;
    final band = bands[n];
    final rects = List<ui.Rect>.filled(words.length, ui.Rect.zero);
    // the words of the line in groups, one for each ayah: an ayah's group ends with its number
    final groups = <List<int>>[];
    var cur = <int>[];
    for (var k = 0; k < words.length; k++) {
      cur.add(k);
      if (words[k].end) {
        groups.add(cur);
        cur = <int>[];
      }
    }
    if (cur.isNotEmpty) groups.add(cur);

    void place(List<int> ks, double x1, double x2, HandAyah? mark) {
      if (ks.isEmpty) return;
      var left = x1;
      final last = ks.last;
      var body = ks;
      if (words[last].end && mark != null && mark.my > band.y1 - 3 && mark.my < band.y2 + 3 && mark.mx > x1 - 4 && mark.mx < x2 + 4) {
        // the ayah's number has its own place, known exactly
        final l = (mark.mx - 9).clamp(x1, x2).toDouble(), r = (mark.mx + 9).clamp(x1, x2).toDouble();
        rects[last] = ui.Rect.fromLTRB(l, band.y1, r, band.y2);
        left = r;
        body = ks.sublist(0, ks.length - 1);
      }
      if (body.isEmpty) return;
      final weights = [for (final k in body) words[k].end ? 2.0 : _handLetter.allMatches(words[k].t).length + 1.0];
      final total = weights.fold<double>(0, (a, b) => a + b);
      final span = (x2 - left).clamp(0.0, 9999.0);
      var x = x2;
      for (var j = 0; j < body.length; j++) {
        final wdt = span * weights[j] / total;
        rects[body[j]] = ui.Rect.fromLTRB(x - wdt, band.y1, x, band.y2);
        x -= wdt;
      }
    }

    if (groups.length == band.segs.length) {
      for (var g = 0; g < groups.length; g++) {
        final sg = band.segs[g];
        place(groups[g], sg.$1, sg.$2, info.ayahs[sg.$3]);
      }
    } else {
      var x1 = band.segs.first.$1, x2 = band.segs.first.$2;
      for (final sg in band.segs) {
        if (sg.$1 < x1) x1 = sg.$1;
        if (sg.$2 > x2) x2 = sg.$2;
      }
      place([for (var k = 0; k < words.length; k++) k], x1, x2, null);
    }
    out[wl[n]] = rects;
  }
  // the lines without words (a surah's name, a basmala) share what lies between the lines of words
  var i = 0;
  while (i < lines.length) {
    if (lines[i].kind == 'w') {
      i++;
      continue;
    }
    var j = i;
    while (j < lines.length && lines[j].kind != 'w') {
      j++;
    }
    final before = wl.where((x) => x < i).length, after = before;
    final top = before == 0 ? info.bb.top - 2 : bands[before - 1].y2;
    final bottom = after >= bands.length ? info.bb.bottom + 2 : bands[after].y1;
    final each = (bottom - top) / (j - i);
    final lh = info.lineH;
    if (before == 0 && lh > 0 && bottom - top > lh * (j - i + 0.9)) {
      // an open page (the two first of the mushaf): the name of the surah stands alone at the top of
      // the writing, and what follows it (the basmala) lies right above the first line of words
      for (var k = i; k < j; k++) {
        if (k == i && (lines[k].kind == 's' || j - i == 1)) {
          final c = info.bb.top + lh * 0.30;
          out[k] = [ui.Rect.fromLTRB(info.bb.left, c - lh / 2, info.bb.right, c + lh / 2)];
        } else {
          final below = j - 1 - k;
          out[k] = [ui.Rect.fromLTRB(info.bb.left, bottom - lh * (below + 1), info.bb.right, bottom - lh * below)];
        }
      }
    } else {
      for (var k = i; k < j; k++) {
        out[k] = [ui.Rect.fromLTRB(info.bb.left, top + each * (k - i), info.bb.right, top + each * (k - i + 1))];
      }
    }
    i = j;
  }
  return out;
}

/// The readings مجمع الملك فهد printed in handwriting (ورش، قالون، شعبة، الدوري): their pages as printed.
/// A page's pictures are brought the first time it is opened and kept on the phone; until they come,
/// and for the readings that were never handwritten, the page is written in the reading's font.
class RiwayaHand {
  RiwayaHand._();
  static final RiwayaHand I = RiwayaHand._();
  static const _base = 'https://raw.githubusercontent.com/www774475437-svg/smart-mushaf/riwaya-hand/v1/';
  static const Set<String> ids = {'warsh', 'qaloon', 'shouba', 'doori'};
  static bool has(String id) => ids.contains(id);

  /// For the tests: the pages are read from this folder (<dir>/<id>/t/004.webp …) and nothing is fetched.
  static String? debugDir;

  /// Why the last page or index could not be read (for the tests and the error log).
  static String? lastError;

  /// For the picture tests of the fonts: a page whose pictures have not come is written by the font,
  /// as it was before. In the app the page waits for its own handwriting and never changes its hand.
  static bool debugWrite = false;

  final Map<String, HandBook> _books = {};
  final Map<String, Future<HandBook?>> _booking = {};
  final Map<String, HandPics> _pics = {};
  final List<String> _recent = [];
  final Map<String, Future<HandPics?>> _loading = {};
  final Map<String, DateTime> _failed = {};
  static const _keep = 8;

  HandBook? bookNow(String id) => _books[id];
  HandPics? picsNow(String id, int page) => _pics['$id:$page'];

  Future<Directory> _dir(String id) async {
    final d = Directory('${(await getApplicationDocumentsDirectory()).path}/riwaya_hand_v1/$id');
    await d.create(recursive: true);
    return d;
  }

  /// For the tests: what failed before is tried again at once.
  void debugForget() => _failed.clear();

  /// A page that could not be brought is asked for again now, at the reader's word.
  void retry(String id, int page) {
    _failed.remove(id);
    _failed.remove('$id:$page');
  }

  bool _waiting(String key) {
    final t = _failed[key];
    return t != null && DateTime.now().difference(t) < const Duration(seconds: 25);
  }

  Future<Uint8List?> _bytes(String id, String name, String remote, {int least = 200}) async {
    try {
      if (debugDir != null) return await File('$debugDir/$id/$remote').readAsBytes();
      final f = File('${(await _dir(id)).path}/$name');
      if (await f.exists() && await f.length() >= least) return await f.readAsBytes();
      final res = await http.get(Uri.parse('$_base$id/$remote')).timeout(const Duration(seconds: 40));
      if (res.statusCode != 200 || res.bodyBytes.length < least) return null;
      final part = File('${f.path}.part');
      await part.writeAsBytes(res.bodyBytes, flush: true);
      await part.rename(f.path);
      return res.bodyBytes;
    } catch (e) {
      lastError = 'file $remote: $e';
      return null;
    }
  }

  /// The pages' places of a reading, read once.
  Future<HandBook?> book(String id) {
    final have = _books[id];
    if (have != null) return Future.value(have);
    if (!has(id) || kIsWeb || _waiting(id)) return Future.value(null);
    return _booking.putIfAbsent(id, () async {
      try {
        final b = await _bytes(id, 'index.json.gz', 'index.json.gz');
        // in the tests there is no second worker: the file is read in place
        final bk = b == null ? null : (debugDir != null ? _parseHandBook(<Object>[id, b]) : await compute(_parseHandBook, <Object>[id, b]));
        if (bk == null) {
          _failed[id] = DateTime.now();
          if (b != null && debugDir == null) {
            // a file that cannot be read is brought again next time
            try {
              await File('${(await _dir(id)).path}/index.json.gz').delete();
            } catch (_) {}
          }
          return null;
        }
        _books[id] = bk;
        return bk;
      } finally {
        _booking.remove(id);
      }
    });
  }

  static Future<ui.Image?> _decode(Uint8List? b) async {
    if (b == null) return null;
    try {
      final codec = await ui.instantiateImageCodec(b);
      final frame = await codec.getNextFrame();
      codec.dispose();
      return frame.image;
    } catch (e) {
      lastError = 'picture: $e';
      return null;
    }
  }

  /// The pictures of a page, from the phone or brought now.
  Future<HandPics?> pics(String id, int page) {
    final key = '$id:$page';
    final have = _pics[key];
    if (have != null) {
      _recent
        ..remove(key)
        ..add(key);
      return Future.value(have);
    }
    if (!has(id) || kIsWeb || page < 1 || page > 604 || _waiting(key)) return Future.value(null);
    return _loading.putIfAbsent(key, () async {
      try {
        final n = page.toString().padLeft(3, '0');
        final got = await Future.wait([_bytes(id, 't$n.webp', 't/$n.webp'), _bytes(id, 'm$n.webp', 'm/$n.webp')]);
        final imgs = await Future.wait([_decode(got[0]), _decode(got[1])]);
        if (imgs[0] == null || imgs[1] == null) {
          _failed[key] = DateTime.now();
          return null;
        }
        final p = HandPics(imgs[0]!, imgs[1]!);
        _pics[key] = p;
        _recent.add(key);
        while (_recent.length > _keep) {
          _pics.remove(_recent.removeAt(0));
        }
        return p;
      } finally {
        _loading.remove(key);
      }
    });
  }

  /// Makes a page ready (its places and its pictures) and those beside it after it. True when the
  /// page can be shown in handwriting now.
  Future<bool> ensure(String id, int page) async {
    final b = await book(id);
    if (b == null || page < 1 || page > 604 || b.pages[page - 1] == null) return false;
    final p = await pics(id, page);
    if (p == null) return false;
    // the pages beside it on both sides are made ready, so turning either way finds the page already there
    for (final q in [page + 1, page - 1, page + 2, page - 2]) {
      if (q >= 1 && q <= 604 && b.pages[q - 1] != null && _pics['$id:$q'] == null) unawaited(pics(id, q));
    }
    // the pages around are brought to the phone from the first page, and someone who is really reading
    // it (not a glance at a page or two) gets the rest of its pages too
    _keepNear(id, page).ignore();
    final seen = _seen.putIfAbsent(id, () => <int>{})..add(page);
    if (seen.length >= 3) _keepAll(id, page).ignore();
    return true;
  }

  final Set<String> _nearDone = {};

  /// The twelve pages on each side of [around], brought to the phone (not opened) nearest first, so a
  /// reader who turns quickly meets no page still on its way.
  Future<void> _keepNear(String id, int around) async {
    if (debugDir != null || !_nearDone.add('$id:${around ~/ 6}')) return;
    try {
      final b = _books[id];
      if (b == null) return;
      final d = await _dir(id);
      for (var k = 3; k <= 12; k++) {
        for (final p in [around + k, around - k]) {
          if (_allRunning && _allId == id) return; // the whole reading is on its way already
          if (p < 1 || p > 604 || b.pages[p - 1] == null) continue;
          final n = p.toString().padLeft(3, '0');
          for (final x in ['t', 'm']) {
            if (await File('${d.path}/$x$n.webp').exists()) continue;
            if (await _bytes(id, '$x$n.webp', '$x/$n.webp') == null) return;
          }
        }
      }
    } catch (_) {}
  }

  final Map<String, Set<int>> _seen = {};
  String? _allId;
  bool _allRunning = false;

  /// Once a reading is being read in handwriting, the rest of its pages come quietly one after
  /// another, nearest first, so it can be read later without the network.
  Future<void> _keepAll(String id, int around) async {
    _allId = id;
    if (_allRunning || debugDir != null) return;
    _allRunning = true;
    try {
      final b = _books[id];
      if (b == null) return;
      final d = await _dir(id);
      final order = [for (var p = 1; p <= 604; p++) p]..sort((a, c) => (a - around).abs().compareTo((c - around).abs()));
      var misses = 0;
      for (final p in order) {
        if (_allId != id || misses > 4) break;
        if (b.pages[p - 1] == null) continue;
        final n = p.toString().padLeft(3, '0');
        for (final x in ['t', 'm']) {
          if (await File('${d.path}/$x$n.webp').exists()) continue;
          final got = await _bytes(id, '$x$n.webp', '$x/$n.webp');
          if (got == null) misses++;
          await Future<void>.delayed(const Duration(milliseconds: 120));
        }
      }
    } catch (_) {
    } finally {
      _allRunning = false;
    }
  }
}
