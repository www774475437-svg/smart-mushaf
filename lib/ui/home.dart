import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../data/quran.dart';
import '../data/surah_names.dart';
import '../services/settings.dart';
import '../services/store.dart';
import 'adhkar.dart';
import 'asma.dart';
import 'books.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'fiqh_book.dart';
import 'hifz_extras.dart';
import 'hifz_plan.dart';
import 'khatma.dart';
import 'today.dart';
import 'more_screen.dart';
import 'fihris.dart';
import 'memorize.dart';
import 'prayer_screen.dart';
import 'tasmee.dart';
import 'reader.dart';
import 'search.dart';
import 'share_image.dart';
import 'account.dart';
import 'stats.dart';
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
                        tone: adhkarTone,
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
                // what he set for himself today
                const TodayCard(),
                _TasmeeCard(page: lp, mistakes: st.mistakes.length),
                // continue reading
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
                  child: SoftCard(
                    padding: const EdgeInsets.fromLTRB(16, 12, 14, 14),
                    onTap: () => MushafScreen.open(context, lp),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Row(children: [
                        TintSquare(Icons.menu_book_rounded, brownOf(context), size: 46),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(tr('متابعة القراءة'), style: TextStyle(color: softInk(context), fontSize: 12.5, fontWeight: FontWeight.w600)),
                            Text('سورة ${surahName(q.surahOfPage(lp))}',
                                style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, height: 1.5)),
                          ]),
                        ),
                        Text('صفحة ${ar(lp)} • الجزء ${ar(q.juzOfPage(lp))}',
                            style: TextStyle(color: brownOf(context), fontWeight: FontWeight.w700, fontSize: 13)),
                        FwdIcon(color: softInk(context)),
                      ]),
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: lp / 604,
                          minHeight: 5,
                          backgroundColor: brownOf(context).withValues(alpha: 0.15),
                          color: brownOf(context),
                        ),
                      ),
                    ]),
                  ),
                ),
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
                if (st.hasKhatma)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
                    child: _KhatmaMini(),
                  ),
                const SectionTitle('استكشف'),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(children: [
                    _pair(
                      _Tool('الإحصائيات', Icons.insights_rounded, const Color(0xFF8A5E24), 'القراءة والحفظ والتسميع', () => go(const StatsScreen())),
                      kStoreBuild
                          ? const SizedBox()
                          : _Tool('الحساب والنسخ', Icons.cloud_done_rounded, const Color(0xFF8A5E24), 'تنتقل بياناتك إلى أي هاتف', () => go(const AccountScreen())),
                    ),
                    _pair(
                      _Tool('التقويم الهجري', Icons.calendar_month_rounded, const Color(0xFF34466F),
                          hijriText(DateTime.now(), AppSettings.I.numOf('hijriShift', 0)), () => go(const HijriScreen())),
                      _Tool('أسماء الله الحسنى', Icons.menu_book_rounded, const Color(0xFF66508C), 'الأسماء وشرحها', () => go(const AsmaScreen())),
                    ),
                    _pair(
                      _Tool('الفهرس والعلامات', Icons.bookmarks_rounded, const Color(0xFF8A5E24), 'السور والأجزاء وعلاماتك',
                          () => showFihris(context, page: lp, onGo: (p, g) {
                                mushafRequest.value = (p, g);
                                navRequest.value = kTabMushaf;
                              })),
                      _Tool('الإنجازات', Icons.emoji_events_rounded, const Color(0xFF7A2F3E), 'الأهداف والأوسمة',
                          () => go(const AchievementsScreen())),
                    ),
                    _pair(
                      _Tool('الختمة', Icons.event_available_rounded, const Color(0xFF2F6F5E),
                          st.hasKhatma ? 'اليوم ${ar(st.khatmaToday)} من ${ar(st.khatmaDays)}' : 'ابدأ ختمة', () => go(const KhatmaScreen())),
                      _Tool('الزكاة', Icons.percent_rounded, const Color(0xFF5B6878), 'حاسبة الزكاة', () => go(const ZakatScreen())),
                    ),
                    _pair(
                      _Tool('قضاء رمضان', Icons.nights_stay_rounded, const Color(0xFF9A5633),
                          left > 0 ? 'بقي ${ar(left)}' : 'سجّل أيامك', () => go(const QadaScreen())),
                      _Tool('خريطة الحفظ', Icons.grid_view_rounded, const Color(0xFF3E7C4A), 'صفحات المصحف بألوان حفظك',
                          () => go(const HifzMapScreen())),
                    ),
                    _pair(
                      _Tool('فقه الأدعية والأذكار', Icons.auto_stories_rounded, const Color(0xFF6E4A1E), 'كتاب عبد الرزاق البدر',
                          () => go(const FiqhBookScreen())),
                      _Tool('الأجر بالنشر', Icons.ios_share_rounded, const Color(0xFF6E8440), 'ادعُ غيرك إلى التطبيق',
                          () => Share.share('تطبيق «تبيان القرآن»: مصحف وتسميع وتفاسير وأذكار.\nhttps://github.com/www774475437-svg/smart-mushaf/releases/latest')),
                    ),
                    _pair(
                      _Tool('المزيد', Icons.apps_rounded, const Color(0xFF455A64), 'الاختبارات والتدبّر وسائر الأقسام',
                          () => go(MoreScreen(onTab: onTab))),
                      const SizedBox(),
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

/// One of the two large cards on top. Its colour drifts slowly, and its picture lives: the sun
/// climbs in the morning, the moon sways among its lights in the evening, and the hands of the
/// supplication rise a little under a soft light.
class _Door extends StatefulWidget {
  final String title, line, note;

  /// 0 the morning sun, 1 the evening moon, 2 the raised hands.
  final int art;
  final Color tone;
  final VoidCallback onTap;
  const _Door({required this.title, required this.line, required this.note, required this.art, required this.tone, required this.onTap});

  @override
  State<_Door> createState() => _DoorState();
}

class _DoorState extends State<_Door> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 16))..repeat();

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
        borderRadius: BorderRadius.circular(26),
        onTap: widget.onTap,
        child: SizedBox(
          height: 196,
          child: Stack(children: [
            // the ground: the same colours as before, moving like slow water
            Positioned.fill(
              child: RepaintBoundary(
                child: AnimatedBuilder(
                  animation: _c,
                  builder: (context, _) {
                    final a = _c.value * 2 * math.pi;
                    final near = hsl.withHue((hsl.hue + 26 * math.sin(a)) % 360).toColor();
                    final far = hsl.withHue((hsl.hue - 22 * math.sin(a + 1.3)) % 360).toColor();
                    return DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(26),
                        gradient: LinearGradient(
                          begin: Alignment(0.95 * math.cos(a), -1),
                          end: Alignment(-0.95 * math.cos(a), 1),
                          stops: [0, 0.58 + 0.12 * math.sin(a), 1],
                          colors: [
                            Color.alphaBlend(near.withValues(alpha: dark ? 0.32 : 0.19), face),
                            face,
                            Color.alphaBlend(far.withValues(alpha: dark ? 0.16 : 0.09), face),
                          ],
                        ),
                        border: Border.all(color: tone.withValues(alpha: 0.22)),
                        boxShadow: dark ? null : const [BoxShadow(color: Color(0x0F5A4020), blurRadius: 12, offset: Offset(0, 3))],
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
                    builder: (_, __) => CustomPaint(size: const Size.square(62), painter: _DoorArt(widget.art, _c.value, tone)),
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
                Text(tr(widget.note),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, color: softInk(context), height: 1.5)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

/// The living picture in the round face of a large card.
class _DoorArt extends CustomPainter {
  final int art;
  final double v;
  final Color tone;
  const _DoorArt(this.art, this.v, this.tone);

  @override
  void paint(Canvas c, Size s) {
    final w = s.width;
    final mid = Offset(w / 2, w / 2);
    final a = v * 2 * math.pi;
    final white = Paint()..color = Colors.white;
    // a breath of light round the face
    c.drawCircle(mid, w / 2 - 1 + 2.0 * (math.sin(a * 2) + 1) / 2, Paint()..color = tone.withValues(alpha: 0.16));
    c.drawCircle(mid, w / 2 - 3, Paint()..color = tone);
    c.save();
    c.clipPath(Path()..addOval(Rect.fromCircle(center: mid, radius: w / 2 - 3)));
    if (art == 0) {
      // the sun climbs and comes back, its rays turning
      final k = (math.sin(a) + 1) / 2;
      final p = Offset(w * (0.42 + 0.10 * k), w * (0.62 - 0.16 * k));
      c.drawCircle(p, w * 0.33, Paint()..color = Colors.white.withValues(alpha: 0.10 + 0.08 * k));
      c.drawCircle(p, w * 0.145, white);
      final ray = Paint()
        ..color = Colors.white
        ..strokeWidth = w * 0.045
        ..strokeCap = StrokeCap.round;
      for (var i = 0; i < 8; i++) {
        final r = a + i * math.pi / 4;
        final d = Offset(math.cos(r), math.sin(r));
        c.drawLine(p + d * (w * 0.215), p + d * (w * (0.27 + 0.015 * math.sin(a * 4 + i))), ray);
      }
    } else if (art == 1) {
      // the moon sways, and three small lights come and go beside it
      final k = math.sin(a);
      final r = w * 0.215;
      c.save();
      c.translate(w * (0.46 + 0.025 * k), w * (0.52 - 0.03 * k));
      c.rotate(-0.55 + 0.14 * k);
      c.drawPath(
          Path.combine(
            PathOperation.difference,
            Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: r)),
            Path()..addOval(Rect.fromCircle(center: Offset(r * 0.52, -r * 0.12), radius: r * 0.88)),
          ),
          white);
      c.restore();
      const lights = [(0.70, 0.30, 0.0, 0.034), (0.79, 0.53, 2.1, 0.026), (0.63, 0.71, 4.2, 0.022)];
      for (final l in lights) {
        final t = (math.sin(a * 3 + l.$3) + 1) / 2;
        c.drawCircle(Offset(w * l.$1, w * l.$2), w * l.$4 * (0.7 + 0.3 * t), Paint()..color = Colors.white.withValues(alpha: 0.30 + 0.70 * t));
      }
    } else {
      // two open hands raised together, a soft light coming down on them
      final t = (math.sin(a * 2) + 1) / 2;
      c.drawCircle(Offset(w / 2, w * 0.12), w * (0.24 + 0.05 * t), Paint()..color = Colors.white.withValues(alpha: 0.10 + 0.12 * t));
      final sc = w * 0.0305;
      c.translate(w / 2 - 12 * sc, w / 2 - 11.4 * sc - w * 0.02 * t);
      c.scale(sc);
      final hand = Path()
        ..moveTo(11.3, 20.5)
        ..cubicTo(8.2, 20.5, 6.2, 18.6, 5.6, 15.8)
        ..lineTo(3.0, 10.6)
        ..cubicTo(2.5, 9.6, 3.0, 8.6, 3.9, 8.3)
        ..cubicTo(4.7, 8.0, 5.5, 8.4, 5.9, 9.2)
        ..lineTo(6.6, 10.6)
        ..lineTo(6.6, 5.2)
        ..cubicTo(6.6, 4.3, 7.2, 3.7, 8.0, 3.7)
        ..cubicTo(8.8, 3.7, 9.3, 4.3, 9.3, 5.2)
        ..lineTo(9.3, 4.2)
        ..cubicTo(9.3, 3.3, 9.8, 2.8, 10.5, 2.8)
        ..cubicTo(11.1, 2.8, 11.6, 3.3, 11.6, 4.2)
        ..lineTo(11.6, 20.5)
        ..close();
      final cut = Paint()
        ..color = tone
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.7
        ..strokeCap = StrokeCap.round;
      for (final flip in const [false, true]) {
        c.save();
        if (flip) {
          c.translate(24, 0);
          c.scale(-1, 1);
        }
        c.drawPath(hand, white);
        c.drawLine(const Offset(9.3, 5.5), const Offset(9.3, 10.5), cut);
        c.restore();
      }
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_DoorArt o) => o.v != v || o.art != art || o.tone != tone;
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

class _KhatmaMini extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final st = UserStore.I;
    final day = st.khatmaToday;
    final done = st.khatmaDone.contains(day);
    return Material(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(14),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        leading: IconSquare(done ? Icons.check_rounded : Icons.event_note_rounded, brownOf(context)),
        title: Text('ورد اليوم ${ar(day)} من ${ar(st.khatmaDays)}', style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text('من صفحة ${ar(st.khatmaFrom(day))} إلى ${ar(st.khatmaTo(day))}${done ? ' • تمّ' : ''}'),
        trailing: const FwdIcon(),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const KhatmaScreen())),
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
