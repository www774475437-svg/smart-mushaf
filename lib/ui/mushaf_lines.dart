import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart' hide Icon;
import 'package:flutter/services.dart';

import '../data/layout.dart';
import '../data/quran.dart';
import '../data/riwaya_hand.dart';
import '../data/surah_names.dart';
import '../data/topics.dart';
import '../services/audio.dart';
import '../services/settings.dart';
import '../services/store.dart';
import '../services/wird_run.dart';
import 'ayah_sheet.dart' show kFasilColors;
import 'books.dart';
import 'common.dart';
import 'surah_card.dart';

/// The number written at an ayah's end (in ١٢٣ or 123), or 0 when the word is not a number alone.
int endNumber(String t) {
  var n = 0, seen = false;
  for (final c in t.runes) {
    if (c >= 0x660 && c <= 0x669) {
      n = n * 10 + c - 0x660;
      seen = true;
    } else if (c >= 0x30 && c <= 0x39) {
      n = n * 10 + c - 0x30;
      seen = true;
    } else if ((c >= 0x621 && c <= 0x64A) || c == 0x671) {
      return 0;
    }
  }
  return seen && n > 0 && n < 300 ? n : 0;
}

/// An ayah's number as 1 2 3 inside a ring, in the room of the printed mark: two fine circles, as the plain marks of
/// many printed mushafs are, in the ink the mark would have had.
class AyahRing extends StatelessWidget {
  final int n;
  final Color color;
  const AyahRing(this.n, {super.key, required this.color});
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final d = math.min(c.maxWidth * 0.98, c.maxHeight * 0.62);
        return Center(
          child: SizedBox(
            width: d,
            height: d,
            child: CustomPaint(
              painter: _RingPainter(color),
              child: Center(
                child: Text('$n',
                    textDirection: TextDirection.ltr,
                    softWrap: false,
                    style: TextStyle(fontFamily: 'Tajawal', fontSize: d * (n > 99 ? 0.42 : (n > 9 ? 0.52 : 0.58)), height: 1.0, fontWeight: FontWeight.w700, color: color)),
              ),
            ),
          ),
        );
      });
}

class _RingPainter extends CustomPainter {
  final Color color;
  const _RingPainter(this.color);
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero), r = size.shortestSide / 2;
    canvas.drawCircle(c, r * 0.94, Paint()..style = PaintingStyle.stroke..strokeWidth = r * 0.10..color = color);
    canvas.drawCircle(c, r * 0.76, Paint()..style = PaintingStyle.stroke..strokeWidth = r * 0.035..color = color.withValues(alpha: color.a * 0.55));
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.color != color;
}

/// A mushaf page drawn line by line exactly as in the Madinah mushaf (15 lines).
/// Set by the open mushaf: a press on the juz or the surah at the top of a page opens the index.
void Function(BuildContext context, int page)? mushafHeadTap;

/// Set by the open mushaf: a press on the page's number opens «وضع التصفح».
void Function(BuildContext context, int page)? mushafPageTap;

/// A phone (not a tablet) lying on its side: wide and very short, where every line of height counts.
bool lyingPhone(Size s) => s.shortestSide < 600 && s.width > s.height * 1.15;

/// The mushaf lying open on a phone's side. Its two pages take the whole height, each beside the other at the
/// middle, and what stood over and under them (the juz, the surah, the ribbon, the number) stands in the outer
/// margin, as in a printed mushaf: so the writing is larger by about a third.
class OpenBook {
  /// The width of the writing, of the outer margin, and how far that margin is from the screen's edge.
  final double text, side, outer, top, bottom;
  static const double gutter = 13;

  /// The margin at each end of the lines of one page read across the screen: the round buttons stand in it.
  static const double margin = 60;
  static double ends(EdgeInsets edge) => math.max(margin, math.max(edge.left, edge.right));

  /// How tall a page is where the mushaf is read downwards: the screen's own height on the upright phone; on its
  /// side, what the lines need at the whole width of it.
  static double down(MediaQueryData mq) =>
      lyingPhone(mq.size) ? (mq.size.width - ends(mq.padding) * 2) * 1.4 + 82 : mq.size.height - mq.padding.vertical - 2;
  const OpenBook._(this.text, this.side, this.outer, this.top, this.bottom);
  factory OpenBook.of(Size screen, EdgeInsets edge) {
    final outer = math.max(8.0, math.max(edge.left, edge.right));
    final top = math.max(7.0, edge.top), bottom = math.max(7.0, edge.bottom * 0.7);
    final h = screen.height - top - bottom, half = screen.width / 2;
    final text = math.min(h * 0.79, half - gutter - outer - 54);
    return OpenBook._(text, half - gutter - outer - text, outer, top, bottom);
  }
}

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

  /// The juz and the surah at the top carry a small arrow and open the index when pressed.
  final bool headLink;

  /// A page shown as a picture of itself (the small page under the faces): never drawn closer, and
  /// without the marks of the khatma and of today's wird.
  final bool still;

  /// A long press on the page's ribbon.
  final ValueChanged<int>? onRibbonHold;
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
      this.compact = false,
      this.headLink = false,
      this.still = false,
      this.onRibbonHold});
  @override
  State<MushafLinesPage> createState() => _MushafLinesPageState();
}

class _MushafLinesPageState extends State<MushafLinesPage> {
  final GlobalKey _khKey = GlobalKey();
  Offset? _khDown;
  static final Map<String, List<double>> _widths = {};

  @override
  void initState() {
    super.initState();
    _loadFont();
    RiwayaHand.I.back.addListener(_netBack);
  }

  @override
  void dispose() {
    RiwayaHand.I.back.removeListener(_netBack);
    super.dispose();
  }

  /// The network came back: a page that waited for it asks again by itself.
  void _netBack() {
    if (!mounted) return;
    setState(() {
      _handAsked = null;
      _handFailed = null;
    });
  }

  @override
  void didUpdateWidget(covariant MushafLinesPage old) {
    super.didUpdateWidget(old);
    if (old.page != widget.page) _loadFont();
  }

  /// The font family asked for last: a page asks again when the print changes, not only its number.
  String? _asked;

  /// The handwritten page asked for last (a reading the Complex printed in handwriting).
  String? _handAsked;

  /// The handwritten page that could not be brought (no network): the page says so and offers to try again.
  String? _handFailed;

  /// Pages he chose to read written by the font while their handwriting cannot be brought.
  static final Set<String> _handPlain = {};

  void _loadHand(String id, int page) {
    final key = '$id:$page';
    if (_handAsked == key) return;
    _handAsked = key;
    RiwayaHand.I.ensure(id, page).then((ok) {
      if (!mounted) return;
      setState(() => _handFailed = ok ? null : key);
    });
  }

  void _retryHand(String id, int page) {
    RiwayaHand.I.retry(id, page);
    // and with it all the pages that are missing
    RiwayaHand.I.retryAll(id);
    setState(() {
      _handAsked = null;
      _handFailed = null;
    });
  }

  /// «اعرض المخطوطة»: back from the written page to the mushaf's own hand, on every page.
  void _handAgain(String id) {
    HapticFeedback.selectionClick();
    _handPlain.clear();
    _retryHand(id, widget.page);
    RiwayaHand.I.back.value++;
  }

  void _loadFont() {
    final l = MushafLayout.I;
    if (!l.glyphsShown || l.fontReady(widget.page)) return;
    final f = l.fam(widget.page);
    if (_asked == f) return;
    _asked = f;
    l.ensureFont(widget.page).timeout(const Duration(seconds: 8), onTimeout: () => false).then((ok) {
      if (mounted) {
        if (!ok && _asked == f) _asked = null;
        // its own letters cannot be had now (the first print with no net): it is written as before
        if (!ok) _fontGone = f;
        setState(() {});
      }
    });
  }

  /// The page font that could not be opened: only then is the page written in the plain letters.
  String? _fontGone;

  /// Natural width of each line at font size 100.
  /// The lines of words as last drawn while reciting or listening: what each was made of, and the line itself.
  final Map<int, (List<Object?>, Widget)> _lineKept = {};

  List<double> _measure(List<LLine> lines, String font, bool glyphs) => _measureFor(widget.page, lines, font, glyphs);

  static final Map<String, double> _spaces = {};
  static final RegExp _letter = RegExp('[\u0621-\u064A\u0671]');

  /// The width of a space at font size 100, in [font].
  static double _space(String font) => _spaces.putIfAbsent(font, () {
        final tp = TextPainter(
          text: TextSpan(text: ' ', style: TextStyle(fontFamily: font, fontSize: 100)),
          textDirection: TextDirection.rtl,
          maxLines: 1,
        )..layout();
        final w = tp.width;
        tp.dispose();
        return w;
      });

  static List<double> _measureFor(int page, List<LLine> lines, String font, bool glyphs) {
    return _widths.putIfAbsent('$font:$page', () {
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
        // written as text (another reading, or حفص without its page fonts), words need the room of a
        // space between them: the glyphs of the page fonts carry theirs
        if (!glyphs) sum += _space(font) * math.max(0, l.words.where((x) => !x.end).length - 1);
        out.add(sum);
      }
      return out;
    });
  }

  /// A word of the page's top line; in the open mushaf it has a small arrow and opens the index.
  Widget _headWord(String t, TextStyle st, int page, {bool arrow = true}) {
    final f = mushafHeadTap;
    if (!widget.headLink || f == null) return Text(t, style: st);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => f(context, page),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Text(t, style: st),
          if (arrow) ...[
            const SizedBox(width: 3),
            Icon(Sf.keyboard_arrow_down_rounded, size: 13, color: st.color),
          ],
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final page = widget.page;
    final q = QuranData.I;
    final st = AppSettings.I;
    final col = pageColors(st.theme);
    final lay = MushafLayout.I;
    final lines = lay.pages[page - 1];
    if (lay.glyphsShown && !lay.fontReady(page)) _loadFont();
    final glyphs = lay.glyphsShown && lay.fontReady(page);
    // The page is never written in other letters while its own are being opened: for that blink it
    // waits, empty and quiet, and then comes as the printed page, so nothing changes under the eye.
    final fontWait = lay.glyphsShown && !glyphs && _fontGone != lay.fam(page) && !RiwayaHand.debugWrite;
    final night = st.theme == ReadTheme.night;
    // two fingers bring the page closer: its words flow again, larger, and the page scrolls down.
    // The tajweed colours come with it, or always, as chosen in the reading options.
    final plain = widget.showInfo && widget.recite == null && widget.marks == null;
    // the page being recited from memory is the same page: it comes closer in the same way
    final reciting = widget.showInfo && widget.recite != null && widget.marks == null;
    final z = (plain || reciting) && !widget.still ? st.numOf('zoom', 100).clamp(100, 240) / 100.0 : 1.0;
    final zoomed = z > 1.04;
    final tajMode = st.numOf('tajweed', 1);
    // the page he recites is coloured from the start, by a switch of its own among the tasmee's options
    final wantTaj = glyphs && ((plain && (tajMode == 2 || (tajMode == 1 && zoomed))) || (reciting && !widget.still && st.tasTaj));
    final taj = wantTaj && lay.tajReady(page, night);
    if (wantTaj && !taj) {
      lay.ensureTaj(page, night).then((ok) {
        if (ok && mounted) setState(() {});
      });
    }
    // another reading is written in its own font of the Complex, on the very same page
    final font = taj ? lay.tajFamily(page, night) : (glyphs ? lay.fam(page) : lay.textFamily);
    // a reading the Complex printed in handwriting shows its own printed page, in the hand of the
    // mushaf of المدينة; until its pictures come, and where they do not fit, the font writes it as before
    HandBook? hBook;
    HandPageInfo? hInfo;
    HandPics? hPics;
    List<List<ui.Rect>>? hCells;
    if (lay.riwayaOn && plain && !zoomed && RiwayaHand.has(lay.rwId)) {
      hBook = RiwayaHand.I.bookNow(lay.rwId);
      hInfo = hBook?.pages[page - 1];
      hPics = RiwayaHand.I.picsNow(lay.rwId, page);
      if (hBook == null || (hInfo != null && hPics == null)) _loadHand(lay.rwId, page);
      if (hInfo != null && hPics != null) hCells = handCells(hInfo, lines);
    }
    final hand = hCells != null;
    // The page of such a reading never changes its hand: while its pictures are on their way the page
    // waits, empty and quiet, instead of being written by a font and then changing under the eye.
    final hKey = '${lay.rwId}:$page';
    final handWait = !hand &&
        !RiwayaHand.debugWrite &&
        !_handPlain.contains(hKey) &&
        lay.riwayaOn &&
        plain &&
        !zoomed &&
        RiwayaHand.has(lay.rwId) &&
        (hBook == null || (hInfo != null && hPics == null));
    final first = q.pageAyahs[page].isEmpty ? q.ayahs[0] : q.ayahs[q.pageAyahs[page].first];
    final audioG = AudioCtl.I.active ? AudioCtl.I.currentG : null;
    final hl = UserStore.I.highlights;
    // an ayah that carries one of the four coloured markers keeps that colour on the page
    final fas = <int, int>{for (final e in UserStore.I.fawasil.entries) if (e.value.isNotEmpty) e.value[0]: e.key};
    if (st.topicColors && !Topics.I.ready) Topics.I.load();
    // the ayah marks: a warm brown that sits quietly on the cream page
    final info = night ? const Color(0xFFC9A24A) : (st.silver ? const Color(0xFF6A6A6A) : const Color(0xFFA5803A)); // gold in both, as in the printed mushaf
    final small = TextStyle(color: labelBrown(AppSettings.I.theme), fontSize: 15, fontWeight: FontWeight.w500);
    // the ayah today's wird of the khatma begins at: its number is filled green, with «ابدأ» above it
    int? khG;
    final us = UserStore.I;
    final wr = WirdRun.I;
    // after today's wird: its last ayah carries a gold mark for the rest of the day
    final khGold = widget.showInfo && widget.recite == null && wr.doneToday && !wr.active;
    if (widget.still) {
      // only the page itself
    } else if (khGold) {
      khG = wr.doneG;
    } else if (widget.showInfo && widget.recite == null && us.hasKhatma && !us.khatmaPaused && us.khatmaNext > 0) {
      final kf = q.pageAyahs[wr.active ? us.khatmaFrom(wr.day) : us.khatmaFrom(us.khatmaNext)];
      if (kf.isNotEmpty) khG = kf.first;
    }
    final khColor = khGold ? const Color(0xFFC9981A) : WirdRun.kGreen;
    final khLabel = khGold
        ? (wr.justDone ? 'تم ورد اليوم' : (wr.canStart ? 'ضاعف وردك لهذا اليوم' : 'تم ورد اليوم'))
        : (wr.active ? null : 'ابدأ');
    final wirdOn = !widget.still && widget.showInfo && widget.recite == null && (wr.active || wr.glowing);

    // the open mushaf brought closer: the text alone, until its headings are asked for
    final bare = zoomed && widget.headLink && st.bareNow;
    // and in page turning it is one leaf that scrolls whole, its head and its foot with it, under the head of
    // the screen and under its foot: nothing of it is cut or faded (asked 2026-12-28)
    final loose = zoomed && !widget.compact;
    // the phone on its side: two pages open, or (where he turned that off, or reads downwards) one page as wide
    // as the screen, read downwards, not a small one in its middle
    final scr = MediaQuery.sizeOf(context);
    final lying = widget.headLink && !widget.still && lyingPhone(scr);
    // the page he recites from memory takes the whole height in the same way, alone in the middle
    final alone = reciting && !zoomed && !widget.compact && lyingPhone(scr);
    final openBook = (lying && !zoomed && !widget.compact && st.numOf('spreadOff', 0) == 0) || alone;
    final wide = lying && plain && !zoomed && !openBook;
    final across = wide && !widget.compact;
    final headRow = SizedBox(
            height: 30,
            child: Row(
              children: [
                // every page carries its ribbon beside the juz: an empty outline, filled when the page is kept
                if (widget.headLink) PageRibbon(page: page, night: night, onHold: widget.onRibbonHold),
                _headWord('الجزء ${first.juz}', small, page, arrow: false),
                const Spacer(),
                // he chose to read this page written: one press brings the handwriting back
                if (_handPlain.contains(hKey) && lay.riwayaOn && widget.showInfo) ...[
                  _HandBack(ink: small.color ?? col.text, onTap: () => _handAgain(lay.rwId)),
                  const Spacer(),
                ],
                _headWord(surahName(first.s), small, page),
              ],
            ),
          );
    // in page turning: tall enough for the round reciting button to sit below the last line
    final footRow = SizedBox(
            height: widget.compact ? 34 : 48,
            child: Row(
              children: [
                // as in the printed mushaf: the number sits on the outer side of each page, to the
                // right on a right-hand page and to the left on a left-hand one
                if (page.isEven) const Spacer(),
                // the hizb and its quarter join the plate only on the page where a quarter begins,
                // so the plate is small on the other pages
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: widget.headLink && mushafPageTap != null ? () => mushafPageTap!(context, page) : null,
                  child: PageNumberBadge(page: page, col: col, extra: quarterStartLabel(page)),
                ),
                if (page.isOdd) const Spacer(),
              ],
            ),
          );

    final body = LayoutBuilder(builder: (context, c) {
      final edge = MediaQuery.paddingOf(context);
      if (fontWait) {
        return SizedBox(
          width: c.maxWidth.isFinite ? c.maxWidth : null,
          height: c.maxHeight.isFinite ? c.maxHeight : MediaQuery.of(context).size.height * 0.78,
          // the print kept inside the app opens in a blink: nothing at all is shown for it. The first
          // print comes from the net, which may take a moment: there a faint mark that it is coming
          child: lay.edition == 1 ? _HandWait(failed: false, ink: col.text, onRetry: () {}, onWrite: () {}) : null,
        );
      }
      if (handWait) {
        return _HandWait(
          failed: _handFailed == hKey,
          ink: col.text,
          onRetry: () => _retryHand(lay.rwId, page),
          onWrite: () => setState(() => _handPlain.add(hKey)),
        );
      }
      // (the closer leaf has the screen whole: its lines are measured for the room they had inside its margins)
      // on its side the phone's own cut (its island, its corners) is at the ends of the lines: they keep clear of it
      // (and of the round buttons, which stand there too)
      final ends = lying && (loose || across) ? OpenBook.ends(edge) : 12.0;
      final w = loose || across ? c.maxWidth - ends * 2 : c.maxWidth;
      final h = wide
          ? w * 1.4
          : loose
              ? math.max(200.0, c.maxHeight - edge.vertical - 98)
              : (c.maxHeight.isFinite ? c.maxHeight : MediaQuery.of(context).size.height * 0.78);
      final ws = _measure(lines, font, glyphs);
      final maxW = ws.fold<double>(1, math.max);
      final full = lines.length >= 15;
      // the two opening pages: a fixed step between lines, tied to the width as in the printed opening
      final lineH = full ? h / 15 : math.min(w * 0.123, h / (lines.length + 2));
      // the width an opening page is drawn for. In a wide, short place (the phone on its side) the step
      // between the lines is set by the height, so the writing and the plate follow the width that step
      // belongs to: the page keeps the proportions of the upright one, and no line reaches into the next
      final ow = full ? w : math.min(w, lineH / 0.123);
      // a reading written by its own font of the Complex (السوسي، البزي، قنبل، and the others until their
      // printed pages come): its writing is given the room a line of the Madinah page has, so it stands as
      // large on the page, and its thin strokes are drawn a little fuller, nearer the weight of the hand
      final rw = lay.riwayaOn && !glyphs;
      var fs = w * 100 / maxW * 0.995;
      fs = math.min(fs, lineH / (glyphs ? 1.45 : (rw ? 1.52 : 1.72)));
      if (!full) fs = math.min(ow * 100 / maxW * 0.87, lineH / (glyphs ? 1.02 : 1.5));
      var lineH0 = lineH, fs0 = fs;
      if (zoomed && lying) {
        // the letters are as large as on the upright phone at the same closeness, not measured by the short height
        fs0 = (scr.shortestSide - 24) * 100 / maxW * 0.995;
        lineH0 = fs0 * 1.8;
      }
      if (zoomed) {
        fs = fs0 * z;
      }
      final cellH = zoomed ? lineH0 * z : lineH;
      // the zoomed page: the words of its lines, one after another, wrapped to the width
      final flow = <Widget>[];
      final blocks = <Widget>[];
      void flush() {
        if (flow.isEmpty) return;
        blocks.add(Padding(
          padding: EdgeInsets.symmetric(vertical: cellH * 0.04),
          child: Wrap(
            textDirection: TextDirection.rtl,
            alignment: WrapAlignment.center,
            runSpacing: cellH * 0.10,
            children: List<Widget>.of(flow),
          ),
        ));
        flow.clear();
      }

      // the handwritten page: one picture, fitted by where its writing lies, with the words' places over it
      // It fills the page's place as the Madinah page does: from side to side, and from the place of the
      // first line to that of the last. A tall screen is filled by drawing the writing a little taller than
      // it was written (an eighth at most), as the printed page itself is taller than a phone is wide.
      var sx = 1.0, sy = 1.0, hx = 0.0, hy = 0.0;
      if (hand) {
        final box = hBook!.box, bb = hInfo!.bb;
        // the sides: a whole page reaches them by its own writing, so no page stands narrower than another
        final own = page > 2 && bb.width > box.width * 0.94 && bb.width < box.width * 1.05;
        final left = own ? bb.left : box.left, wide = own ? bb.width : box.width;
        sx = w / wide;
        sy = h / box.height;
        const most = 1.125;
        if (sy > sx * most) sy = sx * most;
        if (sx > sy * most) sx = sy * most;
        if (page <= 2) {
          hx = (w - bb.width * sx) / 2 - bb.left * sx;
          hy = (h - bb.height * sy) / 2 - bb.top * sy;
        } else {
          hx = (w - wide * sx) / 2 - left * sx;
          hy = (h - box.height * sy) / 2 - box.top * sy;
        }
      }
      final handKids = <Widget>[];
      ui.Rect? khRect;
      final freeInfo = hand ? hInfo : null;
      if (freeInfo != null && freeInfo.free) {
        // a page of the printed book itself may carry, at its foot, the name of the surah the next page
        // begins with: that name has its plate too
        for (final h in freeInfo.heads) {
          if (lines.any((x) => x.kind == 's' && x.surah == h.$1)) continue;
          final fh = (freeInfo.lineH > 0 ? freeInfo.lineH : h.$3 - h.$2) * sy * 0.98;
          handKids.add(Positioned(
            left: 0,
            width: w,
            top: hy + (h.$2 + h.$3) / 2 * sy - fh / 2,
            height: fh,
            child: SurahFrame(s: h.$1, col: col, height: fh, bare: true),
          ));
        }
      }

      final rows = <Widget>[];
      for (var i = 0; i < lines.length; i++) {
        final l = lines[i];
        Widget child;
        if (hand && l.kind != 'w') {
          // the name of the surah is in the picture: our plate lies under it, empty, and a long press
          // on it opens the card of the surah as on the other pages
          // in the readings that count the basmala as the first ayah of الفاتحة (شعبة، البزي) the first
          // line of page 1 stands where the name of the surah is written
          final nameless = page == 1 && i == 0 && l.kind == 'b' && !lines.any((x) => x.kind == 's');
          if ((l.kind == 's' || nameless) && hCells![i].isNotEmpty) {
            final r = hCells![i].first;
            // every plate of the page has the height of one line, wherever its name stands
            final fh = (hInfo!.lineH > 0 ? hInfo!.lineH : r.height) * sy * 0.98;
            handKids.insert(
                0,
                Positioned(
                  left: 0,
                  width: w,
                  top: hy + r.center.dy * sy - fh / 2,
                  height: fh,
                  child: SurahFrame(s: nameless ? 1 : l.surah, col: col, height: fh, bare: true),
                ));
          }
          continue;
        }
        if (l.kind == 's') {
          child = SurahFrame(s: l.surah, col: col, height: full ? lineH * 0.94 : ow / SurahFrame.ratio);
        } else if (l.kind == 'b') {
          // the basmala keeps its own size, the page closer or not
          final bfs = full ? lineH * 0.6 : fs0 * 0.92;
          final bg = lay.basmalaGlyphs.runes.toList();
          child = Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: (!lay.riwayaOn && bg.isNotEmpty && lay.fontReady(1))
                  // each glyph is a word, set apart from the next: the meem of «بسم» must not
                  // run into the name of Allah
                  ? Row(mainAxisSize: MainAxisSize.min, textDirection: TextDirection.rtl, children: [
                      for (var k = 0; k < bg.length; k++) ...[
                        Text(String.fromCharCode(bg[k]),
                            textDirection: TextDirection.rtl,
                            softWrap: false,
                            style: TextStyle(fontFamily: lay.fam(1), fontSize: bfs, color: col.text, height: 1.3)),
                        if (k < bg.length - 1) SizedBox(width: bfs * (k == 0 ? 0.30 : 0.14)),
                      ],
                    ])
                  : Text(lay.riwayaOn ? lay.rwBasmala : lay.basmala,
                      textDirection: TextDirection.rtl,
                      style: TextStyle(
                          fontFamily: lay.textFamily, fontSize: lineH * (lay.riwayaOn ? 0.56 : 0.5), color: col.text, height: 1.5, wordSpacing: lineH * 0.12)),
            ),
          );
        } else if (l.kind == 'w') {
          final natural = ws[i] * fs / 100;
          // the first print sets one line of يس a little narrower, spread by its kashidas
          final centered = !full || natural < w * (lay.edition == 1 ? 0.66 : 0.72);
          final n = l.words.length;
          // the words alone, without the spaces counted between them when they are written as text
          final wordsOnly = glyphs ? natural : natural - _space(font) * fs / 100 * math.max(0, l.words.where((x) => !x.end).length - 1);
          final gap = (centered || zoomed) ? fs * (glyphs ? 0.04 : 0.11) : math.max(0.0, (w - wordsOnly) / (2 * n));
          final kids = <Widget>[];
          // background of each word, so neighbouring words of one ayah join into one rounded shape
          final topicOn = st.topicColors && widget.recite == null && widget.showInfo && Topics.I.ready;
          final bgs = List<Color?>.filled(n, null);
          final fgs = List<Color>.filled(n, col.text);
          for (var k = 0; k < n; k++) {
            final wd = l.words[k];
            // a reading's ayah numbers are gold, as the printed ones are
            if (lay.riwayaOn && wd.end && !_letter.hasMatch(wd.t)) fgs[k] = info;
            if (widget.marks != null && widget.marks!.contains('$i:$k')) {
              bgs[k] = Colors.red.withValues(alpha: 0.16);
              fgs[k] = Colors.red.shade700;
            } else if (wirdOn && wr.tint(wd.g, night) != null) {
              bgs[k] = wr.tint(wd.g, night);
            } else if (wd.g == audioG) {
              bgs[k] = col.accent.withValues(alpha: 0.24);
            } else if (wd.g == widget.selectedG) {
              bgs[k] = col.accent.withValues(alpha: 0.30);
            } else if (fas[wd.g] != null) {
              bgs[k] = kFasilColors[fas[wd.g]!.clamp(0, kFasilColors.length - 1)].withValues(alpha: night ? 0.34 : 0.26);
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
          // While he recites or listens the page is built again with every word, and nearly always one line of the
          // fifteen has changed: a line whose words, colours and measures are what they were is kept as it stands
          // (each word heard used to build every word of the page again, 2026-12-30). Nothing the line is made of is
          // left out of what is compared; its touches ask the page as it is at the moment of the touch.
          List<Object?>? kept;
          if (!hand && !zoomed && khG == null && widget.marks == null && (widget.recite != null || audioG != null)) {
            kept = [
              l, page, full, lineH, ...bgs, ...fgs, gap, fs, cellH, font, taj, glyphs, rw, st.silver, st.silver ? lay.fam(page) : null, //
              widget.reciteStart != null && widget.reciteStart!.startsWith('$i:') ? widget.reciteStart : null,
              widget.onWordTap != null, widget.onWordDoubleTap != null,
            ];
            final was = _lineKept[i];
            if (was != null && listEquals(was.$1, kept)) {
              rows.add(was.$2);
              continue;
            }
          }
          final rad = Radius.circular(cellH * 0.22);
          for (var k = 0; k < n; k++) {
            final wd = l.words[k];
            final key = '$i:$k';
            final bg = bgs[k];
            final startRun = k == 0 || bgs[k - 1] != bg;
            final endRun = k == n - 1 || bgs[k + 1] != bg;
            final khHere = wd.end && khG != null && wd.g == khG;
            // the coloured font has its marks painted in gold: here the mark comes from the plain font of
            // the page, which takes the colour it is given (white on the khatma's disc, grey in «فضّي»)
            // while he recites, a word that is still hidden or carries the colour of a mistake is written in the plain
            // font too: the coloured one would show its own colours whatever it is told
            final sttK = taj && widget.recite != null && !wd.end ? widget.recite![key] : 1;
            final own = taj && widget.recite != null && !wd.end && (widget.reciteOpen ? false : sttK != 1);
            final plainMark = khHere || (wd.end && st.silver) || own;
            final ringN = st.plainNums && wd.end ? endNumber(wd.t) : 0;
            final VoidCallback? tapK = (widget.onMarkTap != null && (widget.marks?.contains(key) ?? false))
                ? () => widget.onMarkTap!(wd)
                : widget.onWordTap == null
                ? null
                : () => widget.onWordTap!(key, wd);
            final VoidCallback? dblK = (widget.onWordDoubleTap == null || wd.end || (widget.onMarkTap != null && (widget.marks?.contains(key) ?? false)))
                ? null
                : () => widget.onWordDoubleTap!(wd);
            final Decoration? decoK = key == widget.reciteStart
                ? const BoxDecoration(border: Border(right: BorderSide(color: Color(0xFF2E9E5B), width: 3.5)))
                : khHere
                ? BoxDecoration(color: khColor, shape: BoxShape.circle)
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
                  );
            if (hand) {
              // the word's place on the printed page: its colour lies under the ink, its touches are its own
              final r = hCells![i][k];
              final top = hy + r.top * sy + r.height * sy * 0.05, hh = r.height * sy * 0.90;
              handKids.add(Positioned(
                left: hx + r.left * sx,
                top: top,
                width: math.max(0.0, r.width * sx),
                height: hh,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: tapK,
                  onDoubleTap: dblK,
                  onLongPress: () => widget.onLongPress(wd.g),
                  child: DecoratedBox(decoration: decoK ?? const BoxDecoration(), child: const SizedBox.expand()),
                ),
              ));
              if (khHere) {
                khRect = ui.Rect.fromLTWH(hx + r.left * sx, top, r.width * sx, hh);
                if (khLabel != null) {
                  final lh = hBook!.box.height / 15 * sy;
                  handKids.add(Positioned(
                    left: khRect!.center.dx - 90,
                    width: 180,
                    top: top - lh * 0.34,
                    child: Center(
                      child: IgnorePointer(
                        child: Container(
                          key: _khKey,
                          padding: EdgeInsets.symmetric(horizontal: lh * 0.16, vertical: lh * 0.02),
                          decoration: BoxDecoration(
                            color: khColor.withValues(alpha: 0.72),
                            borderRadius: BorderRadius.circular(lh),
                            border: Border.all(color: khColor, width: 1.3),
                          ),
                          child: Text(khLabel,
                              textDirection: TextDirection.rtl,
                              softWrap: false,
                              style: TextStyle(fontFamily: 'Tajawal', fontSize: lh * 0.25, height: 1.25, fontWeight: FontWeight.w800, color: Colors.white)),
                        ),
                      ),
                    ),
                  ));
                }
              }
              continue;
            }
            kids.add(GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: tapK,
              onDoubleTap: dblK,
              onLongPress: () => widget.onLongPress(wd.g),
              child: Container(
                height: cellH * 0.9,
                alignment: Alignment.center,
                padding: EdgeInsets.symmetric(horizontal: gap),
                decoration: decoK,
                child: Transform.translate(
                  // the coloured font keeps its letters a little higher in the line than the plain one
                  offset: Offset(0, taj && !plainMark ? fs * 0.095 : 0),
                  child: ringN > 0
                      // «أرقام الآيات» 1 2 3: the mark keeps its own room in the line (it is there, unseen), and the
                      // ring with the number stands in it
                      ? Stack(alignment: Alignment.center, children: [
                          Text(glyphs ? wd.c : wd.t,
                              textDirection: TextDirection.rtl,
                              softWrap: false,
                              overflow: TextOverflow.visible,
                              style: TextStyle(fontFamily: taj && plainMark ? lay.fam(page) : font, fontSize: fs, color: Colors.transparent, height: glyphs ? 1.3 : (rw ? 1.5 : 1.6))),
                          Positioned.fill(child: AyahRing(ringN, color: khHere ? Colors.white : fgs[k])),
                        ])
                      : Text(glyphs ? wd.c : wd.t,
                      textDirection: TextDirection.rtl,
                      softWrap: false,
                      overflow: TextOverflow.visible,
                      style: TextStyle(
                          fontFamily: taj && plainMark ? lay.fam(page) : font,
                          fontSize: fs,
                          color: khHere ? Colors.white : fgs[k],
                          height: glyphs ? 1.3 : (rw ? 1.5 : 1.6),
                          shadows: rw && !khHere
                              ? [Shadow(color: fgs[k], offset: Offset(fs * 0.011, 0)), Shadow(color: fgs[k], offset: Offset(-fs * 0.011, 0))]
                              : null)),
                ),
              ),
            ));
            if (khHere && khLabel != null) {
              final cell = kids.removeLast();
              kids.add(Stack(clipBehavior: Clip.none, alignment: Alignment.topCenter, children: [
                cell,
                Positioned(
                  top: -lineH * 0.30,
                  child: IgnorePointer(
                    child: Container(
                      key: _khKey,
                      padding: EdgeInsets.symmetric(horizontal: lineH * 0.16, vertical: lineH * 0.02),
                      // a little see-through: calm in the middle, a firmer edge
                      decoration: BoxDecoration(
                        color: khColor.withValues(alpha: 0.72),
                        borderRadius: BorderRadius.circular(lineH),
                        border: Border.all(color: khColor, width: 1.3),
                      ),
                      child: Text(khLabel,
                          textDirection: TextDirection.rtl,
                          softWrap: false,
                          style: TextStyle(fontFamily: 'Tajawal', fontSize: lineH * 0.25, height: 1.25, fontWeight: FontWeight.w800, color: Colors.white)),
                    ),
                  ),
                ),
              ]));
            }
          }
          if (hand) continue;
          if (zoomed) {
            // the basmala of «الفاتحة» (its first ayah) stays as it is, on one line, at its own size,
            // like the basmala at the head of every other surah
            if (l.words.isNotEmpty && l.words.every((wd) => q.ayahs[wd.g].s == 1 && q.ayahs[wd.g].a == 1)) {
              flush();
              blocks.add(SizedBox(
                height: lineH0 * 1.25,
                child: Center(
                  child: SizedBox(
                    width: math.min(w, ws[i] * fs0 / 100),
                    child: FittedBox(fit: BoxFit.scaleDown, child: Row(textDirection: TextDirection.rtl, mainAxisSize: MainAxisSize.min, children: kids)),
                  ),
                ),
              ));
              continue;
            }
            // each word keeps to its own width, so the words of a line sit side by side
            flow.addAll([for (final kid in kids) IntrinsicWidth(child: kid)]);
            continue;
          }
          child = FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              textDirection: TextDirection.rtl,
              mainAxisSize: MainAxisSize.min,
              children: kids,
            ),
          );
          // while the page is recited or listened to, a word that changes has its own line drawn again,
          // not the whole page
          if (widget.recite != null || audioG != null) child = RepaintBoundary(child: child);
          if (kept != null) {
            final row = full
                ? Expanded(child: Center(child: child))
                : SizedBox(height: lineH, child: OverflowBox(maxHeight: lineH * 1.6, child: Center(child: child)));
            _lineKept[i] = (kept, row);
            rows.add(row);
            continue;
          }
        } else {
          child = const SizedBox.shrink();
        }
        if (zoomed) {
          flush();
          if (l.kind == 's' || l.kind == 'b') {
            blocks.add(SizedBox(height: l.kind == 's' ? w / SurahFrame.ratio + lineH0 * 0.5 : lineH0 * 1.25, child: Center(child: child)));
          }
          continue;
        }
        if (full) {
          rows.add(Expanded(child: Center(child: child)));
        } else {
          rows.add(SizedBox(height: lineH, child: OverflowBox(maxHeight: lineH * 1.6, child: Center(child: child))));
          // a breath between the frame and what follows it
          if (l.kind == 's') rows.add(SizedBox(height: lineH * 0.85));
        }
      }
      if (zoomed) {
        flush();
        final colz = Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: blocks);
        // in page turning the closer page scrolls inside its own leaf; in the long scroll it simply grows
        if (widget.compact) return colz;
        return _SoftScroll(
          top: edge.top + 4,
          bottom: edge.bottom + 150,
          lead: bare ? 0 : 42,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: ends),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (!bare) ...[headRow, const SizedBox(height: 12)],
              colz,
              if (!bare) footRow,
            ]),
          ),
        );
      }
      // one page across the screen lying on its side: its lines as they are printed, read downwards
      Widget over(Widget page) => across
          ? _SoftScroll(
              top: edge.top + 4,
              bottom: edge.bottom + 90,
              lead: 42,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: ends),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [headRow, const SizedBox(height: 12), page, footRow]),
              ),
            )
          : page;
      if (hand) {
        final vb = hInfo!.vb;
        return over(SizedBox(
          width: w,
          height: h,
          child: Stack(clipBehavior: Clip.none, children: [
            ...handKids.where((x) => x is Positioned && x.child is SurahFrame),
            ...handKids.where((x) => !(x is Positioned && x.child is SurahFrame)),
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _HandInk(hPics!, ui.Rect.fromLTWH(hx + vb.left * sx, hy + vb.top * sy, vb.width * sx, vb.height * sy), col.text, info, khRect),
                ),
              ),
            ),
          ]),
        ));
      }
      final page15 = Column(mainAxisAlignment: MainAxisAlignment.center, children: rows);
      return wide ? over(SizedBox(height: h, child: page15)) : page15;
    });

    if (!widget.showInfo) return Container(color: col.bg, padding: const EdgeInsets.all(6), child: body);

    // the little label above the ayah number sits outside its line, so its touch is read here
    final tapBody = Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (e) => _khDown = e.position,
      onPointerUp: (e) {
        final d = _khDown;
        _khDown = null;
        if (d == null || (e.position - d).distance > 14) return;
        final box = _khKey.currentContext?.findRenderObject();
        if (box is! RenderBox || !box.attached) return;
        final r = (box.localToGlobal(Offset.zero) & box.size).inflate(10);
        if (!r.contains(e.position)) return;
        final wr = WirdRun.I;
        if (wr.active || (wr.doneToday && wr.justDone)) return;
        if (wr.start()) HapticFeedback.mediumImpact();
      },
      child: body,
    );

    if (loose || across) return Container(color: col.bg, child: tapBody);
    if (openBook) {
      final m = OpenBook.of(scr, MediaQuery.paddingOf(context));
      final right = page.isOdd;
      final quarter = quarterStartLabel(page);
      final tiny = small.copyWith(fontSize: 13);
      final margin = SizedBox(
        width: m.side,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: Column(children: [
            Align(alignment: right ? Alignment.centerRight : Alignment.centerLeft, child: PageRibbon(page: page, night: night, onHold: widget.onRibbonHold)),
            const SizedBox(height: 2),
            FittedBox(fit: BoxFit.scaleDown, child: _headWord('الجزء ${first.juz}', tiny, page, arrow: false)),
            FittedBox(fit: BoxFit.scaleDown, child: _headWord(surahName(first.s), tiny, page)),
            if (_handPlain.contains(hKey) && lay.riwayaOn) FittedBox(fit: BoxFit.scaleDown, child: _HandBack(ink: small.color ?? col.text, onTap: () => _handAgain(lay.rwId))),
            const Spacer(),
            if ((quarter ?? '').isNotEmpty) FittedBox(fit: BoxFit.scaleDown, child: Text(quarter!, style: tiny.copyWith(fontSize: 12))),
            const SizedBox(height: 2),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: mushafPageTap != null ? () => mushafPageTap!(context, page) : null,
              child: FittedBox(fit: BoxFit.scaleDown, child: SizedBox(height: 30, child: PageNumberBadge(page: page, col: col))),
            ),
          ]),
        ),
      );
      final writing = SizedBox(width: m.text, child: tapBody);
      return Container(
        color: col.bg,
        padding: alone ? EdgeInsets.fromLTRB(m.outer, m.top, m.outer, m.bottom) : EdgeInsets.fromLTRB(right ? OpenBook.gutter : m.outer, m.top, right ? m.outer : OpenBook.gutter, m.bottom),
        child: Row(
          textDirection: TextDirection.ltr,
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: right ? [if (alone) SizedBox(width: m.side), writing, margin] : [margin, writing, if (alone) SizedBox(width: m.side)],
        ),
      );
    }
    final inner = Padding(
      // the lines keep a clear margin from both edges of the screen
      padding: wide ? EdgeInsets.fromLTRB(OpenBook.ends(MediaQuery.paddingOf(context)), 4, OpenBook.ends(MediaQuery.paddingOf(context)), 0) : EdgeInsets.fromLTRB(12, 4, 12, widget.compact ? 0 : 4),
      child: Column(
        children: [
          if (!bare) headRow,
          if (!widget.compact && !bare) const SizedBox(height: 12),
          if (zoomed && widget.compact) tapBody else Expanded(child: tapBody),
          if (!bare) footRow,
          if (widget.compact && !bare)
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

/// The page البقرة begins at, whole and very small, in one of the five faces (as [AppSettings.face] counts
/// them): a picture of the mushaf's own page, taken from the app itself, one ayah shaded as when it is
/// recited. It stands under the button of its face, so the colour is known before the button is pressed.
class FaceMini extends StatelessWidget {
  final int face;
  final double width;
  final bool on;
  const FaceMini(this.face, {super.key, this.width = 46, this.on = false});
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final r = BorderRadius.circular(width * 0.13);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(width * 0.13 + 3.4),
        border: Border.all(color: on ? accentOf(dark) : Colors.transparent, width: 1.6),
      ),
      child: Container(
        width: width,
        height: width * 640 / 390,
        decoration: BoxDecoration(borderRadius: r, boxShadow: dark ? null : const [BoxShadow(color: Color(0x1F000000), blurRadius: 5, offset: Offset(0, 2))]),
        foregroundDecoration: BoxDecoration(borderRadius: r, border: Border.all(color: dark ? Colors.white24 : const Color(0x24000000), width: 0.6)),
        child: ClipRRect(borderRadius: r, child: Image.asset('assets/faces/$face.webp', fit: BoxFit.cover, filterQuality: FilterQuality.medium, excludeFromSemantics: true)),
      ),
    );
  }
}

/// The five small pages in a row, each under its own button; a press on a page chooses it too.
class FaceMinis extends StatelessWidget {
  final int face;
  final ValueChanged<int> onChanged;
  const FaceMinis({super.key, required this.face, required this.onChanged});
  @override
  Widget build(BuildContext context) => Padding(
        // the buttons above stand this far inside their bar
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: Row(children: [
          for (var i = 0; i < 5; i++)
            Expanded(
              child: Pulse(
                low: 0.94,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    onChanged(i);
                  },
                  child: Center(child: LayoutBuilder(builder: (_, c) => FaceMini(i, width: (c.maxWidth - 10).clamp(34.0, 56.0), on: i == face))),
                ),
              ),
            ),
        ]),
      );
}

/// The ribbon at the head of a page of the open mushaf: an empty outline that a press fills, and the page
/// is kept; pressed again it empties.
class PageRibbon extends StatelessWidget {
  final int page;
  final bool night;
  final ValueChanged<int>? onHold;
  const PageRibbon({super.key, required this.page, required this.night, this.onHold});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: UserStore.I,
        builder: (context, _) {
          final on = UserStore.I.isPageBookmarked(page);
          final c = night ? const Color(0xFFBFA878) : (AppSettings.I.silver ? const Color(0xFF555555) : const Color(0xFF8A4B14));
          return Semantics(
            button: true,
            selected: on,
            label: tr('علامة الصفحة'),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                HapticFeedback.selectionClick();
                UserStore.I.togglePageBookmark(page);
                toast(context, on ? tr('أُزيلت العلامة') : 'حُفظت علامة على الصفحة ${ar(page)}');
              },
              onLongPress: onHold == null
                  ? null
                  : () {
                      HapticFeedback.mediumImpact();
                      onHold!(page);
                    },
              child: SizedBox(
                width: 40,
                height: 30,
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Icon(on ? Sf.bookmark_rounded : Sf.bookmark_border_rounded, size: 26, color: on ? c : c.withValues(alpha: 0.55)),
                ),
              ),
            ),
          );
        },
      );
}

/// The ink of a handwritten page: its writing in the colour of the page's letters and the marks of
/// its ayahs in their gold, both from see-through pictures. The mark the khatma stands on is white,
/// on its own disc.
class _HandInk extends CustomPainter {
  final HandPics pics;
  final ui.Rect dst;
  final Color ink, gold;
  final ui.Rect? kh;
  _HandInk(this.pics, this.dst, this.ink, this.gold, this.kh);

  void _draw(Canvas canvas, ui.Image im, Color c) {
    canvas.drawImageRect(
        im,
        ui.Rect.fromLTWH(0, 0, im.width.toDouble(), im.height.toDouble()),
        dst,
        Paint()
          ..colorFilter = ColorFilter.mode(c, BlendMode.srcIn)
          ..filterQuality = FilterQuality.medium
          ..isAntiAlias = true);
  }

  @override
  void paint(Canvas canvas, Size size) {
    _draw(canvas, pics.text, ink);
    _draw(canvas, pics.marks, gold);
    final k = kh;
    if (k != null) {
      canvas.save();
      canvas.clipRect(k);
      _draw(canvas, pics.marks, Colors.white);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _HandInk old) => old.pics != pics || old.dst != dst || old.ink != ink || old.gold != gold || old.kh != kh;
}

/// The surah title's frame: our own drawn plate, with the name set in its middle.
class SurahFrame extends StatelessWidget {
  final int s;
  final PageColors col;
  final double height;

  /// Forces the day or the night plate, whatever the reading theme (the shared image has its own colours).
  final bool? forceNight;

  /// The plate alone, without the name: the name is written over it by the printed page itself.
  final bool bare;
  const SurahFrame({super.key, required this.s, required this.col, required this.height, this.forceNight, this.bare = false});

  /// Width over height of the plate.
  static const double ratio = 2364 / 264;

  @override
  Widget build(BuildContext context) {
    final night = forceNight ?? (AppSettings.I.theme == ReadTheme.night);
    return LayoutBuilder(builder: (context, c) {
      // as wide as the line when it can be, never taller than its row
      var w = c.maxWidth, h = w / ratio;
      if (h > height) {
        h = height;
        w = h * ratio;
      }
      // at night the name is in bright gold on the dark plate, so it reads at a glance
      final ink = night ? const Color(0xFFE8C46E) : col.text;
      return Center(
        child: GestureDetector(
          // one touch on the name opens the sheet of the surah (a long press, as it was, still does)
          onTap: () => showSurahCard(context, s),
          onLongPress: () => showSurahCard(context, s),
          behavior: HitTestBehavior.opaque,
          child: SizedBox(
          width: w,
          height: h,
          child: Stack(fit: StackFit.expand, children: [
            night
                // the ornament a little quieter, so it does not glare on the black page
                ? ColorFiltered(
                    colorFilter: const ColorFilter.matrix(<double>[
                      0.80, 0, 0, 0, 0,
                      0, 0.74, 0, 0, 0,
                      0, 0, 0.60, 0, 0,
                      0, 0, 0, 1, 0,
                    ]),
                    child: Image.asset('assets/images/surah_frame_night.png', fit: BoxFit.fill, filterQuality: FilterQuality.high),
                  )
                : forceNight == null && AppSettings.I.silver
                ? silvered(Image.asset('assets/images/surah_frame.png', fit: BoxFit.fill, filterQuality: FilterQuality.high))
                : Image.asset('assets/images/surah_frame.png', fit: BoxFit.fill, filterQuality: FilterQuality.high),
            // the name keeps to the middle plate
            if (!bare)
            Center(
              child: SizedBox(
                width: w * (night ? 0.48 : 0.44),
                height: h * (night ? 0.80 : 0.74),
                child: FittedBox(
                  fit: BoxFit.contain,
                  child: AppFonts.surahNames
                      ? Row(
                          mainAxisSize: MainAxisSize.min,
                          textDirection: TextDirection.rtl,
                          children: [
                            Text(String.fromCharCode(0xE000),
                                textDirection: TextDirection.ltr,
                                style: TextStyle(fontFamily: 'SurahNames', fontSize: 40, color: ink, height: 1.1)),
                            Text(String.fromCharCode(0xE000 + int.parse(s.toString(), radix: 16)),
                                textDirection: TextDirection.ltr,
                                style: TextStyle(fontFamily: 'SurahNames', fontSize: 40, color: ink, height: 1.1)),
                          ],
                        )
                      : Text('سُورَةُ ${surahName(s)}',
                          style: TextStyle(fontFamily: quranFont(), fontSize: 30, color: ink, height: 1.3)),
                ),
              ),
            ),
          ]),
        ),
        ),
      );
    });
  }
}

/// The place of a handwritten page whose pictures are on their way: empty and quiet at first, then a
/// faint mark that it is coming; and where it cannot be brought, a word and a way to try again.
class _HandWait extends StatelessWidget {
  final bool failed;
  final Color ink;
  final VoidCallback onRetry, onWrite;
  const _HandWait({required this.failed, required this.ink, required this.onRetry, required this.onWrite});
  @override
  Widget build(BuildContext context) {
    if (!failed) {
      // a page that is already on the phone comes in a blink: nothing is shown for that blink
      return TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 900),
        curve: const Interval(0.6, 1),
        builder: (_, v, child) => Opacity(opacity: v * 0.55, child: child),
        child: Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: ink.withValues(alpha: 0.5)))),
      );
    }
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 34),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Sf.wifi_off_rounded, size: 30, color: ink.withValues(alpha: 0.45)),
          const SizedBox(height: 12),
          Text(tr('تعذّر جلب هذه الصفحة بخط المصحف'), textAlign: TextAlign.center, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: ink.withValues(alpha: 0.85), height: 1.6)),
          const SizedBox(height: 4),
          Text(tr('حين يعود الاتصال تعود الصفحة وحدها، وتكتمل بقية الصفحات في هاتفك.'), textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: ink.withValues(alpha: 0.6), height: 1.7)),
          ValueListenableBuilder<(String, int, int)?>(
            valueListenable: RiwayaHand.I.kept,
            builder: (_, k, __) => k == null || k.$2 == 0
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text('${tr('في هاتفك الآن')} ${ar(k.$2)} ${tr('من')} ${ar(k.$3)}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: ink.withValues(alpha: 0.6))),
                  ),
          ),
          const SizedBox(height: 14),
          SizedBox(width: 190, child: SoftButton(label: tr('أعد المحاولة'), icon: Sf.refresh_rounded, height: 46, onTap: onRetry)),
          TextButton(onPressed: onWrite, child: Text(tr('اعرضها مكتوبة الآن'), style: TextStyle(fontWeight: FontWeight.w700, color: ink.withValues(alpha: 0.7)))),
        ]),
      ),
    );
  }
}

/// At the top of a page he chose to read written: the way back to the handwritten one.
class _HandBack extends StatelessWidget {
  final Color ink;
  final VoidCallback onTap;
  const _HandBack({required this.ink, required this.onTap});
  @override
  Widget build(BuildContext context) => Pulse(
        low: 0.94,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            height: 28,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(color: ink.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(14)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Sf.refresh_rounded, size: 14, color: ink),
              const SizedBox(width: 5),
              Text(tr('اعرض المخطوطة'), style: TextStyle(fontSize: 13, height: 1.2, fontWeight: FontWeight.w700, color: ink)),
            ]),
          ),
        ),
      );
}

/// The page drawn closer scrolls inside its own leaf, whole: its lines pass under the head of the screen and
/// under its foot as they are, with nothing cut and nothing faded. [lead] is the height of what stands
/// before the text (its headings): when they come or go, the text stays where the eye left it.
class _SoftScroll extends StatefulWidget {
  final double top, bottom, lead;
  final Widget child;
  const _SoftScroll({required this.top, required this.bottom, required this.lead, required this.child});
  @override
  State<_SoftScroll> createState() => _SoftScrollState();
}

class _SoftScrollState extends State<_SoftScroll> {
  final _c = ScrollController();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant _SoftScroll old) {
    super.didUpdateWidget(old);
    final d = widget.lead - old.lead;
    if (d != 0 && _c.hasClients && _c.position.hasPixels) {
      try {
        _c.position.correctPixels(math.max(0.0, _c.position.pixels + d));
      } catch (_) {}
    }
  }

  @override
  Widget build(BuildContext context) =>
      SingleChildScrollView(controller: _c, padding: EdgeInsets.only(top: widget.top, bottom: widget.bottom), child: widget.child);
}

/// Gets a page ready before it is reached: its font is loaded and its lines measured, so the
/// page itself is drawn without a pause when the reader scrolls to it.
Future<void> warmMushafPage(int page) async {
  final lay = MushafLayout.I;
  if (!lay.ready || page < 1 || page > lay.pages.length) return;
  if (lay.glyphsShown) await lay.ensureFont(page);
  final glyphs = lay.glyphsShown && lay.fontReady(page);
  final font = glyphs ? lay.fam(page) : lay.textFamily;
  // a reading printed in handwriting: its page's pictures are made ready too
  if (lay.riwayaOn && RiwayaHand.has(lay.rwId)) RiwayaHand.I.ensure(lay.rwId, page).ignore();
  if (_MushafLinesPageState._widths.containsKey('$font:$page')) return;
  _MushafLinesPageState._measureFor(page, lay.pages[page - 1], font, glyphs);
}
