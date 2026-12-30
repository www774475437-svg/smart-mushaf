import 'package:flutter/material.dart';

import '../data/layout.dart';
import '../data/quran.dart';
import 'common.dart';

/// The words of one ayah as they stand in the mushaf: each with the page it is printed on.
List<(int, LWord)> mushafWordsOf(int g) {
  final lay = MushafLayout.I;
  final out = <(int, LWord)>[];
  if (!lay.ready || g < 0 || g >= QuranData.I.ayahs.length) return out;
  final p0 = QuranData.I.ayahs[g].page;
  for (final p in [p0, p0 + 1]) {
    if (p < 1 || p > lay.hafsPages.length) continue;
    for (final l in lay.hafsPages[p - 1]) {
      if (l.kind != 'w') continue;
      for (final w in l.words) {
        if (w.g == g) out.add((p, w));
      }
    }
  }
  return out;
}

/// An ayah written exactly as the printed mushaf writes it — the letters of the mushaf's own page fonts,
/// already inside the app (nothing more to keep) — with the colours of tajweed, laid out word by word as on
/// the watch stage. While the fonts are being opened (a moment, the first time) the same ayah shows in the
/// app's Quran letters, so nothing jumps; the tajweed colours come in once their font is on the phone.
class MushafAyah extends StatefulWidget {
  final int g;
  final double size;

  /// The letters' colour where the font does not colour them itself (the plain mushaf letters).
  final Color ink;

  /// On a dark ground: the tajweed font's own night colours (light letters) and the light gold marks.
  final bool dark;
  final bool tajweed;

  /// Only one part of a long ayah, cut as the watch stage cuts it ([per] words in each part); -1: all of it.
  final int chunk;
  final int per;

  /// The app's Quran letters in place of the mushaf's (the watch's third choice of letters).
  final bool plain;
  final WrapAlignment align;

  /// Sized as the watch stage sizes its writing for a stage of this width: fewer words, larger letters.
  final double? stageU;
  const MushafAyah(this.g,
      {super.key,
      this.size = 20,
      this.stageU,
      required this.ink,
      this.dark = false,
      this.tajweed = true,
      this.chunk = -1,
      this.per = 11,
      this.plain = false,
      this.align = WrapAlignment.center});

  @override
  State<MushafAyah> createState() => _MushafAyahState();
}

class _MushafAyahState extends State<MushafAyah> {
  final Set<String> _asked = {};

  /// What could not be opened: only then is the ayah written in the plain letters.
  final Set<String> _gone = {};

  void _ask(String key, Future<bool> Function() load) {
    if (!_asked.add(key)) return;
    load().timeout(const Duration(seconds: 8), onTimeout: () => false).then((ok) {
      if (!mounted) return;
      if (!ok) _gone.add(key);
      setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final lay = MushafLayout.I;
    final q = QuranData.I;
    final ay = q.ayahs[widget.g];
    final mark = widget.dark ? const Color(0xFFE2C377) : const Color(0xFFA5803A);
    final all = mushafWordsOf(widget.g);
    final body = [for (final e in all) if (!e.$2.end) e];
    final end = [for (final e in all) if (e.$2.end) e];
    // the part to show, cut as the stage cuts it
    var part = all;
    var from = 0, to = body.length;
    if (widget.chunk >= 0 && body.length > widget.per) {
      final k = (body.length / widget.per).ceil();
      final per = (body.length / k).ceil();
      final ci = widget.chunk.clamp(0, k - 1);
      from = ci * per;
      to = (from + per).clamp(0, body.length);
      part = [...body.sublist(from.clamp(0, body.length), to), if (ci == k - 1) ...end];
    }

    final u = widget.stageU;
    final n = part.length;
    final fs = u == null ? widget.size : u * (n <= 4 ? 0.118 : n <= 7 ? 0.1 : n <= 10 ? 0.088 : 0.078);
    var glyphs = !widget.plain && lay.ready && lay.qcf && part.isNotEmpty && part.every((e) => e.$2.c.isNotEmpty);
    // the mushaf's own letters are on their way (a blink): the ayah is not shown in other letters
    // meanwhile and then changed under the eye; it keeps its place and comes as it is written
    var coming = false;
    if (glyphs) {
      for (final p in {for (final e in part) e.$1}) {
        if (!lay.fontReady(p)) {
          glyphs = false;
          final key = 'f${lay.fam(p)}';
          _ask(key, () => lay.ensureFont(p));
          if (!_gone.contains(key)) coming = true;
        }
      }
    }
    if (!glyphs) {
      // the same ayah in the app's Quran letters, where the mushaf's own cannot be had
      final ws = ay.text.split(' ').where((x) => x.isNotEmpty).toList();
      final shown = (widget.chunk >= 0 && body.length > widget.per && ws.length == body.length) ? ws.sublist(from, to) : ws;
      final last = to >= body.length;
      final written = Text.rich(
        TextSpan(children: [
          TextSpan(text: shown.join(' ')),
          if (last) TextSpan(text: ' ${ayahMark(ay.a)}', style: TextStyle(color: mark)),
        ]),
        textAlign: TextAlign.center,
        textDirection: TextDirection.rtl,
        style: TextStyle(fontFamily: quranFont(), fontSize: fs * (u == null ? 0.9 : 0.72), height: 1.9, color: widget.ink),
      );
      return coming ? Opacity(opacity: 0, child: written) : written;
    }
    final pages = {for (final e in part) e.$1};
    var taj = widget.tajweed;
    if (taj) {
      for (final p in pages) {
        if (!lay.tajReady(p, widget.dark)) {
          taj = false;
          _ask('t$p${widget.dark}', () => lay.ensureTaj(p, widget.dark));
        }
      }
    }
    return Wrap(
      textDirection: TextDirection.rtl,
      alignment: widget.align,
      runSpacing: fs * 0.16,
      spacing: fs * 0.04,
      children: [
        for (final e in part)
          Padding(
            padding: EdgeInsets.symmetric(horizontal: fs * 0.06),
            child: _word(e.$1, e.$2, fs, taj, mark),
          ),
      ],
    );
  }

  Widget _word(int page, LWord wd, double fs, bool taj, Color mark) {
    final lay = MushafLayout.I;
    final t = Text(wd.c,
        textDirection: TextDirection.rtl,
        softWrap: false,
        style: TextStyle(
            fontFamily: taj ? lay.tajFamily(page, widget.dark) : lay.fam(page), fontSize: fs, height: 1.42, color: wd.end ? mark : widget.ink));
    // the coloured font keeps its letters a little higher in the line than the plain one
    return taj ? Transform.translate(offset: Offset(0, fs * 0.095), child: t) : t;
  }
}

/// Ayahs written on one after another as in the mushaf, each with its number at its end: a part of a surah on a
/// picture. The letters of its pages must be ready before it is drawn ([ready]); where the mushaf's own letters
/// cannot be had, the ayahs are written in the app's Quran letters.
class MushafFlow extends StatelessWidget {
  final int from, to;
  final double size;
  final Color ink;
  final bool dark, tajweed;

  /// With «بسم الله الرحمن الرحيم» on a line of its own at the head.
  final bool basmala;
  const MushafFlow(this.from, this.to, {super.key, this.size = 22, required this.ink, this.dark = false, this.tajweed = true, this.basmala = false});

  static Iterable<int> _pages(int from, int to, bool basmala) => {
        if (basmala) 1,
        for (var g = from; g <= to; g++)
          for (final e in mushafWordsOf(g)) e.$1
      };

  /// Brings the letters of these ayahs' pages.
  static Future<void> ready(int from, int to, {bool dark = false, bool tajweed = true, bool basmala = false}) async {
    final lay = MushafLayout.I;
    for (final p in _pages(from, to, basmala)) {
      try {
        await lay.ensureFont(p).timeout(const Duration(seconds: 10));
        if (tajweed) await lay.ensureTaj(p, dark).timeout(const Duration(seconds: 10));
      } catch (_) {}
    }
  }

  @override
  Widget build(BuildContext context) {
    final lay = MushafLayout.I;
    final q = QuranData.I;
    final mark = dark ? const Color(0xFFE2C377) : const Color(0xFFA5803A);
    final words = [for (var g = from; g <= to; g++) ...mushafWordsOf(g)];
    final glyphs = lay.ready && lay.qcf && words.isNotEmpty && words.every((e) => e.$2.c.isNotEmpty) && _pages(from, to, basmala).every(lay.fontReady);
    if (!glyphs) {
      return Text.rich(
        TextSpan(children: [
          if (basmala) TextSpan(text: '${q.ayahs[0].text}\n'),
          for (var g = from; g <= to; g++) ...[
            TextSpan(text: q.ayahs[g].text),
            TextSpan(text: ' ${ayahMark(q.ayahs[g].a)} ', style: TextStyle(color: mark)),
          ],
        ]),
        textAlign: TextAlign.center,
        textDirection: TextDirection.rtl,
        style: TextStyle(fontFamily: quranFont(), fontSize: size * 0.9, height: 1.9, color: ink),
      );
    }
    Widget word(int page, LWord wd) {
      final taj = tajweed && lay.tajReady(page, dark);
      final t = Text(wd.c,
          textDirection: TextDirection.rtl,
          softWrap: false,
          style: TextStyle(fontFamily: taj ? lay.tajFamily(page, dark) : lay.fam(page), fontSize: size, height: 1.42, color: wd.end ? mark : ink));
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: size * 0.06),
        // the coloured font keeps its letters a little higher in the line than the plain one
        child: taj ? Transform.translate(offset: Offset(0, size * 0.095), child: t) : t,
      );
    }

    Widget wrap(List<(int, LWord)> l) => Wrap(
          textDirection: TextDirection.rtl,
          alignment: WrapAlignment.center,
          runSpacing: size * 0.20,
          spacing: size * 0.04,
          children: [for (final e in l) word(e.$1, e.$2)],
        );
    return Column(mainAxisSize: MainAxisSize.min, children: [
      if (basmala) ...[
        wrap([for (final e in mushafWordsOf(0)) if (!e.$2.end) e]),
        SizedBox(height: size * 0.35),
      ],
      wrap(words),
    ]);
  }
}
