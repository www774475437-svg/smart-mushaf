import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/layout.dart';
import '../data/quran.dart';
import '../data/surah_names.dart';
import '../data/topics.dart';
import '../services/audio.dart';
import '../services/settings.dart';
import '../services/store.dart';
import 'books.dart';
import 'common.dart';

/// A mushaf page drawn line by line exactly as in the Madinah mushaf (15 lines).
class MushafLinesPage extends StatefulWidget {
  final int page;
  final int? selectedG;
  final void Function(int g) onLongPress;

  /// Words marked by a teacher ("line:index"), drawn in red.
  final Set<String>? marks;
  final void Function(String key, LWord word)? onWordTap;
  final void Function(LWord word)? onWordDoubleTap;

  /// One touch on a marked word (it answers at once: such a word does not wait for a second tap).
  final void Function(LWord word)? onMarkTap;

  /// Recitation mode: words are hidden unless listed here (1 correct, 2 wrong, 3 shown as a hint).
  final Map<String, int>? recite;

  /// With [recite]: keep the words that were not read yet visible (reading along, not a test).
  final bool reciteOpen;

  /// The word he began reciting at (when not the first of the page): a green bar before it.
  final String? reciteStart;
  final bool showInfo;

  /// In vertical scrolling: no room kept for the screen's edges, the number right under the last line,
  /// then a thin golden line before the next page.
  final bool compact;
  const MushafLinesPage(
      {super.key,
      required this.page,
      this.selectedG,
      required this.onLongPress,
      this.marks,
      this.onWordTap,
      this.onWordDoubleTap,
      this.onMarkTap,
      this.recite,
      this.reciteOpen = false,
      this.reciteStart,
      this.showInfo = true,
      this.compact = false});
  @override
  State<MushafLinesPage> createState() => _MushafLinesPageState();
}

class _MushafLinesPageState extends State<MushafLinesPage> {
  static final Map<String, List<double>> _widths = {};
  static const _hafs = 'UthmanicHafs';

  @override
  void initState() {
    super.initState();
    _loadFont();
  }

  @override
  void didUpdateWidget(covariant MushafLinesPage old) {
    super.didUpdateWidget(old);
    if (old.page != widget.page) _loadFont();
  }

  void _loadFont() {
    final l = MushafLayout.I;
    if (l.qcf && !l.fontReady(widget.page)) {
      l.ensureFont(widget.page).then((ok) {
        if (ok && mounted) setState(() {});
      });
    }
  }

  /// Natural width of each line at font size 100.
  List<double> _measure(List<LLine> lines, String font, bool glyphs) {
    return _widths.putIfAbsent('$font:${widget.page}', () {
      final out = <double>[];
      for (final l in lines) {
        if (l.kind != 'w') {
          out.add(0);
          continue;
        }
        var sum = 0.0;
        for (final wd in l.words) {
          final tp = TextPainter(
            text: TextSpan(text: glyphs ? wd.c : wd.t, style: TextStyle(fontFamily: font, fontSize: 100)),
            textDirection: TextDirection.rtl,
            maxLines: 1,
          )..layout();
          sum += tp.width;
          tp.dispose();
        }
        out.add(sum);
      }
      return out;
    });
  }

  @override
  Widget build(BuildContext context) {
    final page = widget.page;
    final q = QuranData.I;
    final st = AppSettings.I;
    final col = pageColors(st.theme);
    final lay = MushafLayout.I;
    final lines = lay.pages[page - 1];
    final glyphs = lay.qcf && lay.fontReady(page);
    final font = glyphs ? 'QCF$page' : _hafs;
    final first = q.pageAyahs[page].isEmpty ? q.ayahs[0] : q.ayahs[q.pageAyahs[page].first];
    final audioG = AudioCtl.I.active ? AudioCtl.I.currentG : null;
    final hl = UserStore.I.highlights;
    final night = st.theme == ReadTheme.night;
    if (st.topicColors && !Topics.I.ready) Topics.I.load();
    // the ayah marks: a warm brown that sits quietly on the cream page
    final info = night ? const Color(0xFF7BCBB0) : const Color(0xFFA5803A);
    final small = TextStyle(color: labelBrown(AppSettings.I.theme), fontSize: 15, fontWeight: FontWeight.w500);

    final body = LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth;
      final h = c.maxHeight;
      final ws = _measure(lines, font, glyphs);
      final maxW = ws.fold<double>(1, math.max);
      final full = lines.length >= 15;
      final lineH = full ? h / 15 : math.min(h / 12, 78.0);
      var fs = w * 100 / maxW * 0.995;
      fs = math.min(fs, lineH / (glyphs ? 1.45 : 1.72));
      if (!full) fs = math.min(w * 100 / maxW * 0.86, lineH / (glyphs ? 1.35 : 1.72));
      final rows = <Widget>[];
      for (var i = 0; i < lines.length; i++) {
        final l = lines[i];
        Widget child;
        if (l.kind == 's') {
          child = SurahFrame(s: l.surah, col: col, height: lineH * 0.92);
        } else if (l.kind == 'b') {
          child = Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: (lay.basmalaGlyphs.isNotEmpty && lay.fontReady(1))
                  ? Text(lay.basmalaGlyphs,
                      textDirection: TextDirection.rtl,
                      // each glyph is a word: a little room between them, so that the meem of «بسم»
                      // does not run into the name of Allah
                      style: TextStyle(fontFamily: 'QCF1', fontSize: lineH * 0.6, color: col.text, height: 1.3, letterSpacing: lineH * 0.16))
                  : Text(lay.basmala,
                      textDirection: TextDirection.rtl,
                      style: TextStyle(fontFamily: _hafs, fontSize: lineH * 0.5, color: col.text, height: 1.5)),
            ),
          );
        } else if (l.kind == 'w') {
          final natural = ws[i] * fs / 100;
          final centered = !full || natural < w * 0.72;
          final n = l.words.length;
          final gap = centered ? fs * (glyphs ? 0.04 : 0.11) : math.max(0.0, (w - natural) / (2 * n));
          final kids = <Widget>[];
          // background of each word, so neighbouring words of one ayah join into one rounded shape
          final topicOn = st.topicColors && widget.recite == null && widget.showInfo && Topics.I.ready;
          final bgs = List<Color?>.filled(n, null);
          final fgs = List<Color>.filled(n, col.text);
          for (var k = 0; k < n; k++) {
            final wd = l.words[k];
            if (widget.marks != null && widget.marks!.contains('$i:$k')) {
              bgs[k] = Colors.red.withValues(alpha: 0.16);
              fgs[k] = Colors.red.shade700;
            } else if (wd.g == audioG) {
              bgs[k] = col.accent.withValues(alpha: 0.24);
            } else if (wd.g == widget.selectedG) {
              bgs[k] = col.accent.withValues(alpha: 0.30);
            } else if (hl[wd.g] != null) {
              bgs[k] = kHighlightColors[hl[wd.g]!.clamp(0, kHighlightColors.length - 1)].withValues(alpha: 0.42);
            } else if (topicOn) {
              // the thematic mushaf: a soft tint by the subject of the ayah
              final f = Topics.I.familyOf(wd.g);
              if (f != null) bgs[k] = kTopicColors[f % kTopicColors.length].withValues(alpha: night ? 0.24 : 0.36);
            }
            if (wd.end && fgs[k] == col.text) fgs[k] = info;
            if (widget.recite != null && !wd.end) {
              final stt = widget.recite!['$i:$k'];
              if (widget.reciteOpen) {
                // the page stays readable; what has been read turns green
                bgs[k] = stt == null ? null : const Color(0xFF43A047).withValues(alpha: 0.20);
              } else if (stt == null) {
                fgs[k] = Colors.transparent;
                bgs[k] = Colors.grey.withValues(alpha: 0.13);
              } else if (stt == 2) {
                fgs[k] = Colors.red.shade700;
                bgs[k] = Colors.red.withValues(alpha: 0.14);
              } else if (stt == 4) {
                // read, but with a wrong vowel
                fgs[k] = const Color(0xFF1565C0);
                bgs[k] = const Color(0xFF1E88E5).withValues(alpha: 0.16);
              } else if (stt == 3) {
                fgs[k] = const Color(0xFFB07A00);
                bgs[k] = const Color(0xFFFFD970).withValues(alpha: 0.35);
              } else if (stt == 5) {
                // above the ayah he began at: not asked for
                fgs[k] = col.text.withValues(alpha: 0.32);
                bgs[k] = null;
              } else if (stt == 6) {
                // an ayah he jumped over
                fgs[k] = const Color(0xFF5A3DB8);
                bgs[k] = const Color(0xFF6A4BC4).withValues(alpha: 0.16);
              } else {
                bgs[k] = null;
              }
            }
          }
          final rad = Radius.circular(lineH * 0.22);
          for (var k = 0; k < n; k++) {
            final wd = l.words[k];
            final key = '$i:$k';
            final bg = bgs[k];
            final startRun = k == 0 || bgs[k - 1] != bg;
            final endRun = k == n - 1 || bgs[k + 1] != bg;
            kids.add(GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: (widget.onMarkTap != null && (widget.marks?.contains(key) ?? false))
                  ? () => widget.onMarkTap!(wd)
                  : widget.onWordTap == null
                  ? null
                  : () => widget.onWordTap!(key, wd),
              onDoubleTap: (widget.onWordDoubleTap == null || wd.end || (widget.onMarkTap != null && (widget.marks?.contains(key) ?? false)))
                  ? null
                  : () => widget.onWordDoubleTap!(wd),
              onLongPress: () => widget.onLongPress(wd.g),
              child: Container(
                height: lineH * 0.9,
                alignment: Alignment.center,
                padding: EdgeInsets.symmetric(horizontal: gap),
                decoration: key == widget.reciteStart
                    ? const BoxDecoration(border: Border(right: BorderSide(color: Color(0xFF2E9E5B), width: 3.5)))
                    : bg == null
                    ? null
                    : BoxDecoration(
                        color: bg,
                        // the line reads right to left: a run starts on the right
                        borderRadius: BorderRadius.only(
                          topRight: startRun ? rad : Radius.zero,
                          bottomRight: startRun ? rad : Radius.zero,
                          topLeft: endRun ? rad : Radius.zero,
                          bottomLeft: endRun ? rad : Radius.zero,
                        ),
                      ),
                child: Text(glyphs ? wd.c : wd.t,
                    textDirection: TextDirection.rtl,
                    softWrap: false,
                    overflow: TextOverflow.visible,
                    style: TextStyle(fontFamily: font, fontSize: fs, color: fgs[k], height: glyphs ? 1.3 : 1.6)),
              ),
            ));
          }
          child = FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              textDirection: TextDirection.rtl,
              mainAxisSize: MainAxisSize.min,
              children: kids,
            ),
          );
        } else {
          child = const SizedBox.shrink();
        }
        rows.add(full
            ? Expanded(child: Center(child: child))
            : SizedBox(height: lineH * 1.15, child: Center(child: child)));
      }
      return Column(mainAxisAlignment: MainAxisAlignment.center, children: rows);
    });

    if (!widget.showInfo) return Container(color: col.bg, padding: const EdgeInsets.all(6), child: body);

    final inner = Padding(
      padding: EdgeInsets.fromLTRB(8, 4, 8, widget.compact ? 0 : 4),
      child: Column(
        children: [
          SizedBox(
            height: 30,
            child: Row(
              children: [
                // a marked page carries a ribbon beside the juz
                if (widget.showInfo && UserStore.I.isPageBookmarked(page))
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 6),
                    child: Icon(Icons.bookmark_rounded, size: 26, color: night ? const Color(0xFFBFA878) : const Color(0xFF8A4B14)),
                  ),
                Text('الجزء ${first.juz}', style: small),
                const Spacer(),
                Text(surahName(first.s), style: small),
              ],
            ),
          ),
          Expanded(child: body),
          // in page turning: tall enough for the round reciting button to sit below the last line
          SizedBox(
            height: widget.compact ? 34 : 48,
            child: Row(
              children: [
                Text(hizbLabel(first.hq), style: small),
                const Spacer(),
                PageNumberBadge(page: page, col: col),
              ],
            ),
          ),
          if (widget.compact)
            Container(
              height: 2,
              margin: const EdgeInsets.fromLTRB(30, 6, 30, 6),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [
                  info.withValues(alpha: 0),
                  info.withValues(alpha: 0.55),
                  info.withValues(alpha: 0),
                ]),
              ),
            ),
        ],
      ),
    );
    return Container(color: col.bg, child: widget.compact ? inner : SafeArea(child: inner));
  }
}

/// Ornamental surah title frame, drawn by the app.
class SurahFrame extends StatelessWidget {
  final int s;
  final PageColors col;
  final double height;
  const SurahFrame({super.key, required this.s, required this.col, required this.height});
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _FramePainter(col, AppSettings.I.theme == ReadTheme.night ? col.frame : const Color(0xFF95602C)),
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: height * 0.08),
              child: AppFonts.surahNames
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      textDirection: TextDirection.rtl,
                      children: [
                        Text(String.fromCharCode(0xE000),
                            textDirection: TextDirection.ltr,
                            style: TextStyle(fontFamily: 'SurahNames', fontSize: height * 0.62, color: col.text, height: 1.1)),
                        Text(String.fromCharCode(0xE000 + int.parse(s.toString(), radix: 16)),
                            textDirection: TextDirection.ltr,
                            style: TextStyle(fontFamily: 'SurahNames', fontSize: height * 0.62, color: col.text, height: 1.1)),
                      ],
                    )
                  : Text('سُورَةُ ${surahName(s)}',
                      style: TextStyle(fontFamily: quranFont(), fontSize: height * 0.5, color: col.text, height: 1.3)),

            ),
          ),
        ),
      ),
    );
  }
}

/// The surah title's frame: a tan bar with a double brown edge, a cream plate with rounded
/// ends in its middle for the name, and a small scrolled flower in each side panel.
class _FramePainter extends CustomPainter {
  final PageColors col;
  final Color tone;
  _FramePainter(this.col, this.tone);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final night = col.bg.computeLuminance() < 0.2;
    final bar = Paint()..color = night ? Color.alphaBlend(tone.withValues(alpha: 0.22), col.bg) : const Color(0xFFE7D8BE);
    final plate = Paint()..color = night ? Color.alphaBlend(tone.withValues(alpha: 0.07), col.bg) : const Color(0xFFF6EFE0);
    final line = Paint()
      ..color = tone
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    final dot = Paint()..color = tone;
    final outer = RRect.fromRectAndRadius(Rect.fromLTWH(0.8, 0.8, w - 1.6, h - 1.6), const Radius.circular(5));
    canvas.drawRRect(outer, bar);
    canvas.drawRRect(outer, line);

    // the plate for the name: straight above and below, rounded at both ends
    final side = math.min(h * 1.45, w * 0.17);
    final pr = RRect.fromRectAndRadius(Rect.fromLTRB(side, 3.6, w - side, h - 3.6), Radius.circular(h * 0.42));
    canvas.drawRRect(pr, plate);
    canvas.drawRRect(pr, line..strokeWidth = 1.3);
    // a thin line joining the plate to the bar's ends, so the edge reads as double
    canvas.drawRRect(outer.deflate(3.0), line..strokeWidth = 0.7);

    // each side panel: a pointed bud at the end, a ring beside it, and four small curls
    for (final d in [-1.0, 1.0]) {
      final ex = d < 0 ? 0.0 : w; // the end of the bar on this side
      double x(double t) => ex - d * side * t; // t: 0 at the end, 1 at the plate
      final cy = h / 2;
      final r = h * 0.15;
      final bud = Path()
        ..moveTo(x(0.10), cy)
        ..quadraticBezierTo(x(0.22), cy - r * 1.5, x(0.42), cy - r * 0.9)
        ..quadraticBezierTo(x(0.52), cy, x(0.42), cy + r * 0.9)
        ..quadraticBezierTo(x(0.22), cy + r * 1.5, x(0.10), cy)
        ..close();
      canvas.drawPath(bud, plate);
      canvas.drawPath(bud, line..strokeWidth = 1.2);
      canvas.drawCircle(Offset(x(0.33), cy), r * 0.42, line..strokeWidth = 1.0);
      canvas.drawCircle(Offset(x(0.33), cy), r * 0.14, dot);
      // the ring between the bud and the plate
      canvas.drawCircle(Offset(x(0.66), cy), r * 0.62, plate);
      canvas.drawCircle(Offset(x(0.66), cy), r * 0.62, line..strokeWidth = 1.1);
      canvas.drawCircle(Offset(x(0.66), cy), r * 0.2, dot);
      // curls above and below, turning toward the plate
      for (final v in [-1.0, 1.0]) {
        for (final t in [0.62, 0.84]) {
          final c = Offset(x(t), cy + v * h * (t > 0.7 ? 0.30 : 0.27));
          final rr = r * (t > 0.7 ? 0.42 : 0.52);
          canvas.drawArc(Rect.fromCircle(center: c, radius: rr), 0, math.pi * 1.6 * (v * d > 0 ? 1 : -1), false, line..strokeWidth = 1.0);
          canvas.drawCircle(c, rr * 0.28, dot);
        }
      }
      line.strokeWidth = 1.6;
    }
  }

  @override
  bool shouldRepaint(covariant _FramePainter old) => old.col != col || old.tone != tone;
}
