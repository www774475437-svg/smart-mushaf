import 'package:flutter/material.dart';

import '../services/settings.dart';

import '../data/quran.dart';
import '../data/surah_names.dart';
import '../services/store.dart';
import 'extras.dart';
import 'browse_kit.dart';
import 'car_mode.dart';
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
class ChromaBanner extends StatelessWidget {
  const ChromaBanner({super.key});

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
              child: CustomPaint(painter: _ChromaRings(Directionality.of(context) == TextDirection.rtl, isDark(context))),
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
  _ChromaRings(this.rtl, this.dark);
  @override
  void paint(Canvas canvas, Size size) {
    // the mark sits at the far end of the card, 20 in from the edge and 70 across
    final c = Offset(rtl ? 55 : size.width - 55, size.height / 2);
    const gold = Color(0xFFC9A24B);
    const radii = [46.0, 62.0, 80.0, 100.0];
    const alphas = [0.60, 0.40, 0.25, 0.13];
    for (var i = 0; i < radii.length; i++) {
      canvas.drawCircle(
          c,
          radii[i],
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = i == 0 ? 1.5 : 1.1
            ..color = gold.withValues(alpha: alphas[i] * (dark ? 0.8 : 1)));
    }
  }

  @override
  bool shouldRepaint(covariant _ChromaRings old) => old.rtl != rtl || old.dark != dark;
}
