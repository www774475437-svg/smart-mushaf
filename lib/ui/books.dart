import 'dart:math' as math;
import 'package:flutter/material.dart' hide Icon, showModalBottomSheet;
import 'package:flutter/services.dart';
import 'glass_sheet.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';

import '../data/layout.dart';
import '../data/quran.dart';
import '../data/surah_names.dart';
import '../data/tafsir.dart';
import '../services/audio.dart';
import '../services/lang_list.dart';
import '../services/lang_pack.dart';
import '../services/settings.dart';
import '../services/store.dart';
import 'common.dart';
import 'mushaf_lines.dart';
import 'mushaf_cover.dart';
import '../data/riwaya.dart';

/// The quiet brown of the small labels around a page.
Color labelBrown(ReadTheme t) => t == ReadTheme.night
    ? const Color(0xFFBFA878)
    : t == ReadTheme.paper
    ? const Color(0xFF8A6E3A)
    : AppSettings.I.silver
    ? const Color(0xFF7C7C7C)
    : const Color(0xFFA08A66);

/// The soft card a tafsir or a translation sits in.
Color cardBeige(ReadTheme t) => t == ReadTheme.night
    ? const Color(0xFF121214)
    : t == ReadTheme.paper
    ? const Color(0xFFEADDBF)
    : AppSettings.I.silver
    ? const Color(0xFFEFEFEF)
    : const Color(0xFFF3EAE0);

/// The words of an ayah quoted inside a tafsir.
Color quoteRed(ReadTheme t) => t == ReadTheme.night ? const Color(0xFFE39A8C) : const Color(0xFF9B2318);

/// The reading in the mushaf's place, by its name («قنبل عن ابن كثير»); null while it is حفص. The head
/// keeps the name مصحف المدينة النبوية and writes this under it, a little smaller (asked 2026-12-23).
String? mushafRiwayaName() {
  final l = MushafLayout.I;
  return l.riwayaOn ? riwayaById(l.rwId).name : null;
}

String bookLabel(List<String> ids) {
  if (ids.isEmpty) return 'مصحف المدينة النبوية';
  final n = TafsirService.I.byId(ids.first).name;
  return ids.length == 1 ? n : '$n +${ar(ids.length - 1)}';
}

/// The page number inside a frame of the same family as the mark at the end of an ayah.
class PageNumberBadge extends StatelessWidget {
  final int page;
  final PageColors col;

  /// What the page also marks (a quarter, a half, a hizb): written inside the same plate, before the number.
  final String? extra;
  const PageNumberBadge({super.key, required this.page, required this.col, this.extra});
  @override
  Widget build(BuildContext context) {
    // his own drawing: an oval with a green ornament and a pointed head at each side and a crown on
    // top; the oval grows from its two straight runs when a quarter's name is written beside the number
    // a quiet mark at the page's foot: smaller than a line of the mushaf
    return LayoutBuilder(builder: (context, c) => _plate(c.maxHeight.isFinite ? math.min(36.0, c.maxHeight) : 36.0));
  }

  /// The digits of the plate: Arabic ones (١ ٢ ٣) while the app is in Arabic, as he asked for this plate; 1 2 3 for who
  /// chose them for the ayahs' numbers.
  static String _digits(String s) => AppSettings.I.lang != 'ar' || AppSettings.I.plainNums
      ? s
      : s.replaceAllMapped(RegExp('[0-9]'), (m) => String.fromCharCode(0x0660 + m[0]!.codeUnitAt(0) - 0x30));

  Widget _plate(double h) {
    // the brown of the plate's own line, and the phone's own Arabic letters at one calm size for the
    // name and the number, as in the picture he sent
    // the plate keeps its cream at night too, so its words keep their brown
    final silver = AppSettings.I.silver;
    final ink = silver ? const Color(0xFF3C3C3C) : const Color(0xFF7A4A1A);
    final e = extra ?? '';
    final k = h / 150;
    final fs = h * 0.47;
    final words = TextSpan(children: [
      if (e.isNotEmpty) TextSpan(text: '${_digits(e)}    '),
      TextSpan(text: _digits(ar(page))),
    ], style: TextStyle(color: ink, height: 1.1, fontSize: fs, fontWeight: FontWeight.w500, fontFamily: 'CupertinoSystemText', fontFamilyFallback: const ['Tajawal']));
    final tp = TextPainter(text: words, textDirection: TextDirection.rtl, textScaler: TextScaler.noScaling)..layout();
    final inside = (313 - 111) * k - 14;
    final grow = math.max(0.0, tp.width - inside);
    Widget part(String n, double w) => Image.asset('assets/images/frame/$n.png', width: w, height: h, fit: BoxFit.fill, filterQuality: FilterQuality.medium);
    final plate = Row(mainAxisSize: MainAxisSize.min, textDirection: TextDirection.ltr, children: [
      part('left', 153 * k),
      part('mid', 16.3 * k + grow / 2),
      part('crown', 85 * k),
      part('mid', 16.3 * k + grow / 2),
      part('right', 149 * k),
    ]);
    return SizedBox(
      height: h,
      child: Stack(alignment: Alignment.center, children: [
        silver ? silvered(plate) : plate,
        Positioned.fill(
          top: h * 0.2,
          child: Center(child: Text.rich(words, textDirection: TextDirection.rtl, textScaler: TextScaler.noScaling)),
        ),
      ]),
    );
  }
}

/// A tip shown once. It leaves for good when its ✕ is pressed. A finger held on it asks whether all the tips are to
/// stop (asked 2027-01-01), so one who needs none is not shown them one by one.
class HintCard extends StatelessWidget {
  final String id, text;
  final IconData icon;
  final VoidCallback? onClose;
  const HintCard({super.key, required this.id, required this.text, this.icon = Sf.touch_app_rounded, this.onClose});

  Future<void> _stopAll() async {
    final c = BarRoutes.navKey.currentContext;
    if (c == null) return;
    HapticFeedback.mediumImpact();
    final ok = await showDialog<bool>(
      context: c,
      builder: (d) => GlassDialog(
        title: Text(tr('إيقاف كل التلميحات؟')),
        content: Text(tr('لن تظهر لك التلميحات بعد الآن. وتعيدها متى شئت من الإعدادات: «أعد التلميحات».')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: Text(tr('إلغاء'))),
          TextButton(onPressed: () => Navigator.pop(d, true), child: Text(tr('أوقفها'))),
        ],
      ),
    );
    if (ok != true) return;
    AppSettings.I.hintsOff = true;
    onClose?.call();
  }

  @override
  Widget build(BuildContext context) {
    final st = AppSettings.I;
    final col = pageColors(st.theme);
    final night = st.theme == ReadTheme.night;
    final acc = accentOf(night);
    // the same crystal card and the same round glass ✕ as the sheets of the app
    return GestureDetector(
      onLongPress: _stopAll,
      child: _face(col, night, acc),
    );
  }

  Widget _face(PageColors col, bool night, Color acc) {
    return Glass(
      dark: night,
      radius: 22,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 14),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 40,
            height: 40,
            margin: const EdgeInsets.only(top: 2),
            decoration: BoxDecoration(color: acc.withValues(alpha: night ? 0.22 : 0.12), borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, size: 22, color: acc),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr('تلميحة'), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: col.text)),
              const SizedBox(height: 2),
              Text(text, style: TextStyle(fontSize: 13.5, height: 1.6, color: col.text.withValues(alpha: 0.8))),
            ]),
          ),
          const SizedBox(width: 6),
          Pulse(
            low: 0.9,
            child: Glass(
              dark: night,
              radius: 21,
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () {
                  AppSettings.I.closeHint(id);
                  onClose?.call();
                },
                child: SizedBox(width: 42, height: 42, child: Icon(Sf.close_rounded, size: 20, color: col.text)),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

const String _basmala = 'بِسۡمِ ٱللَّهِ ٱلرَّحۡمَٰنِ ٱلرَّحِيمِ';

/// One page of the mushaf read ayah by ayah, each ayah followed by the chosen books.
/// Moves a book read in one long vertical strip to a page of the mushaf.
class BookScrollCtl {
  _BookPageState? _s;
  void toPage(int p) => _s?._toPage(p);
}

class BookPage extends StatefulWidget {
  final int page;
  final List<String> books;
  final int? selectedG;
  final void Function(int g) onLongPress;

  /// Vertical reading: the whole mushaf as one strip of ayahs with their tafsir, starting at [page];
  /// [onPage] tells which page of the mushaf the top of the screen is in.
  final bool continuous;

  /// Opened from the library as a book of its own, not as the mushaf: it does not go after the reciter, and the
  /// mushaf's juz, its ribbon and the plate of its page do not lie over the tafsir's words (asked 2026-12-30).
  final bool own;
  final BookScrollCtl? controller;
  final ValueChanged<int>? onPage;
  const BookPage(
      {super.key, required this.page, required this.books, this.selectedG, required this.onLongPress, this.continuous = false, this.own = false, this.controller, this.onPage});
  @override
  State<BookPage> createState() => _BookPageState();
}

class _BookPageState extends State<BookPage> {
  final Map<String, Future<String>> _texts = {};
  final Map<int, GlobalKey> _keys = {};
  final Map<String, List<InlineSpan>> _spanCache = {};
  final ScrollController _scroll = ScrollController();
  int? _followed;
  int _chase = 0;

  /// The chosen books are read into memory before the page opens, so nothing stutters afterwards.
  Future<void>? _ready;
  String _readyKey = '';

  bool get _allLoaded => widget.books.every((b) => TafsirService.I.isLoaded(b));

  void _prepare() {
    final k = widget.books.join('|');
    if (k == _readyKey) return;
    _readyKey = k;
    if (_allLoaded) {
      _ready = null;
      return;
    }
    _ready = Future.wait([for (final b in widget.books) TafsirService.I.fullList(TafsirService.I.byId(b))]).then((_) {});
  }

  // vertical reading
  final ItemScrollController _isc = ItemScrollController();
  final ItemPositionsListener _ipl = ItemPositionsListener.create();
  late final ValueNotifier<int> _top = ValueNotifier<int>(_firstOf(widget.page));

  int _firstOf(int p) {
    final ids = QuranData.I.pageAyahs[p.clamp(1, 604)];
    return ids.isEmpty ? 0 : ids.first;
  }

  void _toPage(int p) {
    if (_isc.isAttached) _isc.jumpTo(index: _firstOf(p));
  }

  void _onPos() {
    if (!mounted) return;
    var first = -1;
    for (final p in _ipl.itemPositions.value) {
      if (p.itemTrailingEdge > 0.10 && (first < 0 || p.index < first)) first = p.index;
    }
    if (first < 0 || first == _top.value) return;
    final was = QuranData.I.ayahs[_top.value].page;
    final now = QuranData.I.ayahs[first].page;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _top.value = first;
      if (now != was) widget.onPage?.call(now);
    });
  }

  /// The size of the ayahs: the reading size, changed with the tafsir when two fingers pinch.
  late double _ayah = AppSettings.I.fontSize;
  double? _ayahStart;

  void _onSet() {
    if (!mounted || _pinchStart != null) return;
    final st = AppSettings.I;
    if (st.fontSize != _ayah || st.bookFont != _font) {
      setState(() {
        _ayah = st.fontSize;
        _font = st.bookFont;
      });
    } else {
      setState(() {});
    }
  }

  @override
  void initState() {
    super.initState();
    _prepare();
    widget.controller?._s = this;
    if (widget.continuous) _ipl.itemPositions.addListener(_onPos);
    AppSettings.I.addListener(_onSet);
    AudioCtl.I.addListener(_follow);
    WidgetsBinding.instance.addPostFrameCallback((_) => _follow());
  }

  @override
  void didUpdateWidget(covariant BookPage old) {
    super.didUpdateWidget(old);
    _prepare();
    widget.controller?._s = this;
  }

  @override
  void dispose() {
    if (widget.controller?._s == this) widget.controller?._s = null;
    _ipl.itemPositions.removeListener(_onPos);
    AppSettings.I.removeListener(_onSet);
    _top.dispose();
    AudioCtl.I.removeListener(_follow);
    _scroll.dispose();
    super.dispose();
  }

  /// How each ayah was first written on the strip: the page's own glyphs, or the plain King Fahd text
  /// while those were not ready. Kept once chosen: an ayah that changed its writing (and so its height)
  /// when its font arrived pushed everything under it, and the strip jumped back while he scrolled.
  final Map<int, bool> _glyphs = {};

  List<InlineSpan>? _stableSpans(Ayah ay, PageColors col) {
    final was = _glyphs[ay.g];
    if (was == false) return null;
    final s = _mushafSpans(ay, col);
    _glyphs[ay.g] ??= s != null;
    return s;
  }

  /// The ayah written exactly as the printed mushaf writes it: the glyphs of the page fonts.
  /// Null (so the plain King Fahd text is used) while those fonts are not ready or not bundled.
  List<InlineSpan>? _mushafSpans(Ayah ay, PageColors col) {
    final lay = MushafLayout.I;
    if (lay.ready && lay.riwayaOn) {
      // another reading: the ayah's own words in it, in its font, its numbers in the accent colour
      final out = <InlineSpan>[];
      var found = 0;
      for (var pg = math.max(1, ay.page - 1); pg <= ay.page + 2 && pg <= 604; pg++) {
        var any = false;
        for (final l in lay.pages[pg - 1]) {
          if (l.kind != 'w') continue;
          for (final wd in l.words) {
            if (wd.g != ay.g) continue;
            any = true;
            found++;
            if (out.isNotEmpty && !wd.end) out.add(const TextSpan(text: ' '));
            out.add(TextSpan(text: wd.t, style: TextStyle(fontFamily: lay.textFamily, color: wd.end ? col.accent : null)));
          }
        }
        if (!any && found > 0) break;
      }
      return found == 0 ? null : out;
    }
    if (!lay.ready || !lay.qcf) return null;
    final out = <InlineSpan>[];
    var found = 0;
    for (var pg = ay.page; pg <= ay.page + 2 && pg <= 604; pg++) {
      var any = false;
      for (final l in lay.pages[pg - 1]) {
        if (l.kind != 'w') continue;
        for (final wd in l.words) {
          if (wd.g != ay.g || wd.c.isEmpty) continue;
          if (!lay.fontReady(pg)) {
            // the font is fetched for the ayahs still to come; the ones already written keep their writing
            lay.ensureFont(pg);
            return null;
          }
          any = true;
          found++;
          if (out.isNotEmpty) out.add(TextSpan(text: ' ', style: TextStyle(fontFamily: quranFont(), fontSize: (_ayah + 3) * (wd.end ? 0.15 : 0.35))));
          out.add(TextSpan(text: wd.c, style: TextStyle(fontFamily: lay.fam(pg), color: wd.end ? col.accent : null)));
        }
      }
      if (!any && found > 0) break;
    }
    return found == 0 ? null : out;
  }

  /// The page moves down with the reciter: the ayah he is reading is brought to the top.
  /// The list builds only what is on screen, so an ayah far below is first approached by an estimate.
  void _follow() {
    if (!mounted || widget.own || !AudioCtl.I.active) return;
    final g = AudioCtl.I.currentG;
    if (g == null || g == _followed) return;
    if (widget.continuous) {
      // the strip moves down with the reciter while the reader is still near what is recited
      if (!AppSettings.I.followAudio || !_isc.isAttached) return;
      if ((QuranData.I.ayahs[g].page - QuranData.I.ayahs[_top.value].page).abs() > 1) return;
      _followed = g;
      _isc.scrollTo(index: g, alignment: 0.04, duration: const Duration(milliseconds: 450), curve: Curves.easeOutCubic);
      return;
    }
    final ids = QuranData.I.pageAyahs[widget.page];
    final i = ids.indexOf(g);
    if (i < 0) return;
    final ctx = _keys[g]?.currentContext;
    if (ctx != null) {
      _followed = g;
      _chase = 0;
      Scrollable.ensureVisible(ctx, alignment: 0.08, duration: const Duration(milliseconds: 450), curve: Curves.easeOutCubic);
      return;
    }
    if (!_scroll.hasClients || _chase > 6) return;
    // estimate: the average height of the ayahs already built
    var sum = 0.0, n = 0;
    for (final e in _keys.entries) {
      final r = e.value.currentContext?.findRenderObject();
      if (r is RenderBox && r.hasSize) {
        sum += r.size.height;
        n++;
      }
    }
    final avg = n == 0 ? 400.0 : sum / n;
    final pos = _scroll.position;
    final target = (avg * i).clamp(0.0, pos.maxScrollExtent);
    _chase++;
    _scroll.animateTo(target, duration: const Duration(milliseconds: 350), curve: Curves.easeOutCubic).then((_) {
      if (mounted) WidgetsBinding.instance.addPostFrameCallback((_) => _follow());
    });
  }

  final Map<int, Offset> _fingers = {};
  double? _pinchStart, _fontStart;
  late double _font = AppSettings.I.bookFont;

  Future<String> _text(String id, int g) => _texts.putIfAbsent('$id:$g', () => TafsirService.I.get(id, g));

  double _spread() {
    final p = _fingers.values.toList();
    return (p[0] - p[1]).distance;
  }

  List<InlineSpan> _spans(String s, Color red) {
    final out = <InlineSpan>[];
    // ayah words between ayah brackets or braces, and words with tashkeel between plain brackets
    final re = RegExp('[﴿{][^﴾}]{1,400}[﴾}]|\\([^()]{0,60}[\u064B-\u0652][^()]{0,60}\\)');
    var at = 0;
    for (final m in re.allMatches(s)) {
      if (m.start > at) out.add(TextSpan(text: s.substring(at, m.start)));
      out.add(TextSpan(text: s.substring(m.start, m.end), style: TextStyle(color: red)));
      at = m.end;
    }
    if (at < s.length) out.add(TextSpan(text: s.substring(at)));
    return out;
  }

  Widget _card(TafsirSource t, int g, PageColors col, ReadTheme th, bool many) {
    final red = quoteRed(th);
    final ay = QuranData.I.ayahs[g];
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      decoration: BoxDecoration(color: cardBeige(th), borderRadius: BorderRadius.circular(22)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (many)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(t.title, style: TextStyle(color: labelBrown(th), fontSize: 12.5, fontWeight: FontWeight.w700)),
          ),
        FutureBuilder<String>(
          future: _text(t.id, g),
          builder: (c, s) {
            if (s.hasError) {
              return Row(children: [
                Expanded(
                    child: Text(t.remote ? tr('هذا الكتاب لم يُحمَّل بعد.') : 'تعذّر جلب النص. تحقق من الإنترنت.',
                        style: TextStyle(color: col.text.withValues(alpha: 0.6), fontSize: 13.5))),
                TextButton(
                  onPressed: () => setState(() => _texts.remove('${t.id}:$g')),
                  child: Text(tr('أعد المحاولة')),
                ),
              ]);
            }
            if (!s.hasData) {
              return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 6),
                  child: Align(alignment: AlignmentDirectional.centerStart, child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))));
            }
            final style = TextStyle(fontFamily: fontFor(t.lang, AppSettings.I.tafsirFont), fontSize: _font, height: 1.85, color: col.text);
            if (!t.rtl) {
              return Directionality(
                textDirection: TextDirection.ltr,
                child: Text.rich(
                  TextSpan(children: [TextSpan(text: '${ay.a}. ', style: TextStyle(color: red)), TextSpan(text: s.data!)]),
                  style: style.copyWith(height: 1.6),
                ),
              );
            }
            final sk = '${t.id}:$g:${red.hashCode}';
            final sp = _spanCache.putIfAbsent(sk, () => _spans(s.data!, red));
            return RepaintBoundary(child: Text.rich(TextSpan(children: sp), style: style, textDirection: TextDirection.rtl));
          },
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_ready != null && !_allLoaded) {
      final col = pageColors(AppSettings.I.theme);
      return FutureBuilder<void>(
        future: _ready,
        builder: (c, snap) {
          if (snap.connectionState == ConnectionState.done) return _buildPage(c);
          return Container(
            color: col.bg,
            alignment: Alignment.center,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const SizedBox(width: 30, height: 30, child: CircularProgressIndicator(strokeWidth: 3)),
              const SizedBox(height: 16),
              Text(tr('جارٍ تجهيز الكتاب…'), style: TextStyle(color: col.text.withValues(alpha: 0.7), fontSize: 15)),
            ]),
          );
        },
      );
    }
    return _buildPage(context);
  }

  Widget _buildPage(BuildContext context) {
    final st = AppSettings.I;
    final th = st.theme;
    final col = pageColors(th);
    final q = QuranData.I;
    final ids = q.pageAyahs[widget.page];
    final src = [for (final b in widget.books) TafsirService.I.byId(b)];
    final small = TextStyle(color: labelBrown(th), fontSize: 15, fontWeight: FontWeight.w500);
    final first = ids.isEmpty ? null : q.ayahs[ids.first];
    final mq = MediaQuery.of(context);
    final topPad = mq.padding.top + 40;
    return Container(
      color: col.bg,
      child: Stack(children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Column(children: [
              Expanded(
                child: Listener(
                  onPointerDown: (e) {
                    _fingers[e.pointer] = e.position;
                    if (_fingers.length == 2) {
                      _pinchStart = _spread();
                      _fontStart = _font;
                      _ayahStart = _ayah;
                    }
                  },
                  onPointerMove: (e) {
                    if (!_fingers.containsKey(e.pointer)) return;
                    _fingers[e.pointer] = e.position;
                    if (_fingers.length == 2 && _pinchStart != null && _pinchStart! > 20) {
                      final k = _spread() / _pinchStart!;
                      final f = (_fontStart! * k).clamp(13.0, 30.0);
                      // the ayahs grow and shrink with the tafsir under them
                      final a = ((_ayahStart ?? _ayah) * k).clamp(16.0, 40.0);
                      if ((f - _font).abs() > 0.4 || (a - _ayah).abs() > 0.5) {
                        setState(() {
                          _font = f;
                          _ayah = a;
                        });
                      }
                    }
                  },
                  onPointerUp: (e) => _lift(e.pointer),
                  onPointerCancel: (e) => _lift(e.pointer),
                  // only the ayahs on screen are built (a heavy tafsir under every ayah was what made it stutter)
                  child: widget.continuous
                      ? ScrollablePositionedList.builder(
                          itemCount: q.ayahs.length,
                          initialScrollIndex: _firstOf(widget.page),
                          itemScrollController: _isc,
                          itemPositionsListener: _ipl,
                          minCacheExtent: 700,
                          addAutomaticKeepAlives: false,
                          padding: EdgeInsets.only(top: topPad, bottom: 90 + mq.padding.bottom),
                          itemBuilder: (context, g) => _ayahItem(g, col, th, src, pageMark: true),
                        )
                      : CustomScrollView(
                    controller: _scroll,
                    cacheExtent: 900,
                    slivers: [
                    SliverPadding(
                      padding: EdgeInsets.only(top: topPad, bottom: 70 + mq.padding.bottom),
                      sliver: SliverList(
                        delegate: SliverChildBuilderDelegate(
                          childCount: ids.length,
                          addAutomaticKeepAlives: false,
                          (context, idx) => _ayahItem(ids[idx], col, th, src),
                        ),
                      ),
                    ),
                    ]),
                ),
              ),
            ]),
          ),
          // the juz and the surah float over the page, which runs under them to the very top
          if (!widget.own) Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: Container(
                padding: EdgeInsets.fromLTRB(14, mq.padding.top + 4, 14, 24),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [col.bg, col.bg.withValues(alpha: 0.97), col.bg.withValues(alpha: 0)],
                    stops: const [0, 0.62, 1],
                  ),
                ),
                child: SizedBox(
                height: 30,
                child: ValueListenableBuilder<int>(
                  valueListenable: _top,
                  builder: (context, tg, _) {
                    final f = widget.continuous ? q.ayahs[tg] : first;
                    return Row(children: [
                      // room for the page's ribbon, which lies over this line and takes its own touches
                      const SizedBox(width: 34),
                      Text('الجزء ${f?.juz ?? 1}', style: small),
                      const Spacer(),
                      Text(surahName(f?.s ?? 1), style: small),
                    ]);
                  },
                ),
              ),
              ),
            ),
          ),
          if (!widget.own) PositionedDirectional(
            start: 12,
            top: mq.padding.top + 4,
            child: ValueListenableBuilder<int>(
              valueListenable: _top,
              builder: (context, tg, _) => PageRibbon(page: widget.continuous ? q.ayahs[tg].page : widget.page, night: AppSettings.I.theme == ReadTheme.night),
            ),
          ),
          if (!widget.own) PositionedDirectional(
            end: 8,
            bottom: 6 + mq.padding.bottom,
            child: IgnorePointer(
              child: ValueListenableBuilder<int>(
                valueListenable: _top,
                builder: (context, tg, _) => PageNumberBadge(page: widget.continuous ? q.ayahs[tg].page : widget.page, col: col),
              ),
            ),
          ),
        ]),
    );
  }

  /// One ayah as the mushaf writes it, with the chosen books under it.
  Widget _ayahItem(int g, PageColors col, ReadTheme th, List<TafsirSource> src, {bool pageMark = false}) {
    final q = QuranData.I;
    final ay = q.ayahs[g];
    final newPage = pageMark && g > 0 && q.ayahs[g - 1].page != ay.page;
    return Column(key: widget.continuous ? ValueKey(g) : _keys.putIfAbsent(g, () => GlobalKey()), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (newPage)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 6),
          child: Row(children: [
            Expanded(child: Container(height: 1, color: labelBrown(th).withValues(alpha: 0.25))),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Text('${tr('صفحة')} ${ar(ay.page)}', style: TextStyle(color: labelBrown(th), fontSize: 12.5, fontWeight: FontWeight.w700)),
            ),
            Expanded(child: Container(height: 1, color: labelBrown(th).withValues(alpha: 0.25))),
          ]),
        ),
      if (ay.a == 1) ...[
        Padding(padding: const EdgeInsets.only(top: 6, bottom: 4), child: SurahFrame(s: ay.s, col: col, height: 44)),
        if (ay.s != 1 && ay.s != 9)
          Text(_basmala,
              textAlign: TextAlign.center,
              textDirection: TextDirection.rtl,
              style: TextStyle(fontFamily: quranFont(), fontSize: _ayah + 1, height: 2, color: col.text)),
      ],
      GestureDetector(
        behavior: HitTestBehavior.translucent,
        onLongPress: () => widget.onLongPress(g),
        child: ListenableBuilder(
          listenable: AudioCtl.I,
          builder: (c, _) {
            final playing = AudioCtl.I.active && AudioCtl.I.currentG == g;
            final bg = playing
                ? col.accent.withValues(alpha: 0.22)
                : g == widget.selectedG
                ? kEmerald.withValues(alpha: 0.15)
                : null;
            return Container(
              margin: const EdgeInsets.symmetric(vertical: 4),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: bg == null ? null : BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
              child: Text.rich(
                TextSpan(children: _stableSpans(ay, col) ?? [
                  TextSpan(text: '${ay.text} '),
                  if (ay.sajda) TextSpan(text: tr('۩ '), style: TextStyle(color: col.accent)),
                  TextSpan(text: ayahMark(ay.a), style: TextStyle(color: col.accent)),
                ]),
                textDirection: TextDirection.rtl,
                textAlign: TextAlign.start,
                style: TextStyle(fontFamily: quranFont(), fontSize: _ayah + 3, height: 2.0, color: col.text),
              ),
            );
          },
        ),
      ),
      for (final t in src) _card(t, g, col, th, src.length > 1),
    ]);
  }

  void _lift(int pointer) {
    _fingers.remove(pointer);
    if (_fingers.length < 2 && _pinchStart != null) {
      _pinchStart = null;
      if (_font != AppSettings.I.bookFont) AppSettings.I.bookFont = _font;
      if (_ayah != AppSettings.I.fontSize) AppSettings.I.fontSize = _ayah;
    }
  }
}

/// «اختيار المصحف أو الكتاب»: the mushaf itself, the tafsirs and the translations.
Future<void> showBookPicker(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const _BookPicker(),
  );
}

class _BookPicker extends StatefulWidget {
  const _BookPicker();
  @override
  State<_BookPicker> createState() => _BookPickerState();
}

class _BookPickerState extends State<_BookPicker> {
  bool edit = false;
  late List<String> sel = [...AppSettings.I.books];
  late List<String> pins = [...AppSettings.I.bookPins];
  late bool multi = AppSettings.I.bookMulti || sel.length > 1;
  final Map<String, double> _loading = {};
  final Set<String> _offline = {};

  @override
  void initState() {
    super.initState();
    for (final t in kTafsirs) {
      TafsirService.I.isAvailableOffline(t).then((v) {
        if (v && mounted) setState(() => _offline.add(t.id));
      });
    }
  }

  bool _has(TafsirSource t) => t.remote ? TafsirService.I.downloaded.contains(t.id) : (t.bundled || _offline.contains(t.id));

  Future<bool> _download(TafsirSource t) async {
    if (_loading.containsKey(t.id)) return false;
    setState(() => _loading[t.id] = 0.02);
    try {
      await TafsirService.I.download(t, (p) {
        if (mounted) setState(() => _loading[t.id] = p);
      });
      _offline.add(t.id);
      return true;
    } catch (_) {
      if (mounted) toast(context, tr('تعذّر التحميل. تحقق من الإنترنت.'));
      return false;
    } finally {
      if (mounted) setState(() => _loading.remove(t.id));
    }
  }

  Future<void> _pick(TafsirSource? t) async {
    if (t == null) {
      AppSettings.I.books = const [];
      if (mounted) Navigator.pop(context);
      return;
    }
    // a book of the library has to be on the phone; the others can also be read online
    if (t.remote && !_has(t)) {
      if (!await _download(t)) return;
    }
    if (!mounted) return;
    if (multi) {
      setState(() {
        if (!sel.remove(t.id)) sel.add(t.id);
      });
      AppSettings.I.books = [...sel];
    } else {
      AppSettings.I.books = [t.id];
      Navigator.pop(context);
    }
  }

  void _pin(String id) {
    setState(() {
      if (!pins.remove(id)) pins.insert(0, id);
    });
    AppSettings.I.bookPins = [...pins];
  }

  @override
  Widget build(BuildContext context) {
    final th = AppSettings.I.theme;
    final night = th == ReadTheme.night;
    // the app's own sheet: a pane of frosted glass with white cards on it, as every sheet of the app
    final card = night ? const Color(0xFF2C2C2E) : Colors.white;
    final text = night ? const Color(0xFFF2F2F7) : const Color(0xFF1C1810);
    final brown = labelBrown(th);
    // the chosen ones and the downloads carry the app's own colour
    final green = brown;
    final svc = TafsirService.I;

    Widget circle(IconData i, VoidCallback f, String tip) => Tooltip(
          message: tip,
          child: Pulse(
            low: 0.9,
            child: Glass(
              radius: 22,
              child: InkWell(customBorder: const CircleBorder(), onTap: f, child: SizedBox(width: 44, height: 44, child: Icon(i, color: text, size: 22))),
            ),
          ),
        );

    Widget head(String t) => Padding(
          padding: const EdgeInsets.fromLTRB(22, 18, 22, 8),
          child: Text(t, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: text)),
        );

    Widget group(List<Widget> rows) => Container(
          margin: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(22)),
          clipBehavior: Clip.antiAlias,
          child: Column(children: [
            for (var i = 0; i < rows.length; i++) ...[
              if (i > 0) Divider(height: 1, indent: 18, endIndent: 18, color: text.withValues(alpha: 0.08)),
              rows[i],
            ],
          ]),
        );

    Widget row(String id, String name, String sub, {TafsirSource? t}) {
      final on = t == null ? sel.isEmpty : sel.contains(id);
      Widget trail;
      if (edit) {
        trail = IconButton(
          tooltip: tr('تثبيت'),
          icon: Icon(pins.contains(id) ? Sf.push_pin_rounded : Sf.push_pin_outlined, color: pins.contains(id) ? green : text.withValues(alpha: 0.35)),
          onPressed: () => _pin(id),
        );
      } else if (_loading.containsKey(id)) {
        trail = Padding(
            padding: const EdgeInsets.all(12),
            child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, value: _loading[id]! < 0.05 ? null : _loading[id])));
      } else if (on) {
        trail = Padding(padding: const EdgeInsets.all(12), child: Icon(Sf.check_circle_rounded, color: green));
      } else if (t != null && !_has(t)) {
        trail = IconButton(tooltip: tr('تحميل'), icon: Icon(Sf.cloud_download_outlined, color: green), onPressed: () => _download(t));
      } else {
        trail = const SizedBox(width: 48);
      }
      return InkWell(
        onTap: edit ? () => _pin(id) : () => _pick(t),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(18, 10, 6, 10),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(name, style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700, color: text)),
                if (sub.isNotEmpty) Text(sub, style: TextStyle(fontSize: 13, color: brown, height: 1.5)),
              ]),
            ),
            trail,
          ]),
        ),
      );
    }

    Widget bookRow(TafsirSource t) => row(t.id, t.name, t.author, t: t);
    // the mushaf itself: first in the list, a stronger shade and a little larger
    // the mushaf in the colours of «تقرأ الآن»: the dark card, the mushaf as it looks beside its arrow
    Widget mushafCard() => Container(
          margin: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            gradient: const LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: [Color(0xFF3C362D), Color(0xFF2A251E), Color(0xFF16130F)],
            ),
            border: Border.all(color: const Color(0x40D9BC70)),
            boxShadow: const [BoxShadow(color: Color(0x2A000000), blurRadius: 14, offset: Offset(0, 6))],
          ),
          clipBehavior: Clip.antiAlias,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              // the mushaf already chosen: a touch anywhere on its dark card opens its readings and printings
              onTap: edit ? null : () => sel.isEmpty ? showRiwayaChoice(context) : _pick(null),
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(0, 0, 14, 0),
                child: Row(children: [
                  // the mushaf and its arrow are one button, over the whole height of the card: any
                  // touch on the cover, the arrow or between them opens the readings and printings.
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: edit ? null : () => showRiwayaChoice(context),
                    child: Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(14, 14, 6, 14),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        MushafCover(size: 66, riwaya: MushafLayout.I.riwayaOn ? MushafLayout.I.rwId : 'hafs'),
                        const SizedBox(width: 2),
                        const Icon(Sf.expand_more_rounded, color: Color(0xFFF6E3B8), size: 22),
                      ]),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(tr('مصحف المدينة النبوية'), style: const TextStyle(fontSize: 18.5, fontWeight: FontWeight.w800, color: Colors.white, height: 1.4)),
                      InkWell(
                        onTap: edit ? null : () => showRiwayaChoice(context),
                        child: Text(mushafEditionLabel(),
                            maxLines: 2, style: const TextStyle(fontSize: 12.5, color: Color(0xFFF1D9A6), height: 1.5, fontWeight: FontWeight.w600)),
                      ),
                    ]),
                  ),
                  if (sel.isEmpty) const Icon(Sf.check_circle_rounded, color: Color(0xFFD9BC70), size: 26),
                ]),
              ),
            ),
          ),
        );

    final arabic = [...kTafsirs, ...svc.library.where((t) => t.group == 'tafsir')];
    final lugha = svc.library.where((t) => t.group == 'lugha').toList();
    final langs = <String, List<TafsirSource>>{};
    for (final t in svc.library.where((t) => t.group == 'lang')) {
      langs.putIfAbsent(t.langName, () => []).add(t);
    }
    // English first, then the phone's own language, then the rest by name
    final langNames = langs.keys.toList()
      ..sort((a, b) {
        final ra = LangPack.rank(langs[a]!.first.lang), rb = LangPack.rank(langs[b]!.first.lang);
        return ra != rb ? ra.compareTo(rb) : a.compareTo(b);
      });

    return OneSheet(
      initial: 1.0,
      builder: (c, sc) => GlassSheet(
        handle: true,
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
            child: Row(children: [
              edit
                  ? circle(Sf.check_rounded, () => setState(() => edit = false), 'تم')
                  : Glass(
                      radius: 22,
                      child: InkWell(
                        customBorder: const StadiumBorder(),
                        onTap: () => setState(() => edit = true),
                        child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
                            child: Text(tr('تعديل'), style: TextStyle(fontWeight: FontWeight.w700, color: text, fontSize: 15))),
                      ),
                    ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(edit ? tr('ثبّت ما تحتاجه كثيرًا') : 'اختيار المصحف أو الكتاب', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: text)),
                  ),
                ),
              ),
              circle(Sf.close_rounded, () => Navigator.pop(context), 'إغلاق'),
            ]),
          ),
          Expanded(
            child: ListView(
              controller: sc,
              padding: const EdgeInsets.only(bottom: 30),
              children: [
                ListenableBuilder(listenable: AppSettings.I, builder: (_, __) => mushafCard()),
                // a book is open under the ayahs: one touch gives the mushaf back as it is, in the
                // reading chosen, so no one is left in a tafsir he opened by mistake
                if (sel.isNotEmpty && !edit)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Center(
                      child: Glass(
                        dark: night,
                        radius: 21,
                        child: InkWell(
                          customBorder: const StadiumBorder(),
                          onTap: () => _pick(null),
                          child: Container(
                            height: 42,
                            padding: const EdgeInsets.symmetric(horizontal: 18),
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                              Icon(Sf.undo_rounded, size: 18, color: brown),
                              const SizedBox(width: 8),
                              Text(tr('العودة إلى المصحف'), style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: text)),
                            ]),
                          ),
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                if (!edit)
                  group([
                    SwitchListTile(
                      contentPadding: const EdgeInsetsDirectional.fromSTEB(18, 0, 10, 0),
                      title: Text(tr('تحديد أكثر من كتاب'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: text)),
                      subtitle: Text(tr('تظهر كلها تحت كل آية بالترتيب الذي تختاره'), style: TextStyle(fontSize: 12.5, color: brown)),
                      value: multi,
                      onChanged: (v) {
                        setState(() {
                          multi = v;
                          if (!v && sel.length > 1) sel = [sel.first];
                        });
                        AppSettings.I.bookMulti = v;
                        AppSettings.I.books = [...sel];
                      },
                    ),
                  ]),
                if (!edit && multi && sel.isNotEmpty) ...[
                  head('المختارة · اسحب للترتيب'),
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(22)),
                    clipBehavior: Clip.antiAlias,
                    child: ReorderableListView(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      buildDefaultDragHandles: false,
                      onReorder: (a, b) {
                        setState(() {
                          if (b > a) b--;
                          sel.insert(b, sel.removeAt(a));
                        });
                        AppSettings.I.books = [...sel];
                      },
                      children: [
                        for (var i = 0; i < sel.length; i++)
                          ListTile(
                            key: ValueKey(sel[i]),
                            contentPadding: const EdgeInsetsDirectional.fromSTEB(18, 0, 6, 0),
                            leading: ReorderableDragStartListener(index: i, child: Icon(Sf.drag_handle_rounded, color: brown)),
                            title: Text(svc.byId(sel[i]).title, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: text)),
                            trailing: IconButton(
                              tooltip: tr('إزالة'),
                              icon: Icon(Sf.remove_circle_outline_rounded, color: text.withValues(alpha: 0.45)),
                              onPressed: () {
                                setState(() => sel.removeAt(i));
                                AppSettings.I.books = [...sel];
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
                    child: SoftButton(label: tr('اعرضها في الصفحة'), icon: Sf.check_rounded, onTap: () => Navigator.pop(context)),
                  ),
                ],
                if (pins.any((id) => id.isNotEmpty)) ...[
                  head('المثبّتة'),
                  group([for (final id in pins) if (id.isNotEmpty) bookRow(svc.byId(id))]),
                ],
                head('العربية'),
                group([for (final t in arabic) bookRow(t)]),
                if (lugha.isNotEmpty) ...[
                  head('اللغة والغريب'),
                  group([for (final t in lugha) bookRow(t)]),
                ],
                for (final n in langNames) ...[
                  head(n),
                  group([for (final t in langs[n]!) bookRow(t)]),
                ],
              ],
            ),
          ),
        ]),
      ),
    );
  }
}

/// The languages by their own names (the rest of the library is listed by its Arabic name).
const Map<String, String> kLangNative = {
  'ar': 'العربية',
  'en': 'English',
  'id': 'Indonesia',
  'hi': 'हिन्दी',
  'ur': 'اردو',
  'tr': 'Türkçe',
  'sq': 'Shqip',
  'fr': 'Français',
  'az': 'Azərbaycanca',
  'bn': 'বাংলা',
  'ku': 'کوردی',
  'fa': 'فارسی',
  'ru': 'Русский',
  'es': 'Español',
  'bs': 'Bosanski',
  'it': 'Italiano',
  'zh': '中文',
  'ja': '日本語',
  'uz': 'Oʻzbekcha',
  'ps': 'پښتو',
  'ml': 'മലയാളം',
  'ta': 'தமிழ்',
  'th': 'ไทย',
  'vi': 'Tiếng Việt',
  'tl': 'Filipino',
};

/// The name of a language as its people write it.
String langName(String code) => kLangNative[code] ?? LangPack.nativeName(code) ?? code;

/// Choosing a language: the meanings under every ayah turn to it at once, and so does the
/// voice that reads them. Arabic brings the mushaf back alone.
Future<void> applyLanguage(BuildContext context, String code) async {
  final st = AppSettings.I;
  if (code == 'ar') {
    st.lang = 'ar';
    // only a translation is taken away: an Arabic tafsir he chose stays
    st.books = [for (final b in st.books) if (TafsirService.I.byId(b).lang == 'ar') b];
    toast(context, tr('العربية'));
    return;
  }
  final svc = TafsirService.I;
  final mine = svc.library.where((t) => t.group == 'lang' && t.lang == code).toList();
  // the interface's own pack for this language: a short wait for it, so the pages turn at once
  final pack = LangPack.I.use(code).timeout(const Duration(seconds: 4), onTimeout: () {});
  if (mine.isEmpty) {
    if (!LangPack.has(code)) {
      toast(context, tr('لا ترجمة لهذه اللغة بعد'));
      return;
    }
    // no translation of the meanings in this language yet: the interface alone turns to it
    await pack;
    st.lang = code;
    if (context.mounted) toast(context, langName(code));
    return;
  }
  final t = mine.firstWhere((t) => svc.downloaded.contains(t.id), orElse: () => mine.first);
  if (!svc.downloaded.contains(t.id)) {
    toast(context, 'جارٍ تحميل ${t.name}…');
    try {
      await svc.download(t, (_) {});
    } catch (_) {
      if (context.mounted) toast(context, tr('تعذّر التحميل. تحقق من الإنترنت.'));
      return;
    }
  }
  await pack;
  st.lang = code;
  st.books = [...[for (final b in st.books) if (svc.byId(b).lang == 'ar') b], t.id];
  if (st.books.length > 1) st.bookMulti = true;
  if (context.mounted) toast(context, '${kLangNative[code] ?? LangPack.nativeName(code) ?? t.langName}: ${t.name}');
}

Future<void> showLanguagePicker(BuildContext context) {
  final svc = TafsirService.I;
  final codes = <String, String>{'ar': 'العربية'};
  for (final t in svc.library.where((t) => t.group == 'lang')) {
    codes.putIfAbsent(t.lang, () => t.langName);
  }
  // the languages the interface has a pack for, even with no translation of the meanings yet
  final packOnly = <String>{};
  for (final c in kPackLangs.keys) {
    final k = LangPack.appCode(c);
    if (!codes.containsKey(k)) {
      codes[k] = '';
      packOnly.add(k);
    }
  }
  // Arabic, English and the phone's own language first; then those with a native name in the
  // order of the list above; then the rest
  final dev = LangPack.device();
  final rest = [...kLangNative.keys.where(codes.containsKey), ...codes.keys.where((k) => !kLangNative.containsKey(k))];
  final order = <String>{'ar', if (codes.containsKey('en')) 'en', if (dev != null && codes.containsKey(dev)) dev, ...rest}.toList();
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (c) => OneSheet(
      initial: 0.5,
      builder: (c, sc) => ListView(controller: sc, children: [
        Center(child: Text(tr('اللغة'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
          child: Text(tr('تظهر معاني الآيات بهذه اللغة تحت كل آية، ويقرؤها الصوت بها، وتتحول واجهة التطبيق إليها.'),
              textAlign: TextAlign.center, style: const TextStyle(fontSize: 12.5, height: 1.7, color: Colors.grey)),
        ),
        for (final k in order)
          ListTile(
            title: Text(kLangNative[k] ?? LangPack.nativeName(k) ?? codes[k]!, style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: k != 'ar' && !packOnly.contains(k) && (kLangNative.containsKey(k) || LangPack.nativeName(k) != null)
                ? Text(codes[k]!, style: const TextStyle(fontSize: 12))
                : null,
            trailing: AppSettings.I.lang == k ? const Icon(Sf.check_rounded, color: kEmerald) : null,
            onTap: () {
              Navigator.pop(c);
              applyLanguage(context, k);
            },
          ),
        const SizedBox(height: 16),
      ]),
    ),
  );
}


/// What the mushaf shows now, in words: the reading and the printing.
String mushafEditionLabel() {
  // what the page shows now decides, so the words never say one reading over another's page
  final l = MushafLayout.I;
  final rw = l.riwayaOn ? l.rwId : 'hafs';
  if (rw != 'hafs') return 'رواية ${riwayaById(rw).name} • طبعة مجمع الملك فهد';
  return 'رواية حفص عن عاصم • ${AppSettings.I.numOf('mushafEd', 2) == 1 ? 'الطبعة الأولى 1405هـ' : 'طبعة 1421هـ'}';
}

/// The readings of the Quran (حفص and the seven others), each with its printings under it. The pages of
/// مصحف المدينة are in the reading of حفص, in two printings of مجمع الملك فهد; another reading is shown
/// in its own text, surah by surah, brought once and kept on the phone.
Future<void> showRiwayaChoice(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      // like every long sheet: it opens to the one line at the top, and a pull down takes it away in one move
      builder: (c) => OneSheet(
        initial: 1.0,
        builder: (_, sc) => _RiwayaChoice(sc: sc),
      ),
    );

class _RiwayaChoice extends StatefulWidget {
  final ScrollController sc;
  const _RiwayaChoice({required this.sc});
  @override
  State<_RiwayaChoice> createState() => _RiwayaChoiceState();
}

class _RiwayaChoiceState extends State<_RiwayaChoice> {
  final Map<String, bool> _have = {};
  final Set<String> _busy = {};
  int _oldHere = 0;
  int? _oldDone;
  int? _switching;
  bool _stop = false;

  @override
  void initState() {
    super.initState();
    for (final r in kRiwayat) {
      RiwayaService.I.isDownloaded(r.id).then((v) {
        if (mounted) setState(() => _have[r.id] = v);
      });
    }
    MushafLayout.I.oldPagesHere().then((n) {
      if (mounted) setState(() => _oldHere = n);
    });
  }

  @override
  void dispose() {
    _stop = true;
    super.dispose();
  }

  /// One of the two printings of مصحف المدينة, in the reading of حفص.
  Future<void> _print(int ed) async {
    setState(() => _switching = ed);
    final ok = await MushafLayout.I.setEdition(ed, around: UserStore.I.lastPage.clamp(1, 604));
    if (mounted) setState(() => _switching = null);
    if (!ok) {
      if (mounted) toast(context, tr('تعذّر فتح هذه الطبعة'));
      return;
    }
    await MushafLayout.I.setRiwaya('hafs');
    AppSettings.I.riwaya = 'hafs';
    AppSettings.I.setNum('mushafEd', ed);
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _downloadOld() async {
    setState(() => _oldDone = _oldHere);
    final ok = await MushafLayout.I.downloadOld((n) {
      if (mounted) setState(() => _oldDone = n);
    }, stop: () => _stop);
    if (!mounted) return;
    _oldHere = await MushafLayout.I.oldPagesHere();
    if (!mounted) return;
    setState(() => _oldDone = null);
    toast(context, ok ? tr('صارت الطبعة الأولى كلها على جوالك') : tr('لم تكتمل، تأكد من الإنترنت ثم أعد'));
  }

  /// Another reading takes the mushaf's own place: it is brought whole first (its pages and its
  /// font), made ready, and only then shown, on the page being read, with all the mushaf does.
  Future<void> _pick(Riwaya r) async {
    if (_busy.isNotEmpty) return;
    setState(() => _busy.add(r.id));
    try {
      await RiwayaService.I.download(r);
      _have[r.id] = true;
    } catch (_) {
      if (mounted) toast(context, tr('تعذّر تحميل الرواية الآن، أعد المحاولة بعد قليل'));
      if (mounted) setState(() => _busy.remove(r.id));
      return;
    }
    final ok = await MushafLayout.I.setRiwaya(r.id);
    if (mounted) setState(() => _busy.remove(r.id));
    if (!ok) {
      if (mounted) toast(context, tr('تعذّر فتح هذه الرواية الآن، أعد المحاولة بعد قليل'));
      return;
    }
    AppSettings.I.riwaya = r.id;
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final cur = AppSettings.I.riwaya;
    final ed = AppSettings.I.numOf('mushafEd', 2);
    final ink = Theme.of(context).colorScheme.onSurface;
    final soft = ink.withValues(alpha: 0.6);
    final brown = accentOf(isDark(context));
    Widget card(List<Widget> rows) => Container(
          margin: const EdgeInsets.only(bottom: 8),
          decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(22)),
          clipBehavior: Clip.antiAlias,
          child: Material(
            color: Colors.transparent,
            child: Column(children: [
              for (var i = 0; i < rows.length; i++) ...[
                if (i > 0) Divider(height: 1, indent: 18, endIndent: 18, color: ink.withValues(alpha: 0.08)),
                rows[i],
              ],
            ]),
          ),
        );
    Widget head(String t, {String? sub}) => Padding(
          padding: const EdgeInsets.fromLTRB(10, 14, 10, 8),
          child: Row(children: [
            Expanded(child: Text(t, style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: brown))),
            if (sub != null) Text(sub, style: TextStyle(fontSize: 12, color: soft)),
          ]),
        );
    Widget printRow(int e, String title, String sub, {Widget? extra}) {
      final on = cur == 'hafs' && ed == e;
      return ListTile(
        contentPadding: const EdgeInsetsDirectional.fromSTEB(12, 4, 16, 4),
        leading: Opacity(opacity: e == 1 ? 0.92 : 1, child: const MushafCover(size: 46)),
        title: Text(title, style: TextStyle(fontWeight: on ? FontWeight.w800 : FontWeight.w700, color: ink)),
        subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(sub, style: TextStyle(fontSize: 12.5, color: soft, height: 1.5)),
          if (extra != null) extra,
        ]),
        trailing: _switching == e
            ? SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: brown))
            : (on ? Icon(Sf.check_circle_rounded, color: brown, size: 26) : null),
        onTap: _switching != null ? null : () => _print(e),
      );
    }

    final oldLine = _oldDone != null
        ? Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(children: [
              Expanded(child: LinearProgressIndicator(value: _oldDone! / 604, minHeight: 4, color: brown, backgroundColor: brown.withValues(alpha: 0.15))),
              const SizedBox(width: 8),
              Text('${ar(_oldDone!)} / ${ar(604)}', style: TextStyle(fontSize: 11.5, color: soft)),
            ]),
          )
        : Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(children: [
              Expanded(
                child: Text(
                    _oldHere >= 604
                        ? tr('صفحاتها كلها على جوالك')
                        : (_oldHere > 0 ? '${ar(_oldHere)} ${tr('صفحة على جوالك، والباقي يُحمَّل عند القراءة')}' : tr('تُحمَّل صفحاتها عند القراءة، أو كلها مرة واحدة')),
                    style: TextStyle(fontSize: 11.5, color: soft)),
              ),
              if (_oldHere < 604)
                TextButton(
                  style: TextButton.styleFrom(visualDensity: VisualDensity.compact, foregroundColor: brown),
                  onPressed: _downloadOld,
                  child: Text(tr('حمّلها كلها'), style: const TextStyle(fontWeight: FontWeight.w800)),
                )
              else
                TextButton(
                  style: TextButton.styleFrom(visualDensity: VisualDensity.compact, foregroundColor: soft),
                  onPressed: () async {
                    await MushafLayout.I.removeOld();
                    final n = await MushafLayout.I.oldPagesHere();
                    if (mounted) setState(() => _oldHere = n);
                  },
                  child: Text(tr('احذفها')),
                ),
            ]),
          );

    // the list runs to the very bottom of the sheet, under the phone's bar, with no band cutting it
    return Material(
      type: MaterialType.transparency,
      child: Column(children: [
        // the head stays put above the list: the sheet is dragged down by it, as by its handle
        SheetHeader(title: tr('الرواية والطبعة'), sub: mushafEditionLabel()),
        Expanded(
          child: ListView(controller: widget.sc, padding: EdgeInsets.fromLTRB(14, 0, 14, MediaQuery.paddingOf(context).bottom + 24), children: [
        head(tr('رواية حفص عن عاصم'), sub: tr('مصحف المدينة بصفحاته')),
        card([
          printRow(2, tr('طبعة 1421هـ'), tr('طبعة مجمع الملك فهد المعتمدة اليوم • في التطبيق، وبألوان التجويد')),
          printRow(1, tr('الطبعة الأولى 1405هـ'), tr('أول طبعات مجمع الملك فهد • بخطها وترتيب أسطرها'), extra: oldLine),
        ]),
        head(tr('الروايات الأخرى'), sub: tr('مصاحف مجمع الملك فهد بصفحاتها')),
        card([
          for (final r in kRiwayat.where((r) => r.id != 'hafs'))
            ListTile(
              contentPadding: const EdgeInsetsDirectional.fromSTEB(12, 4, 16, 4),
              leading: MushafCover(size: 46, riwaya: r.id),
              title: Text('رواية ${r.name}', style: TextStyle(fontWeight: r.id == cur ? FontWeight.w800 : FontWeight.w600, color: ink)),
              subtitle: Text(_have[r.id] == true ? tr('على جوالك') : tr('تُحمَّل مرة واحدة'), style: TextStyle(fontSize: 12.5, color: soft)),
              trailing: _busy.contains(r.id)
                  ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4))
                  : r.id == cur
                      ? Icon(Sf.check_circle_rounded, color: brown, size: 26)
                      : (_have[r.id] == true ? null : Icon(Sf.cloud_download_outlined, color: brown)),
              onTap: _busy.contains(r.id) ? null : () => _pick(r),
            ),
        ]),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 6, 10, 0),
          child: Text(tr('كل رواية تُعرض مصحفاً بصفحاتها وأسطرها كما طبعها مجمع الملك فهد، وبخطها الخاص، وتُقرأ بلا إنترنت بعد تحميلها.'),
              style: TextStyle(fontSize: 12, height: 1.7, color: soft)),
        ),
          ]),
        ),
      ]),
    );
  }
}


/// Two taps on the mushaf's icon in the bar below: مصحف المدينة itself again, in حفص, with no book
/// under its ayahs. True when there was something to leave.
Future<bool> backToMadinah() async {
  final st = AppSettings.I;
  if (st.books.isEmpty && st.riwaya == 'hafs' && !MushafLayout.I.riwayaOn) return false;
  await MushafLayout.I.setRiwaya('hafs');
  if (st.riwaya != 'hafs') st.riwaya = 'hafs';
  if (st.books.isNotEmpty) st.books = const [];
  return true;
}
