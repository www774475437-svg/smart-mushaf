import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart' hide Icon, MaterialPageRoute;
import 'package:flutter/rendering.dart' show SliverConstraints, SliverGridLayout;
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/quran.dart';
import '../data/surah_names.dart';
import '../data/tafsir.dart';
import '../services/kalima.dart';
import '../services/lite.dart';
import '../services/settings.dart';
import '../services/share.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'mushaf_ayah.dart';
import 'page_route.dart';
import 'reader.dart';

/// «القرآن الكريم: كلمة في صورة»: its door on «تصفح», the page of all the words surah by surah, and the
/// page of one word: its picture, and under it the ayah and its tafsir as the mushaf's own pages show them.

/// The mark of the section: a small card in two halves, as each of its pictures is: a picture on one
/// side, and writing on the other.
class KalimaMark extends StatelessWidget {
  final double size;
  const KalimaMark({super.key, this.size = 58});
  @override
  Widget build(BuildContext context) => SizedBox(width: size, height: size, child: CustomPaint(painter: _MarkPaint(brownOf(context), isDark(context))));
}

class _MarkPaint extends CustomPainter {
  final Color tone;
  final bool dark;
  _MarkPaint(this.tone, this.dark);
  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final box = RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, w, h - 3), Radius.circular(w * 0.27));
    // the edge it stands up from
    canvas.drawRRect(box.shift(const Offset(0, 3)), Paint()..color = Color.lerp(tone, Colors.black, 0.45)!);
    canvas.save();
    canvas.clipRRect(box);
    // the half of writing: dark, with the word in gold and two lines under it
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = const Color(0xFF26211C));
    // the half of the picture: a sky, a sun and a hill
    final pic = Rect.fromLTWH(0, 0, w * 0.5, h);
    canvas.drawRect(pic, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [const Color(0xFFF3DFB0), Color.lerp(tone, Colors.white, 0.35)!]).createShader(pic));
    canvas.drawCircle(Offset(w * 0.30, h * 0.30), w * 0.085, Paint()..color = const Color(0xFFFFF6DC));
    canvas.drawPath(
        Path()
          ..moveTo(0, h * 0.78)
          ..quadraticBezierTo(w * 0.16, h * 0.44, w * 0.30, h * 0.66)
          ..quadraticBezierTo(w * 0.40, h * 0.54, w * 0.5, h * 0.70)
          ..lineTo(w * 0.5, h)
          ..lineTo(0, h)
          ..close(),
        Paint()..color = Color.lerp(tone, Colors.black, 0.18)!);
    Paint line(Color c) => Paint()
      ..color = c
      ..strokeWidth = w * 0.062
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(w * 0.62, h * 0.30), Offset(w * 0.86, h * 0.30), line(const Color(0xFFE8B84A)));
    canvas.drawLine(Offset(w * 0.62, h * 0.48), Offset(w * 0.86, h * 0.48), line(Colors.white.withValues(alpha: 0.82)));
    canvas.drawLine(Offset(w * 0.68, h * 0.64), Offset(w * 0.86, h * 0.64), line(Colors.white.withValues(alpha: 0.5)));
    canvas.restore();
    canvas.drawRRect(
        box,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = Colors.white.withValues(alpha: dark ? 0.30 : 0.85));
  }

  @override
  bool shouldRepaint(covariant _MarkPaint old) => old.tone != tone || old.dark != dark;
}

/// The door on «تصفح», under «القرآن كروما». Nothing at all where the section is not offered.
class KalimaDoor extends StatelessWidget {
  const KalimaDoor({super.key});
  @override
  Widget build(BuildContext context) {
    if (!kKalimaOn) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: KalimaBanner(onTap: () => Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(builder: (_) => const KalimaScreen()))),
    );
  }
}

/// Two pictures beside each other, each with the room its two lines of writing need under it, on a narrow
/// phone too.
class _Two extends SliverGridDelegate {
  const _Two();
  @override
  SliverGridLayout getLayout(SliverConstraints c) {
    final w = (c.crossAxisExtent - 12) / 2;
    return SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 12, crossAxisSpacing: 12, mainAxisExtent: math.max(w / 0.74, w + 55)).getLayout(c);
  }

  @override
  bool shouldRelayout(_Two old) => false;
}

/// The face of the section, in the look of the project's own cover: its name in the project's own
/// lettering («القرآن الكريم» in gold, «كلمة في صورة» in white) on a dark ground, and beside it a golden
/// rosette that turns slowly, cut by the edge of the card as the one on that cover is. The door on «تصفح»,
/// and, larger, the head of the section's own page.
class KalimaBanner extends StatefulWidget {
  final bool hero;
  final VoidCallback? onTap;
  const KalimaBanner({super.key, this.hero = false, this.onTap});
  @override
  State<KalimaBanner> createState() => _KalimaBannerState();
}

class _KalimaBannerState extends State<KalimaBanner> with SingleTickerProviderStateMixin {
  late final AnimationController _turn = AnimationController(vsync: this, duration: const Duration(seconds: 54));
  late final Endless _go = Endless(_turn);

  @override
  void initState() {
    super.initState();
    _go;
  }

  @override
  void dispose() {
    _go.dispose();
    _turn.dispose();
    super.dispose();
  }

  static const _ground = Color(0xFF1A191C);
  static const _goldA = Color(0xFFF2D892), _goldB = Color(0xFFCFA850);

  @override
  Widget build(BuildContext context) {
    final hero = widget.hero;
    final h = hero ? 148.0 : 112.0;
    final side = h * 1.5;
    Widget word(String file, double height, {bool gold = false}) {
      final im = Image.asset('assets/kalima/$file.png', height: height, color: gold ? null : const Color(0xFFF6F3EC), filterQuality: FilterQuality.medium);
      if (!gold) return im;
      return ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (r) => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [_goldA, _goldB]).createShader(r),
        child: im,
      );
    }

    return Semantics(
      button: widget.onTap != null,
      label: tr('القرآن الكريم: كلمة في صورة'),
      child: Material(
        color: _ground,
        borderRadius: BorderRadius.circular(hero ? 26 : 22),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onTap,
          child: SizedBox(
            height: h,
            child: LayoutBuilder(builder: (context, c) {
              // what of the card the rosette leaves to the words
              final room = c.maxWidth - (side * 0.5 + h * 0.33) - 20 - 10;
              return Stack(children: [
                PositionedDirectional(
                  end: h * 0.33 - side / 2,
                  top: (h - side) / 2,
                  width: side,
                  height: side,
                  child: ExcludeSemantics(child: RepaintBoundary(child: CustomPaint(painter: _Rosette(_turn)))),
                ),
                PositionedDirectional(
                  start: 20,
                  top: 0,
                  bottom: 0,
                  width: room > 120 ? room : 120,
                  child: ExcludeSemantics(
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                      word('title_a', hero ? 52 : 40, gold: true),
                      SizedBox(height: hero ? 4 : 3),
                      word('title_b', hero ? 39 : 30),
                      SizedBox(height: hero ? 9 : 7),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(tr('غريب القرآن موضَّحًا بالصور، سورةً سورة'),
                            maxLines: 1, style: TextStyle(fontSize: hero ? 13 : 12, height: 1.3, fontWeight: FontWeight.w500, color: Colors.white.withValues(alpha: 0.62))),
                      ),
                    ]),
                  ),
                ),
              ]);
            }),
          ),
        ),
      ),
    );
  }
}

/// The rosette: fine golden line-work in twelve folds, ring within ring, turning slowly. Its light stays
/// where it is while the drawing turns under it, as on worked metal.
class _Rosette extends CustomPainter {
  final Animation<double> turn;
  _Rosette(this.turn) : super(repaint: turn);

  static const int _n = 12;

  @override
  void paint(Canvas canvas, Size s) {
    final c = s.center(Offset.zero), r = s.shortestSide / 2;
    final t = turn.value * 2 * math.pi, step = 2 * math.pi / _n;
    final rect = Offset.zero & s;
    // a breath of light under it
    canvas.drawCircle(c, r, Paint()..shader = RadialGradient(colors: [const Color(0xFFD6B25C).withValues(alpha: 0.16), const Color(0x00D6B25C)], stops: const [0.2, 1]).createShader(rect));
    final gold = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFF4DC9A), Color(0xFFD1AA52), Color(0xFF9E7B2D)]).createShader(rect);
    Paint line(double w) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * r / 84
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..shader = gold;
    final wash = Paint()..color = const Color(0xFFD6B25C).withValues(alpha: 0.10);
    final bead = Paint()..shader = gold;
    Offset at(double a, double rr) => c + Offset(math.cos(a) * rr * r, math.sin(a) * rr * r);

    /// A pointed leaf standing on the ring [r0], its tip at [r1], [half] wide to each side.
    Path leaf(double a, double r0, double r1, double half) {
      final m = r0 + (r1 - r0) * 0.64;
      final tip = at(a, r1), l = at(a - half, r0), rg = at(a + half, r0);
      final cl = at(a - half * 0.98, m), cr = at(a + half * 0.98, m);
      return Path()
        ..moveTo(l.dx, l.dy)
        ..quadraticBezierTo(cl.dx, cl.dy, tip.dx, tip.dy)
        ..quadraticBezierTo(cr.dx, cr.dy, rg.dx, rg.dy);
    }

    // the outer ring of leaves, each with a finer one inside it and a bead between it and the next
    for (var i = 0; i < _n; i++) {
      final a = t + i * step;
      canvas.drawPath(leaf(a, 0.665, 0.985, step * 0.47), line(1.15));
      canvas.drawPath(leaf(a, 0.70, 0.90, step * 0.27), line(0.75));
      canvas.drawCircle(at(a + step / 2, 0.80), r * 0.016, bead);
    }
    canvas.drawCircle(c, r * 0.665, line(1.15));
    canvas.drawCircle(c, r * 0.615, line(0.7));
    // the middle ring: fuller leaves, standing between those of the outer one
    for (var i = 0; i < _n; i++) {
      final a = t + (i + 0.5) * step;
      final p = leaf(a, 0.37, 0.612, step * 0.46);
      canvas.drawPath(Path.from(p)..close(), wash);
      canvas.drawPath(p, line(1.05));
      final v0 = at(a, 0.42), v1 = at(a, 0.55);
      canvas.drawLine(v0, v1, line(0.7));
    }
    canvas.drawCircle(c, r * 0.37, line(1.0));
    canvas.drawCircle(c, r * 0.335, line(0.65));
    // the heart: a small flower of twelve, a ring and a bead
    final heart = Path();
    for (var i = 0; i < _n * 2; i++) {
      final p = at(t + i * step / 2, i.isEven ? 0.30 : 0.185);
      i == 0 ? heart.moveTo(p.dx, p.dy) : heart.lineTo(p.dx, p.dy);
    }
    heart.close();
    canvas.drawPath(heart, wash);
    canvas.drawPath(heart, line(0.95));
    canvas.drawCircle(c, r * 0.105, line(0.9));
    canvas.drawCircle(c, r * 0.036, bead);
  }

  @override
  bool shouldRepaint(covariant _Rosette old) => false;
}

/// A picture of the section, brought once and kept: [thumb] where it is one of many on a page.
class KalimaPicture extends StatefulWidget {
  final KalimaItem item;
  final bool thumb;
  const KalimaPicture(this.item, {super.key, this.thumb = false});
  @override
  State<KalimaPicture> createState() => _KalimaPictureState();
}

class _KalimaPictureState extends State<KalimaPicture> {
  late Future<File?> _f = KalimaStore.I.file(widget.item);

  @override
  void didUpdateWidget(covariant KalimaPicture old) {
    super.didUpdateWidget(old);
    if (old.item.id != widget.item.id) _f = KalimaStore.I.file(widget.item);
  }

  @override
  Widget build(BuildContext context) {
    final it = widget.item;
    final tone = brownOf(context);
    // the foot of the picture (its link and credits) is left out of what the app shows; what is shared is whole
    final part = it.strip ? 0.944 : 1.0;
    return AspectRatio(
      aspectRatio: 1 / part,
      child: FutureBuilder<File?>(
        future: _f,
        builder: (context, sn) {
          final file = sn.data;
          if (file == null) {
            final failed = sn.connectionState == ConnectionState.done;
            return ColoredBox(
              color: tone.withValues(alpha: isDark(context) ? 0.16 : 0.08),
              child: Center(
                child: failed
                    ? IconButton(
                        tooltip: tr('أعد المحاولة'),
                        icon: Icon(Sf.refresh_rounded, color: tone),
                        onPressed: () => setState(() {
                          _f = KalimaStore.I.file(it);
                        }),
                      )
                    : SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.2, color: tone.withValues(alpha: 0.7))),
              ),
            );
          }
          return ClipRect(
            child: OverflowBox(
              alignment: Alignment.topCenter,
              maxHeight: double.infinity,
              child: AspectRatio(
                aspectRatio: 1,
                child: Image.file(file, fit: BoxFit.cover, cacheWidth: widget.thumb ? 420 : null, gaplessPlayback: true, filterQuality: FilterQuality.medium),
              ),
            ),
          );
        },
      ),
    );
  }
}

class KalimaScreen extends StatefulWidget {
  const KalimaScreen({super.key});
  @override
  State<KalimaScreen> createState() => _KalimaScreenState();
}

class _KalimaScreenState extends State<KalimaScreen> {
  String _q = '';

  /// One surah alone, or 0 for all of them.
  int _surah = 0;

  @override
  void initState() {
    super.initState();
    KalimaStore.I.load().then((_) {
      if (mounted) setState(() {});
    });
  }

  void _open(List<KalimaItem> list, int i) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => KalimaWordScreen(items: list, index: i)));

  Future<void> _pickSurah(Map<int, int> counts) async {
    final s = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        maxChildSize: 0.92,
        builder: (ctx, sc) => ListView(controller: sc, padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Center(child: Text(tr('اختر السورة'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
          ),
          SoftCard(
            radius: 24,
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(children: [
              ListTile(
                title: Text(tr('كل السور'), style: const TextStyle(fontWeight: FontWeight.w700)),
                trailing: Text(ar(counts.values.fold<int>(0, (a, b) => a + b)), style: TextStyle(color: softInk(ctx))),
                onTap: () => Navigator.pop(ctx, 0),
              ),
              for (final e in counts.entries) ...[
                Divider(height: 1, indent: 16, color: Theme.of(ctx).colorScheme.onSurface.withValues(alpha: 0.08)),
                ListTile(
                  title: Text('${ar(e.key)}. ${tr('سورة')} ${surahName(e.key)}', style: TextStyle(fontWeight: e.key == _surah ? FontWeight.w800 : FontWeight.w500, color: e.key == _surah ? brownOf(ctx) : null)),
                  trailing: Text(ar(e.value), style: TextStyle(color: softInk(ctx))),
                  onTap: () => Navigator.pop(ctx, e.key),
                ),
              ],
            ]),
          ),
        ]),
      ),
    );
    if (s != null && mounted) setState(() => _surah = s);
  }

  Widget _tile(List<KalimaItem> list, int i) {
    final it = list[i];
    return Pulse(
      low: 0.97,
      child: GestureDetector(
        onTap: () => _open(list, i),
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(20),
            boxShadow: isDark(context) ? null : const [BoxShadow(color: Color(0x12000000), blurRadius: 10, offset: Offset(0, 3))],
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            KalimaPicture(it, thumb: true),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(it.words, maxLines: 1, overflow: TextOverflow.ellipsis, textDirection: TextDirection.rtl, style: TextStyle(fontFamily: quranFont(), fontSize: 19, height: 1.7)),
                Text('${surahName(it.s)} • ${tr('الآية')} ${ar(it.a)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: softInk(context))),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final st = KalimaStore.I;
    final soft = softInk(context);
    final counts = <int, int>{};
    for (final it in st.items) {
      counts[it.s] = (counts[it.s] ?? 0) + 1;
    }
    final want = normalizeAr(_q);
    final shown = [
      for (final it in st.items)
        if ((_surah == 0 || it.s == _surah) && (want.isEmpty || normalizeAr(it.words).contains(want) || normalizeAr(surahName(it.s)).contains(want))) it
    ];
    // the surahs in their order, each with the place its words begin at
    final heads = <int, int>{};
    for (var i = 0; i < shown.length; i++) {
      heads.putIfAbsent(shown[i].s, () => i);
    }
    final starts = heads.values.toList();
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('كلمة في صورة'))),
      body: !st.loaded
          ? const Center(child: CircularProgressIndicator())
          : CustomScrollView(slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                sliver: SliverList.list(children: [
                  // the head of the page, in the look of the project's cover
                  const KalimaBanner(hero: true),
                  const SizedBox(height: 12),
                  TextField(
                    onChanged: (v) => setState(() => _q = v.trim()),
                    decoration: InputDecoration(
                      hintText: tr('ابحث عن كلمة أو سورة'),
                      prefixIcon: const Icon(Sf.search_rounded),
                      filled: true,
                      fillColor: Theme.of(context).colorScheme.surface,
                      isDense: true,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
                      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
                    ),
                  ),
                  const SizedBox(height: 10),
                  // the surah in sight, and the way to another
                  SoftCard(
                    radius: 20,
                    padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
                    onTap: () => _pickSurah(counts),
                    child: Row(children: [
                      // the section's own mark (asked 2026-12-28)
                      const KalimaMark(size: 30),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(_surah == 0 ? tr('كل السور') : '${tr('سورة')} ${surahName(_surah)}', style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
                      ),
                      Text('${ar(shown.length)} ${tr('كلمة')}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: soft)),
                      const SizedBox(width: 6),
                      FwdIcon(size: 16, color: soft),
                    ]),
                  ),
                  if (shown.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 60),
                      child: Center(child: Text(tr(st.items.isEmpty ? 'تعذّر فتح القائمة.' : 'لا كلمة بهذا الاسم.'), style: TextStyle(color: soft))),
                    ),
                ]),
              ),
              for (var k = 0; k < starts.length; k++) ...[
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(26, 20, 26, 8),
                  sliver: SliverToBoxAdapter(
                    child: Row(children: [
                      Expanded(child: Text('${tr('سورة')} ${surahName(shown[starts[k]].s)}', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: soft))),
                      Text(ar((k + 1 < starts.length ? starts[k + 1] : shown.length) - starts[k]), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: soft)),
                    ]),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverGrid(
                    gridDelegate: const _Two(),
                    delegate: SliverChildBuilderDelegate((context, i) => _tile(shown, starts[k] + i), childCount: (k + 1 < starts.length ? starts[k + 1] : shown.length) - starts[k]),
                  ),
                ),
              ],
              SliverPadding(
                padding: EdgeInsets.fromLTRB(16, 22, 16, barRoom(context) + 24),
                sliver: const SliverToBoxAdapter(child: KalimaCredit()),
              ),
            ]),
    );
  }
}

/// Whose work the pictures are, and the way to their channel: under every page of the section.
class KalimaCredit extends StatelessWidget {
  const KalimaCredit({super.key});
  @override
  Widget build(BuildContext context) {
    final soft = softInk(context);
    return SoftCard(
      radius: 22,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(tr('هذه الصور من مشروع «القرآن الكريم: كلمة في صورة»، وهي عمل أصحابه، ونُشرت هنا بإذنهم. والمشروع مفتوح للجميع بشرط أن يُذكر اسمه.'),
            style: TextStyle(fontSize: 13, height: 1.9, color: soft)),
        const SizedBox(height: 10),
        SoftButton(
          label: tr('قناة المشروع على تيليجرام'),
          icon: Sf.send_rounded,
          soft: true,
          height: 46,
          onTap: () async {
            try {
              await launchUrl(Uri.parse(kKalimaChannel), mode: LaunchMode.externalApplication);
            } catch (_) {}
          },
        ),
      ]),
    );
  }
}

/// One word: its picture, and under it the ayah and its tafsir. A draw to the side goes to the next word.
/// The picture of a word he asked of, under the answer in «اسأل تبيان»: a small card that opens the word's
/// own page. Nothing at all where the picture is not known any more.
class KalimaInTalk extends StatefulWidget {
  final int id;
  const KalimaInTalk(this.id, {super.key});
  @override
  State<KalimaInTalk> createState() => _KalimaInTalkState();
}

class _KalimaInTalkState extends State<KalimaInTalk> {
  @override
  void initState() {
    super.initState();
    if (!KalimaStore.I.loaded) {
      KalimaStore.I.load().then((_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final it = KalimaStore.I.byId(widget.id);
    if (it == null) return const SizedBox.shrink();
    final cs = Theme.of(context).colorScheme;
    final soft = softInk(context);
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Material(
        color: cs.surface,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => KalimaWordScreen(items: [it], index: 0))),
          child: SizedBox(
            width: 272,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              KalimaPicture(it),
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 12, 11),
                child: Row(children: [
                  Expanded(child: Text(tr('من مشروع «القرآن الكريم: كلمة في صورة»'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: soft))),
                  FwdIcon(size: 15, color: soft),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class KalimaWordScreen extends StatefulWidget {
  final List<KalimaItem> items;
  final int index;
  const KalimaWordScreen({super.key, required this.items, required this.index});
  @override
  State<KalimaWordScreen> createState() => _KalimaWordScreenState();
}

class _KalimaWordScreenState extends State<KalimaWordScreen> {
  late final PageController _pc = PageController(initialPage: widget.index);
  late int _i = widget.index;

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final it = widget.items[_i];
    return Scaffold(
      appBar: GlassAppBar(title: Text('${surahName(it.s)} • ${tr('الآية')} ${ar(it.a)}')),
      body: PageView.builder(
        controller: _pc,
        itemCount: widget.items.length,
        onPageChanged: (i) => setState(() => _i = i),
        itemBuilder: (context, i) => _KalimaWord(widget.items[i], key: ValueKey(widget.items[i].id)),
      ),
    );
  }
}

class _KalimaWord extends StatefulWidget {
  final KalimaItem item;
  const _KalimaWord(this.item, {super.key});
  @override
  State<_KalimaWord> createState() => _KalimaWordState();
}

class _KalimaWordState extends State<_KalimaWord> {
  late String _id = AppSettings.I.tafsirId;
  late Future<String> _tafsir = _load();
  bool _busy = false;

  Future<String> _load() async {
    final g = widget.item.g;
    try {
      return await TafsirService.I.get(_id, g);
    } catch (_) {
      // what is inside the app never fails
      for (final b in TafsirService.I.bundledIds) {
        try {
          final t = await TafsirService.I.get(b, g);
          _id = b;
          return t;
        } catch (_) {}
      }
      rethrow;
    }
  }

  String _name() {
    try {
      return TafsirService.I.byId(_id).name;
    } catch (_) {
      return tr('التفسير');
    }
  }

  /// The picture goes out whole, as its owners made it (with their link at its foot), its faces veiled.
  Future<void> _share() async {
    if (_busy) return;
    setState(() => _busy = true);
    final it = widget.item;
    try {
      final f = await KalimaStore.I.file(it);
      if (f == null) {
        if (mounted) toast(context, tr('تعذّر إحضار الصورة. تأكد من الإنترنت.'));
      } else {
        final png = f.path.endsWith('.png');
        await Share.shareXFiles([XFile(f.path, mimeType: png ? 'image/png' : 'image/jpeg', name: 'kalima_${it.id}.${png ? 'png' : 'jpg'}')],
            text: '${it.words} • ${tr('سورة')} ${surahName(it.s)}: ${ar(it.a)}\n${tr('من مشروع «القرآن الكريم: كلمة في صورة»')} $kKalimaChannel');
      }
    } catch (_) {
      if (mounted) toast(context, tr('تعذّرت المشاركة'));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final it = widget.item;
    final q = QuranData.I;
    final ay = q.ayahs[it.g];
    final brown = brownOf(context);
    final soft = softInk(context);
    return ListView(padding: EdgeInsets.fromLTRB(16, 8, 16, barRoom(context) + 24), children: [
      Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          boxShadow: isDark(context) ? null : const [BoxShadow(color: Color(0x1A000000), blurRadius: 16, offset: Offset(0, 5))],
        ),
        child: KalimaPicture(it),
      ),
      const SizedBox(height: 14),
      SoftCard(
        radius: 26,
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
        child: Column(children: [
          Text(it.words, textAlign: TextAlign.center, textDirection: TextDirection.rtl, style: TextStyle(fontFamily: quranFont(), fontSize: 26, height: 1.8, color: brown)),
          const SizedBox(height: 4),
          MushafAyah(ay.g, size: 24, ink: Theme.of(context).colorScheme.onSurface, dark: isDark(context)),
          const Divider(height: 26),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(_name(), style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: brown)),
          ),
          const SizedBox(height: 6),
          FutureBuilder<String>(
            future: _tafsir,
            builder: (context, s) {
              if (s.connectionState != ConnectionState.done) {
                return const Padding(padding: EdgeInsets.all(18), child: Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4))));
              }
              if (s.hasError || (s.data ?? '').isEmpty) {
                return Column(children: [
                  Text(tr('تعذّر إحضار التفسير. تأكد من اتصال الشبكة.'), textAlign: TextAlign.center, style: TextStyle(color: soft, height: 1.7)),
                  TextButton(onPressed: () => setState(() {
                          _tafsir = _load();
                        }), child: Text(tr('أعد المحاولة'))),
                ]);
              }
              return Align(alignment: AlignmentDirectional.centerStart, child: SelectableText(s.data!, style: const TextStyle(fontSize: 16.5, height: 1.95)));
            },
          ),
        ]),
      ),
      const SizedBox(height: 14),
      SoftButton(label: tr(_busy ? 'جارٍ التجهيز…' : 'مشاركة الصورة'), icon: Sf.ios_share_rounded, onTap: _busy ? null : _share),
      const SizedBox(height: 10),
      SoftButton(label: tr('افتحها في المصحف'), icon: Sf.menu_book_rounded, soft: true, onTap: () => MushafScreen.open(context, ay.page, flashG: ay.g)),
      const SizedBox(height: 16),
      const KalimaCredit(),
    ]);
  }
}
