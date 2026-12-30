import 'dart:math' as math;
import 'package:flutter/material.dart' hide MaterialPageRoute;
import 'page_route.dart';
import 'quran_counts.dart';

import '../services/settings.dart';

import '../data/quran.dart';
import '../data/surah_names.dart';
import '../services/store.dart';
import '../services/support.dart';
import 'about_screen.dart' show ShareAppScreen;
import 'support_screen.dart';
import 'extras.dart';
import 'browse_kit.dart';
import 'car_mode.dart';
import '../services/lite.dart';
import 'common.dart';
import 'hajuri.dart';
import 'hifz_plan.dart';
import 'smart_tafsir.dart';
import 'tasmee.dart';
import 'tools.dart';

/// Everything that is not on the home page, in tidy groups.
class MoreScreen extends StatelessWidget {
  final ValueChanged<int> onTab;
  const MoreScreen({super.key, required this.onTab});

  @override
  Widget build(BuildContext context) {
    void go(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('المزيد'))),
      body: ListView(
        padding: EdgeInsets.only(bottom: barRoom(context)),
        children: [
          if (SupportStore.I.shown)
            GroupCard(title: tr('الدلالة على الخير'), children: [
              GroupTile(
                  icon: Sf.card_giftcard_rounded,
                  color: const Color(0xFF2F7D5B),
                  title: tr('ادعم التطبيق'),
                  subtitle: tr('ساهم في انتشاره، والدالُّ على الخير كفاعله'),
                  onTap: () => go(const SupportScreen())),
              GroupTile(
                  icon: Sf.ios_share_rounded,
                  color: const Color(0xFF8A5E24),
                  title: tr('الأجر بالنشر'),
                  subtitle: tr('ادعُ غيرك إلى التطبيق'),
                  onTap: () => go(const ShareAppScreen())),
            ]),
          GroupCard(title: tr('الحفظ'), children: [
            GroupTile(
                icon: Sf.grid_view_rounded,
                color: const Color(0xFF8A5E24),
                title: tr('خريطة الحفظ'),
                subtitle: tr('صفحات المصحف بألوان حفظك'),
                onTap: () => go(const HifzMapScreen())),
            GroupTile(
                icon: Sf.flag_rounded,
                color: const Color(0xFF1565C0),
                title: tr('خطة الحفظ اليومية'),
                subtitle: tr('ورد كل يوم مع تذكير'),
                onTap: () => go(const HifzPlanScreen())),
            GroupTile(
                icon: Sf.hearing_rounded,
                color: const Color(0xFF00838F),
                title: tr('القراءة بالمتابعة'),
                subtitle: tr('اقرأ بصوتك والتظليل يتبعك ويقلّب الصفحة'),
                onTap: () => go(TasmeeScreen(page: UserStore.I.lastPage, follow: true))),
          ]),
          GroupCard(title: tr('الاستماع'), children: [
            GroupTile(
                icon: Sf.directions_car_rounded,
                color: const Color(0xFF4F5B66),
                title: tr('وضع السيارة'),
                subtitle: tr('أزرار كبيرة للاستماع وأنت تقود'),
                onTap: () => openCarMode(context)),
          ]),
          GroupCard(title: tr('التصميم'), children: [
            GroupTile(
                icon: Sf.movie_creation_rounded,
                color: const Color(0xFFB08D3C),
                title: tr('صناعة مقطع قرآني'),
                subtitle: tr('فيديو بالآيات وصوت القارئ والتفسير، جاهز للنشر'),
                onTap: () => openChroma(context)),
          ]),
          GroupCard(title: tr('التدبّر'), children: [
            GroupTile(
                icon: Sf.lightbulb_rounded,
                color: const Color(0xFFB07A2A),
                title: tr('التفسير الذكي'),
                subtitle: tr('تفسير الصفحة والبحث فيه'),
                onTap: () => go(const SmartTafsirScreen())),
            GroupTile(
                icon: Sf.headphones_rounded,
                color: const Color(0xFF6B4FA0),
                title: tr('تفسير ابن كثير بصوت الحجوري'),
                subtitle: tr('دروس مسجَّلة مرتبة على السور'),
                onTap: () => go(const HajuriTafsirScreen())),
            GroupTile(
                icon: Sf.pin_rounded,
                color: const Color(0xFF2F6C8A),
                title: tr('أعداد القرآن'),
                subtitle: tr('كم وردت كل كلمة ومواضعها'),
                onTap: () => go(const QuranCountsScreen())),
            if (kUnfinishedOn || QuranData.I.asbab.isNotEmpty)
              GroupTile(icon: Sf.history_edu_rounded, color: const Color(0xFF6D4C41), title: tr('أسباب النزول'), onTap: () => go(const AsbabScreen())),
          ]),
          GroupCard(title: tr('أدوات'), children: [
            GroupTile(
                icon: Sf.percent_rounded,
                color: const Color(0xFF4A5BB5),
                title: tr('الزكاة'),
                subtitle: tr('حاسبة الزكاة'),
                onTap: () => go(const ZakatScreen())),
          ]),
        ],
      ),
    );
  }
}

/// The whole mushaf as 604 small squares coloured by how well each page is memorized.
class HifzMapScreen extends StatelessWidget {
  const HifzMapScreen({super.key});

  static const colors = {1: Color(0xFF43A047), 2: Color(0xFFF2C037), 3: Color(0xFFE05252)};

  @override
  Widget build(BuildContext context) {
    final q = QuranData.I;
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('خريطة الحفظ'))),
      body: ListenableBuilder(
        listenable: UserStore.I,
        builder: (context, _) {
          final ps = UserStore.I.pageStatus;
          final g = ps.values.where((v) => v == 1).length;
          final y = ps.values.where((v) => v == 2).length;
          final r = ps.values.where((v) => v == 3).length;
          Widget legend(Color c, String t) => Row(mainAxisSize: MainAxisSize.min, children: [
                Container(width: 14, height: 14, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(4))),
                const SizedBox(width: 6),
                Text(t, style: const TextStyle(fontSize: 12.5)),
              ]);
          return ListView(
            padding: const EdgeInsets.all(14),
            children: [
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 14,
                runSpacing: 6,
                children: [
                  legend(colors[1]!, 'متقن ${ar(g)}'),
                  legend(colors[2]!, 'يحتاج مراجعة ${ar(y)}'),
                  legend(colors[3]!, 'فيه أخطاء ${ar(r)}'),
                  legend(Colors.grey.withValues(alpha: 0.25), 'لم يُسمَّع ${ar(604 - g - y - r)}'),
                ],
              ),
              const SizedBox(height: 6),
              Text(tr('اللون يتحدّث بعد كل تسميع للصفحة. اضغط على أي صفحة لتسمّعها.'),
                  textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: Colors.grey)),
              const SizedBox(height: 12),
              for (var j = 1; j <= 30; j++) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
                  child: Text('الجزء ${ar(j)}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                ),
                Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: [
                    for (var p = q.juzPage(j); p < (j < 30 ? q.juzPage(j + 1) : 605); p++)
                      GestureDetector(
                        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => TasmeeScreen(page: p))),
                        onLongPress: () {
                          UserStore.I.setPageStatus(p, null);
                          toast(context, 'أُزيل لون الصفحة ${ar(p)}');
                        },
                        child: Tooltip(
                          message: 'صفحة $p • ${surahName(q.surahOfPage(p))}',
                          child: Container(
                            width: 26,
                            height: 26,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: colors[ps[p]] ?? Colors.grey.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text('$p',
                                style: TextStyle(fontSize: 8.5, color: ps[p] == null ? Colors.grey : Colors.white, fontWeight: FontWeight.w700)),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}


/// The door to «القرآن كروما» (the verse-video maker), from edge to edge above the home page's tiles:
/// the app's own card colour, with the name written large in a slightly different shade, like a drawing.
class ChromaBanner extends StatefulWidget {
  const ChromaBanner({super.key});
  @override
  State<ChromaBanner> createState() => _ChromaBannerState();
}

class _ChromaBannerState extends State<ChromaBanner> with SingleTickerProviderStateMixin {
  // the rings keep opening out from the mark, slowly, as on a page that opens from where it was pressed
  late final AnimationController _wave = AnimationController(vsync: this, duration: const Duration(seconds: 9));
  late final Endless _open = Endless(_wave, this);

  @override
  void initState() {
    super.initState();
    _open;
  }

  @override
  void dispose() {
    _open.dispose();
    _wave.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final brown = brownOf(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Material(
        color: cs.surface,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => openChroma(context),
          child: Stack(children: [
            // fine golden rings open out from the mark, in its own gold, fading as they widen: tidy
            // lines that draw the eye to it
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(painter: _ChromaRings(Directionality.of(context) == TextDirection.rtl, isDark(context), _wave)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text.rich(
                      TextSpan(children: [
                        TextSpan(text: 'القرآن ', style: TextStyle(color: cs.onSurface)),
                        TextSpan(text: 'كروما', style: TextStyle(color: brown)),
                      ]),
                      style: const TextStyle(fontFamily: 'Tajawal', fontSize: 28, fontWeight: FontWeight.w800, height: 1.2),
                    ),
                    const SizedBox(height: 4),
                    Text(tr('اصنع مقطعاً قرآنياً بصوت القارئ والتفسير'),
                        style: TextStyle(color: cs.onSurface.withValues(alpha: 0.6), fontSize: 13.5, height: 1.4)),
                  ]),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  height: 70,
                  child: Stack(alignment: Alignment.center, children: [
                    Image.asset('assets/images/chroma_frame.png', height: 70, filterQuality: FilterQuality.medium),
                    Image.asset('assets/images/chroma_play.png', height: 70, color: brown, filterQuality: FilterQuality.medium),
                  ]),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}


class _ChromaRings extends CustomPainter {
  final bool rtl;
  final bool dark;
  final Animation<double> t;
  _ChromaRings(this.rtl, this.dark, this.t) : super(repaint: t);

  static const _gold = Color(0xFFC9A24B);

  /// One ring drawn in the frame's own filigree: short arcs joined by a small leaf on the ring with a
  /// pair of scrolls curling out of it to both sides and a bead beyond, all round the circle.
  void _ring(Canvas canvas, Offset c, double r, double alpha, double turn) {
    if (alpha <= 0.01) return;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = r < 60 ? 1.4 : 1.1
      ..color = _gold.withValues(alpha: alpha);
    final fill = Paint()..color = _gold.withValues(alpha: alpha);
    final n = (2 * math.pi * r / 34).round().clamp(8, 40);
    final step = 2 * math.pi / n;
    final leaf = r < 60 ? 4.2 : 5.2;
    final gap = leaf * 1.25 / r;
    Offset at(double a, double rr) => c + Offset(math.cos(a) * rr, math.sin(a) * rr);
    for (var i = 0; i < n; i++) {
      final a = turn + i * step;
      // the arc between two ornaments
      canvas.drawArc(Rect.fromCircle(center: c, radius: r), a + gap, step - 2 * gap, false, line);
      // the leaf lying along the ring
      final m = a + step;
      final p0 = at(m - gap, r), p1 = at(m + gap, r);
      final out = at(m, r + leaf * 0.9), inn = at(m, r - leaf * 0.9);
      canvas.drawPath(
          Path()
            ..moveTo(p0.dx, p0.dy)
            ..quadraticBezierTo(out.dx, out.dy, p1.dx, p1.dy)
            ..quadraticBezierTo(inn.dx, inn.dy, p0.dx, p0.dy),
          line);
      // two scrolls rising out of the leaf, one to each side, each turning back on itself
      for (final side in [-1.0, 1.0]) {
        final base = at(m, r + leaf * 0.9);
        final tip = at(m + side * gap * 1.6, r + leaf * 2.3);
        final back = at(m + side * gap * 0.9, r + leaf * 2.0);
        canvas.drawPath(
            Path()
              ..moveTo(base.dx, base.dy)
              ..quadraticBezierTo(at(m + side * gap * 0.2, r + leaf * 2.4).dx, at(m + side * gap * 0.2, r + leaf * 2.4).dy, tip.dx, tip.dy)
              ..quadraticBezierTo(at(m + side * gap * 1.7, r + leaf * 1.5).dx, at(m + side * gap * 1.7, r + leaf * 1.5).dy, back.dx, back.dy),
            line);
      }
      canvas.drawCircle(at(m, r + leaf * 3.0), r < 60 ? 1.1 : 0.95, fill);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    // the mark sits at the far end of the card, 20 in from the edge and 70 across
    final c = Offset(rtl ? 55 : size.width - 55, size.height / 2);
    final v = t.value;
    // the first ring holds still round the mark; the others keep opening out and fading as they widen
    _ring(canvas, c, 46, dark ? 0.5 : 0.62, v * math.pi / 6);
    const count = 3;
    for (var i = 0; i < count; i++) {
      final f = (i + v) / count; // 0 → 1 as a ring travels out
      final r = 62 + f * 70;
      final alpha = (f < 0.12 ? f / 0.12 : 1 - (f - 0.12) / 0.88) * 0.42 * (dark ? 0.8 : 1);
      _ring(canvas, c, r, alpha, (i.isEven ? -1 : 1) * v * math.pi / 8);
    }
  }

  @override
  bool shouldRepaint(covariant _ChromaRings old) => old.rtl != rtl || old.dark != dark || old.t != t;
}
