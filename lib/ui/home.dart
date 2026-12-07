import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/quran.dart';
import '../data/surah_names.dart';
import '../services/settings.dart';
import '../services/store.dart';
import '../services/wird_run.dart';
import 'adhkar.dart';
import 'asma.dart';
import 'books.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'hifz_extras.dart';
import 'hifz_plan.dart';
import 'khatma.dart';
import 'car_mode.dart';
import 'quran_counts.dart';
import 'today.dart';
import 'more_screen.dart';
import 'fihris.dart';
import 'memorize.dart';
import 'prayer_screen.dart';
import 'tasmee.dart';
import 'reader.dart';
import 'search.dart';
import 'share_image.dart';
import 'smart_tafsir.dart';
import 'stats.dart';
import 'report.dart';
import 'tests_hub.dart';
import 'tools.dart';

/// «تصفح»: the remembrances and supplications on top, then reading, then the tools to explore.
class HomeScreen extends StatelessWidget {
  final ValueChanged<int> onTab;
  const HomeScreen({super.key, required this.onTab});

  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    void go(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListenableBuilder(
          listenable: Listenable.merge([UserStore.I, AppSettings.I]),
          builder: (context, _) {
            final st = UserStore.I;
            final q = QuranData.I;
            final lp = st.lastPage;
            final hour = DateTime.now().hour;
            final evening = hour >= 15 || hour < 3;
            final left = AppSettings.I.numOf('qadaOwed', 0) - AppSettings.I.numOf('qadaDone', 0);
            return ListView(
              padding: EdgeInsets.only(bottom: barRoom(context)),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 14, 16, 4),
                  child: Row(
                    children: [
                      Expanded(child: Text(tr('تصفح'), style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800, height: 1.3))),
                      Container(
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.surface,
                          borderRadius: BorderRadius.circular(26),
                          boxShadow: dark ? null : const [BoxShadow(color: Color(0x145A4020), blurRadius: 12, offset: Offset(0, 3))],
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          IconButton(tooltip: tr('البحث'), onPressed: () => go(const SearchScreen()), icon: const Icon(Icons.search_rounded)),
                          IconButton(tooltip: tr('الإعدادات'), onPressed: () => onTab(4), icon: const Icon(Icons.settings_rounded)),
                        ]),
                      ),
                    ],
                  ),
                ),
                AppSettings.I.hintSeen('home_mic')
                    ? const SizedBox.shrink()
                    : Padding(
                        padding: EdgeInsets.fromLTRB(14, 8, 14, 0),
                        child: HintCard(id: 'home_mic', text: tr('بطاقة «التسميع» هنا تفتح التسميع على آخر صفحة قرأتها، أو على سورة أو جزء.'), icon: Icons.mic_rounded),
                      ),
                // the two large doors: remembrances and supplications
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                      child: _Door(
                        title: tr('الأذكار'),
                        line: evening ? 'اقرأ أذكار المساء' : 'اقرأ أذكار الصباح',
                        note: tr('الصباح والمساء والنوم وسائر الأحوال'),
                        art: evening ? 1 : 0,
                        tone: evening ? const Color(0xFF4E5BA6) : adhkarTone,
                        onTap: () => go(const AdhkarScreen()),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _Door(
                        title: tr('الأدعية'),
                        line: tr('من القرآن والسنة'),
                        note: tr('أدعية القرآن، والمأثور، وآداب الدعاء'),
                        art: 2,
                        tone: duaTone,
                        onTap: () => go(const DuaScreen()),
                      ),
                    ),
                  ]),
                ),
                // the prayer times, right under the adhkar
                const PrayerCard(),
                const HijriCard(),
                const _KhatmaCard(),
                // what he set for himself today
                const TodayCard(),
                _TasmeeCard(page: lp, mistakes: st.mistakes.length),
                const TestsCard(),
                if (DateTime.now().weekday == DateTime.friday)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                    child: Material(
                      color: kGold.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(18),
                      child: ListTile(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                        leading: const Icon(Icons.wb_sunny_rounded, color: kGoldDeep),
                        title: Text(tr('يوم الجمعة'), style: TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text(tr('اقرأ سورة الكهف')),
                        trailing: const FwdIcon(),
                        onTap: () => MushafScreen.open(context, q.surahPage(18)),
                      ),
                    ),
                  ),
                const _WeekCard(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 2),
                  child: Row(
                    children: [
                      _Stat(Icons.menu_book_rounded, ar(st.pagesToday), 'صفحة اليوم'),
                      const SizedBox(width: 8),
                      _Stat(Icons.local_fire_department_rounded, ar(st.streak), 'أيام متتالية'),
                      const SizedBox(width: 8),
                      _Stat(Icons.verified_rounded, ar(st.memorized.length), 'سورة محفوظة'),
                    ],
                  ),
                ),
                if (st.hasPlan)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                    child: Material(
                      color: Theme.of(context).colorScheme.surface,
                      borderRadius: BorderRadius.circular(18),
                      child: ListTile(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                        leading: IconSquare(st.planDoneToday ? Icons.check_rounded : Icons.flag_rounded, brownOf(context)),
                        title: Text(st.planDoneToday ? tr('أتممت ورد الحفظ اليوم') : 'ورد الحفظ اليوم',
                            style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text(st.planDoneToday ? 'ورد الغد: ${planText()}' : planText()),
                        trailing: const FwdIcon(),
                        onTap: () => go(const HifzPlanScreen()),
                      ),
                    ),
                  ),
                const SectionTitle('استكشف'),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(children: [
                    _pair(
                      _Tool('الإحصائيات', Icons.bar_chart_rounded, const Color(0xFF8A5E24), 'القراءة والحفظ والتسميع', () => go(const StatsScreen())),
                      _Tool('أعداد القرآن', Icons.pin_rounded, const Color(0xFF8A5E24), 'كم وردت كل كلمة ومواضعها', () => go(const QuranCountsScreen())),
                    ),
                    _pair(
                      _Tool('التفسير الذكي', Icons.lightbulb_rounded, const Color(0xFF8A5E24), 'تفسير الصفحة والبحث فيه', () => go(const SmartTafsirScreen())),
                      _Tool('التقرير الأسبوعي', Icons.insights_rounded, const Color(0xFF34466F), 'ما قرأته وسمّعته في سبعة أيام',
                          () => go(const WeeklyReportScreen())),
                    ),
                    _pair(
                      _Tool('أسماء الله الحسنى', Icons.menu_book_rounded, const Color(0xFF66508C), 'الأسماء وشرحها', () => go(const AsmaScreen())),
                      _Tool('الفهرس والعلامات', Icons.bookmarks_rounded, const Color(0xFF8A5E24), 'السور والأجزاء وعلاماتك',
                          () => showFihris(context, page: lp, onGo: (p, g) {
                                mushafRequest.value = (p, g);
                                navRequest.value = kTabMushaf;
                              })),
                    ),
                    _pair(
                      _Tool('الإنجازات', Icons.emoji_events_rounded, const Color(0xFF7A2F3E), 'الأهداف والأوسمة',
                          () => go(const AchievementsScreen())),
                      _Tool('خريطة الحفظ', Icons.grid_view_rounded, const Color(0xFF3E7C4A), 'صفحات المصحف بألوان حفظك',
                          () => go(const HifzMapScreen())),
                    ),
                    _pair(
                      _Tool('وضع السيارة', Icons.directions_car_rounded, const Color(0xFF455A64), 'أزرار كبيرة للاستماع وأنت تقود', () => openCarMode(context)),
                      _Tool('الزكاة', Icons.percent_rounded, const Color(0xFF5B6878), 'حاسبة الزكاة', () => go(const ZakatScreen())),
                    ),
                    _pair(
                      _Tool('قضاء رمضان', Icons.nights_stay_rounded, const Color(0xFF9A5633),
                          left > 0 ? 'بقي ${ar(left)}' : 'سجّل أيامك', () => go(const QadaScreen())),
                      _Tool('المزيد', Icons.apps_rounded, const Color(0xFF455A64), 'خطة الحفظ والتدبّر',
                          () => go(MoreScreen(onTab: onTab))),
                    ),
                  ]),
                ),
                const _AyahOfDay(),
                const SectionTitle('سور تُقرأ كثيرًا'),
                SizedBox(
                  height: 48,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    children: [
                      for (final s in const [18, 36, 67, 56, 55, 32, 2, 112])
                        Padding(
                          padding: const EdgeInsetsDirectional.only(end: 8),
                          child: ActionChip(
                            label: Text('سورة ${surahName(s)}'),
                            onPressed: () => MushafScreen.open(context, q.surahPage(s)),
                          ),
                        ),
                    ],
                  ),
                ),
                if (st.bookmarks.isNotEmpty) ...[
                  const SectionTitle('آخر العلامات'),
                  for (final b in st.bookmarks.take(3))
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
                      child: Material(
                        color: dark ? const Color(0xFF0D0D0F) : Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        child: ListTile(
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                          leading: const Icon(Icons.bookmark_rounded, color: kGold),
                          title: Text(b.g >= 0 ? q.ayahs[b.g].ref : 'صفحة ${ar(b.page)} • سورة ${surahName(q.surahOfPage(b.page))}'),
                          onTap: () => MushafScreen.open(context, b.page, flashG: b.g >= 0 ? b.g : null),
                        ),
                      ),
                    ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  static Widget _pair(Widget a, Widget b) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(child: a),
            const SizedBox(width: 12),
            Expanded(child: b),
          ]),
        ),
      );
}

/// «التسميع» on the browse page: reciting the last page at once, a whole surah or juz, or the kept mistakes.
class _TasmeeCard extends StatelessWidget {
  final int page, mistakes;
  const _TasmeeCard({required this.page, required this.mistakes});

  @override
  Widget build(BuildContext context) {
    final brown = brownOf(context);
    void go(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));
    Widget act(IconData icon, String text, VoidCallback f) => Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: f,
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 3),
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
              decoration: BoxDecoration(color: brown.withValues(alpha: 0.11), borderRadius: BorderRadius.circular(14)),
              child: Column(children: [
                Icon(icon, color: brown, size: 22),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(text, maxLines: 1, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: brown)),
                ),
              ]),
            ),
          ),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
      child: SoftCard(
        padding: const EdgeInsets.fromLTRB(13, 14, 13, 13),
        onTap: () => go(const MemorizeScreen()),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: Row(children: [
              TintSquare(Icons.mic_rounded, brown, size: 46),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr('التسميع'), style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, height: 1.5)),
                  Text(tr('اقرأ من حفظك، والتطبيق يتابعك وينبّهك على الخطأ'),
                      maxLines: 2, style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.6)),
                ]),
              ),
              FwdIcon(color: softInk(context)),
            ]),
          ),
          const SizedBox(height: 12),
          Row(children: [
            act(Icons.play_arrow_rounded, 'صفحة ${ar(page)}', () => go(TasmeeScreen(page: page, autoStart: true))),
            act(Icons.spatial_audio_off_rounded, 'سورة أو جزء', () => showTasmeeRangeSheet(context)),
            act(Icons.rule_rounded, mistakes > 0 ? 'أخطائي ${ar(mistakes)}' : 'أخطائي', () => go(const MemorizeScreen(tab: 2))),
          ]),
        ]),
      ),
    );
  }
}

/// One of the two large cards on top: a white card with a breath of colour moving in its corners,
/// and a living picture. On the adhkar card the sun and the moon are two round faces, the one of
/// this hour in front and the other turning slowly behind it; on the dua card an open hand under
/// a soft light.
class _Door extends StatefulWidget {
  final String title, line, note;

  /// 0 the morning (the sun in front), 1 the evening (the moon in front), 2 the open hand.
  final int art;
  final Color tone;
  final VoidCallback onTap;
  const _Door({required this.title, required this.line, required this.note, required this.art, required this.tone, required this.onTap});

  @override
  State<_Door> createState() => _DoorState();
}

class _DoorState extends State<_Door> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 14))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    final face = Theme.of(context).colorScheme.surface;
    final tone = widget.tone;
    final hsl = HSLColor.fromColor(tone);
    return Pulse(
      low: 0.97,
      child: InkWell(
        borderRadius: BorderRadius.circular(28),
        onTap: widget.onTap,
        child: SizedBox(
          height: 204,
          child: Stack(children: [
            Positioned.fill(
              child: RepaintBoundary(
                child: AnimatedBuilder(
                  animation: _c,
                  builder: (context, _) {
                    final a = _c.value * 2 * math.pi;
                    final near = hsl.withHue((hsl.hue + 22 * math.sin(a)) % 360).toColor();
                    final far = hsl.withHue((hsl.hue - 18 * math.sin(a + 1.3)) % 360).toColor();
                    return DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(28),
                        gradient: LinearGradient(
                          begin: Alignment(0.95 * math.cos(a), -1),
                          end: Alignment(-0.95 * math.cos(a), 1),
                          stops: [0, 0.34 + 0.06 * math.sin(a), 0.72, 1],
                          colors: [
                            Color.alphaBlend(near.withValues(alpha: dark ? 0.30 : 0.16), face),
                            face,
                            face,
                            Color.alphaBlend(far.withValues(alpha: dark ? 0.20 : 0.12), face),
                          ],
                        ),
                        border: Border.all(color: dark ? Colors.white10 : tone.withValues(alpha: 0.16)),
                        boxShadow: dark ? null : const [BoxShadow(color: Color(0x12000000), blurRadius: 18, offset: Offset(0, 6))],
                      ),
                    );
                  },
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 16, 14, 14),
              child: Column(children: [
                RepaintBoundary(
                  child: AnimatedBuilder(
                    animation: _c,
                    builder: (_, __) => CustomPaint(size: const Size(112, 72), painter: _DoorArt(widget.art, _c.value, dark)),
                  ),
                ),
                const SizedBox(height: 8),
                Text(tr(widget.title), style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, height: 1.4)),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(tr(widget.line),
                      style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: dark ? Color.lerp(tone, Colors.white, 0.5) : tone, height: 1.6)),
                ),
                const Spacer(),
                SizedBox(
                  height: 36,
                  child: Center(
                    child: Text(tr(widget.note),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11.5, color: softInk(context), height: 1.5)),
                  ),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

/// The living picture of a large card.
class _DoorArt extends CustomPainter {
  final int art;
  final double v;
  final bool dark;
  const _DoorArt(this.art, this.v, this.dark);

  static const _sun = Color(0xFFB8862F), _moon = Color(0xFF4E5BA6), _hand = Color(0xFF3E7A66);

  void _face(Canvas c, Offset o, double r, Color col, {double shade = 0.22}) {
    c.drawCircle(o + Offset(0, r * 0.14), r, Paint()
      ..color = Colors.black.withValues(alpha: shade)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.28));
    c.drawCircle(o, r, Paint()..color = col);
    c.drawCircle(o, r, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.07
      ..color = Colors.white.withValues(alpha: dark ? 0.35 : 0.85));
    // the light caught on the upper edge
    c.drawArc(Rect.fromCircle(center: o, radius: r * 0.82), -2.4, 1.1, false, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.07
      ..strokeCap = StrokeCap.round
      ..color = Colors.white.withValues(alpha: 0.22));
  }

  void _sunMark(Canvas c, Offset o, double r, double a) {
    final white = Paint()..color = Colors.white;
    c.drawCircle(o, r * 0.30, white);
    final ray = Paint()
      ..color = Colors.white
      ..strokeWidth = r * 0.11
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 8; i++) {
      final t = a + i * math.pi / 4;
      final d = Offset(math.cos(t), math.sin(t));
      c.drawLine(o + d * (r * 0.46), o + d * (r * (0.60 + 0.05 * math.sin(a * 4 + i))), ray);
    }
  }

  void _moonMark(Canvas c, Offset o, double r, double a) {
    final k = math.sin(a);
    c.save();
    c.translate(o.dx - r * 0.06, o.dy);
    c.rotate(-0.5 + 0.12 * k);
    final m = r * 0.46;
    c.drawPath(
        Path.combine(
          PathOperation.difference,
          Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: m)),
          Path()..addOval(Rect.fromCircle(center: Offset(m * 0.50, -m * 0.12), radius: m * 0.86)),
        ),
        Paint()..color = Colors.white);
    c.restore();
    const lights = [(0.42, -0.36, 0.0, 0.075), (0.58, 0.10, 2.1, 0.055)];
    for (final l in lights) {
      final t = (math.sin(a * 3 + l.$3) + 1) / 2;
      c.drawCircle(o + Offset(r * l.$1, r * l.$2), r * l.$4 * (0.7 + 0.3 * t), Paint()..color = Colors.white.withValues(alpha: 0.35 + 0.65 * t));
    }
  }

  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;
    final a = v * 2 * math.pi;
    if (art == 2) {
      // the same size and level as the face of the other card
      final r = h * 0.40;
      final o = Offset(w / 2, h * 0.58 + 1.4 * math.sin(a * 2));
      _face(c, o, r, _hand);
      c.save();
      c.clipPath(Path()..addOval(Rect.fromCircle(center: o, radius: r)));
      // one quiet light above the open hand, breathing slowly
      final t = (math.sin(a * 2) + 1) / 2;
      final lo = o + Offset(0, -r * 0.40);
      c.drawCircle(
          lo,
          r * (0.30 + 0.05 * t),
          Paint()
            ..shader = RadialGradient(colors: [Colors.white.withValues(alpha: 0.50 + 0.25 * t), Colors.white.withValues(alpha: 0)])
                .createShader(Rect.fromCircle(center: lo, radius: r * (0.30 + 0.05 * t))));
      c.drawCircle(lo, r * 0.065, Paint()..color = Colors.white.withValues(alpha: 0.85 + 0.15 * t));
      // the whole hand, set in the middle of the circle (its outline spans 1..22 by 11..22)
      final sc = r * 1.08 / 21;
      c.translate(o.dx - 11.5 * sc, o.dy + r * 0.20 - 16.5 * sc);
      c.scale(sc);
      final white = Paint()..color = Colors.white;
      c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(1, 11, 4, 11), const Radius.circular(0.8)), white);
      c.drawPath(
          Path()
            ..moveTo(20, 17)
            ..relativeLineTo(-7, 0)
            ..relativeLineTo(-2.09, -0.73)
            ..relativeLineTo(0.33, -0.94)
            ..lineTo(13, 16)
            ..relativeLineTo(2.82, 0)
            ..relativeCubicTo(0.65, 0, 1.18, -0.53, 1.18, -1.18)
            ..relativeCubicTo(0, -0.49, -0.31, -0.93, -0.77, -1.11)
            ..lineTo(8.97, 11)
            ..lineTo(7, 11)
            ..relativeLineTo(0, 9.02)
            ..lineTo(14, 22)
            ..relativeLineTo(8.01, -3)
            ..relativeCubicTo(-0.01, -1.1, -0.9, -2, -2.01, -2)
            ..close(),
          white);
      c.restore();
      return;
    }
    // two round faces: the one of this hour in front, the other turning slowly behind it
    final R = h * 0.40;
    final front = Offset(w * 0.44, h * 0.58 + 1.4 * math.sin(a * 2));
    final ang = -0.72 + 0.26 * math.sin(a);
    final back = front + Offset(math.cos(ang), math.sin(ang)) * (R * 1.12);
    final day = art == 0;
    _face(c, back, R * 0.80, day ? _moon : _sun, shade: 0.14);
    if (day) {
      _moonMark(c, back, R * 0.80, a);
    } else {
      _sunMark(c, back, R * 0.80, a);
    }
    _face(c, front, R, day ? _sun : _moon);
    if (day) {
      _sunMark(c, front, R, a);
    } else {
      _moonMark(c, front, R, a);
    }
  }

  @override
  bool shouldRepaint(_DoorArt o) => o.v != v || o.art != art || o.dark != dark;
}

/// The khatma on the browse page, in a card of the same build as the prayer times: its living ring,
/// the wird to read now, and one press to go on reading.
class _KhatmaCard extends StatelessWidget {
  const _KhatmaCard();

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: UserStore.I, builder: (context, _) => _card(context));

  Widget _card(BuildContext context) {
    final st = UserStore.I;
    final brown = brownOf(context);
    final soft = softInk(context);
    void open() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const KhatmaScreen()));
    final has = st.hasKhatma;
    final n = st.khatmaDays;
    final next = has ? st.khatmaNext : 0;
    final late = has ? st.khatmaLate : 0;
    String title, sub;
    if (!has) {
      title = tr('الختمة');
      sub = tr('ابدأ ختمة، ويقسم التطبيق المصحف على أيامك');
    } else if (next == 0) {
      title = tr('أتممت الختمة');
      sub = tr('تقبّل الله منك • ابدأ ختمة جديدة');
    } else {
      title = 'الورد ${ar(next)} من ${ar(n)}';
      sub = late > 0
          ? (late == 1 ? 'متأخر يومًا واحدًا' : (late == 2 ? 'متأخر يومين' : 'متأخر ${ar(late)} أيام'))
          : 'من صفحة ${ar(st.khatmaFrom(next))} إلى صفحة ${ar(st.khatmaTo(next))}';
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
      child: SoftCard(
        onTap: open,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Row(children: [
          ProgressRing(
            value: has ? st.khatmaDone.length / n : 0,
            size: 62,
            stroke: 7,
            child: has
                ? Text('${ar((st.khatmaDone.length * 100 / n).round())}%', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: brown))
                : Icon(Icons.menu_book_rounded, color: brown, size: 24),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (has && next > 0) Text(st.khatmaName.isEmpty ? tr('الختمة') : st.khatmaName, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: soft, fontWeight: FontWeight.w600)),
              Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, height: 1.5)),
              Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: late > 0 ? const Color(0xFFB3463F) : soft, height: 1.6)),
            ]),
          ),
          const SizedBox(width: 8),
          if (has && next > 0)
            Pulse(
              low: 0.92,
              child: Material(
                color: brown.withValues(alpha: 0.12),
                shape: const StadiumBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () {
                    // the wird begins walking by itself as the mushaf opens on it
                    WirdRun.I.start();
                    MushafScreen.open(context, st.khatmaFrom(next));
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.play_arrow_rounded, size: 20, color: brown),
                      const SizedBox(width: 3),
                      Text(st.khatmaDone.isEmpty ? tr('ابدأ') : tr('استئناف'), style: TextStyle(fontWeight: FontWeight.w800, color: brown, fontSize: 13.5)),
                    ]),
                  ),
                ),
              ),
            )
          else
            FwdIcon(color: soft),
        ]),
      ),
    );
  }
}

/// A card of «استكشف»: a coloured square, the name, and a quiet line under it.
class _Tool extends StatelessWidget {
  final String title, note;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  const _Tool(this.title, this.icon, this.color, this.note, this.onTap);

  @override
  Widget build(BuildContext context) {
    // a small family of quiet colours, each tile taking one, so the grid is of one piece yet not flat
    const family = [Color(0xFF8A5E24), Color(0xFF2E6B57), Color(0xFF9A6B3A), Color(0xFF4F6B7A)];
    final t = family[title.codeUnits.fold<int>(0, (a, b) => a + b) % family.length];
    return SoftCard(
      radius: 24,
      tint: t,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      onTap: onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        TintSquare(icon, t),
        const SizedBox(height: 10),
        Text(tr(title), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, height: 1.45)),
        const SizedBox(height: 6),
        Text(tr(note), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.5)),
      ]),
    );
  }
}

/// «القراءة»: the pages read on each of the last seven days as bars, with the daily average.
class _WeekCard extends StatelessWidget {
  const _WeekCard();

  static const _names = ['اثنين', 'ثلاثاء', 'أربعاء', 'خميس', 'جمعة', 'سبت', 'أحد'];

  @override
  Widget build(BuildContext context) {
    final st = UserStore.I;
    final brown = brownOf(context);
    final now = DateTime.now();
    final days = [for (var i = 6; i >= 0; i--) DateTime(now.year, now.month, now.day - i)];
    final pages = [for (final d in days) st.dayPages[UserStore.dayKey(d)] ?? 0];
    final total = pages.fold<int>(0, (a, b) => a + b);
    final top = pages.fold<int>(1, (a, b) => b > a ? b : a);
    final avg = (total / 7).round();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: SoftCard(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            TintSquare(Icons.article_rounded, brown, size: 36),
            const SizedBox(width: 10),
            Expanded(child: Text(tr('القراءة'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
            Text(tr('آخر سبعة أيام'), style: TextStyle(fontSize: 12.5, color: softInk(context), fontWeight: FontWeight.w600)),
          ]),
          const SizedBox(height: 10),
          Text('معدل الصفحات اليومي: ${ar(avg)}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          SizedBox(
            height: 118,
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                    if (pages[i] > 0) Text(ar(pages[i]), style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 3),
                    Container(
                      width: 22,
                      height: pages[i] == 0 ? 4.0 : 10.0 + 62.0 * pages[i] / top,
                      decoration: BoxDecoration(
                        color: pages[i] == 0 ? brown.withValues(alpha: 0.15) : (i == 6 ? brown : brown.withValues(alpha: 0.6)),
                        borderRadius: BorderRadius.circular(7),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(_names[days[i].weekday - 1], style: TextStyle(fontSize: 10.5, color: softInk(context), fontWeight: FontWeight.w600)),
                  ]),
                ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final IconData icon;
  final String value, label;
  const _Stat(this.icon, this.value, this.label);
  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            Icon(icon, color: kGoldDeep, size: 22),
            const SizedBox(height: 4),
            Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            Text(tr(label), style: const TextStyle(fontSize: 11.5)),
          ],
        ),
      ),
    );
  }
}

class _AyahOfDay extends StatelessWidget {
  const _AyahOfDay();

  static int pick() {
    final q = QuranData.I;
    final now = DateTime.now();
    final days = DateTime(now.year, now.month, now.day).difference(DateTime(2024, 1, 1)).inDays;
    var g = (days * 7919 + 13) % 6236;
    var tries = 0;
    while ((q.ayahs[g].text.length > 170 || q.ayahs[g].text.length < 40) && tries < 400) {
      g = (g + 97) % 6236;
      tries++;
    }
    return g;
  }

  @override
  Widget build(BuildContext context) {
    final q = QuranData.I;
    final g = pick();
    final ay = q.ayahs[g];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Material(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => MushafScreen.open(context, ay.page, flashG: g),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  children: [
                    const Icon(Icons.wb_sunny_outlined, color: kGoldDeep),
                    const SizedBox(width: 8),
                    Text(tr('آية اليوم'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                    const Spacer(),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.share_rounded, size: 20),
                      onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ShareImageScreen(g: g))),
                    ),
                  ],
                ),
                Text('${ay.text} ${ayahMark(ay.a)}',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontFamily: quranFont(), fontSize: 21, height: 2)),
                const SizedBox(height: 4),
                Text('سورة ${surahName(ay.s)}', style: const TextStyle(color: kGoldDeep, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
