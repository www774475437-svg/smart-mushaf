import 'kalima.dart';
import 'kids.dart';
import 'new_ver.dart';
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart' hide Icon, MaterialPageRoute;
import 'package:url_launcher/url_launcher.dart';
import 'page_route.dart';

import '../data/quran.dart';
import '../data/surah_names.dart';
import '../services/promo.dart';
import '../services/settings.dart';
import '../services/store.dart';
import '../services/wird_run.dart';
import 'adhkar.dart';
import 'mushaf_ayah.dart';
import 'ask.dart';
import 'asma.dart';
import 'ayah_day.dart';
import 'books.dart';
import 'browse_kit.dart';
import '../services/lite.dart';
import 'common.dart';
import 'hifz_extras.dart';
import 'hifz_plan.dart';
import 'khatma.dart';
import 'car_mode.dart';
import 'today.dart';
import 'more_screen.dart';
import 'fihris.dart';
import 'memorize.dart';
import 'prayer_screen.dart';
import 'promo_dev.dart' show kPromoTone, PromoFace;
import 'umrah.dart';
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
            return HeadedList(
              padding: EdgeInsets.only(bottom: barRoom(context)),
              head: BigHead('تصفح', actions: [
                (Sf.search_rounded, tr('البحث'), () => go(const SearchScreen())),
                (Sf.settings_outlined, tr('الإعدادات'), () => onTab(4)),
              ]),
              children: [
                // only on a phone whose version is older than the store's
                const UpdateCard(),
                // «اسأل تبيان»: the app's assistant, first on the page
                const AskCard(),
                // the developer's own card (the Umrah contest, an announcement), when he shows it
                _Promo(onTab: onTab),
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
                // under them, of the same build: the season that is coming, and the khatma
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(child: _SeasonDoor()),
                    SizedBox(width: 12),
                    Expanded(child: _KhatmaDoor()),
                  ]),
                ),
                // the prayer times
                const PrayerCard(),
                // what he set for himself today
                const TodayCard(),
                // «أهدافي الأسبوعية» now lives in «التذكيرات» (الإعدادات), as he asked: nothing of it is lost
                _TasmeeCard(page: lp, mistakes: st.mistakes.length),
                const TestsCard(),
                // «وضع الأطفال»: only in the builds he tries himself on the iPhone
                const KidsDoor(),
                if (DateTime.now().weekday == DateTime.friday)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                    child: Material(
                      color: kGold.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(18),
                      child: ListTile(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                        leading: const Icon(Sf.wb_sunny_rounded, color: kGoldDeep),
                        title: Text(tr('يوم الجمعة'), style: TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text(tr('اقرأ سورة الكهف')),
                        trailing: const FwdIcon(),
                        onTap: () => MushafScreen.open(context, q.surahPage(18)),
                      ),
                    ),
                  ),
                const StatCards(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 2),
                  child: Row(
                    children: [
                      _Stat(Sf.menu_book_rounded, ar(st.pagesToday), 'صفحة اليوم'),
                      const SizedBox(width: 8),
                      _Stat(Sf.local_fire_department_rounded, ar(st.streak), 'أيام متتالية', tone: const Color(0xFFFF9500)),
                      const SizedBox(width: 8),
                      _Stat(Sf.verified_rounded, ar(st.memorized.length), 'سورة محفوظة', tone: const Color(0xFF34C759)),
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
                        leading: IconSquare(st.planDoneToday ? Sf.check_rounded : Sf.flag_rounded, brownOf(context)),
                        title: Text(st.planDoneToday ? tr('أتممت ورد الحفظ اليوم') : 'ورد الحفظ اليوم',
                            style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text(st.planDoneToday ? 'ورد الغد: ${planText()}' : planText()),
                        trailing: const FwdIcon(),
                        onTap: () => go(const HifzPlanScreen()),
                      ),
                    ),
                  ),
                const SectionTitle('استكشف'),
                const ChromaBanner(),
                // «كلمة في صورة»: the words of the Quran explained by pictures; under «القرآن كروما» (asked 2026-12-28)
                const KalimaDoor(),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(children: [
                    _pair(
                      _Tool('الفهرس والعلامات', Sf.bookmarks_rounded, const Color(0xFF8A5E24), 'السور والأجزاء وعلاماتك',
                          () => showFihris(context, page: lp, onGo: (p, g) {
                                mushafRequest.value = (p, g);
                                navRequest.value = kTabMushaf;
                              })),
                      _Tool('أسماء الله الحسنى', CupertinoIcons.list_number_rtl, const Color(0xFF6B4FA0), 'الأسماء وشرحها', () => go(const AsmaScreen())),
                    ),
                    _pair(
                      _Tool('الإنجازات', Sf.emoji_events_rounded, const Color(0xFFA8433A), 'الأهداف والأوسمة',
                          () => go(const AchievementsScreen())),
                      _Tool('قضاء رمضان', Sf.nights_stay_rounded, const Color(0xFF8C3B6A),
                          left > 0 ? 'بقي ${ar(left)}' : 'سجّل أيامك', () => go(const QadaScreen())),
                    ),
                    // the last of them alone, the whole width
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _ToolWide('المزيد', Sf.apps_rounded, const Color(0xFF4F5B66), 'التفسير الذكي وأعداد القرآن والزكاة وخريطة الحفظ',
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
                          leading: const Icon(Sf.bookmark_rounded, color: kGold),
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
/// What the other tabs hold, announced at the head of «تصفح» the way the pilgrims' app announces its
/// own: one wide card at a time in its own colour, which gives way to the next by itself; a finger turns
/// them, small dots under them say which is shown, and a press opens the tab it speaks of.
class _Promo extends StatefulWidget {
  final ValueChanged<int> onTab;
  const _Promo({required this.onTab});
  @override
  State<_Promo> createState() => _PromoState();
}

class _PromoState extends State<_Promo> {
  final _pc = PageController();
  Timer? _t;
  int _i = 0, _n = 0;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 6), (_) {
      if (!mounted || !_pc.hasClients || _n < 2) return;
      _pc.animateToPage((_i + 1) % _n, duration: const Duration(milliseconds: 520), curve: Curves.easeOutCubic);
    });
    // the developer's own card (the Umrah offers, an announcement) comes first when he shows it
    PromoStore.I.watch();
    PromoStore.I.addListener(_again);
  }

  void _again() {
    if (mounted) setState(() {});
  }

  Future<void> _openAd() async {
    // the Umrah contest has its own page inside the app
    if (PromoStore.I.umrah) {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const UmrahScreen()));
      return;
    }
    final link = PromoStore.I.link.trim();
    if (!link.startsWith('https://')) return;
    try {
      await launchUrl(Uri.parse(link), mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  @override
  void dispose() {
    PromoStore.I.removeListener(_again);
    _t?.cancel();
    _pc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final brown = brownOf(context);
    final ad = PromoStore.I;
    final items = <(int, IconData, Color, String, String, String)>[
      if (ad.shown) (-1, Sf.mosque_rounded, kPromoTone, ad.title, ad.text, ad.button.isEmpty ? tr('التفاصيل') : ad.button),
    ];
    _n = items.length;
    if (_i >= _n) _i = 0;
    // nothing of his to show: the page begins with what is under it
    if (items.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(children: [
        SizedBox(
          height: 148,
          child: PageView.builder(
            controller: _pc,
            itemCount: items.length,
            onPageChanged: (i) => setState(() => _i = i),
            itemBuilder: (_, i) {
              final it = items[i];
              // the developer's own card: in the app's own colour and with its own button
              if (it.$1 < 0) {
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Pulse(
                      low: 0.98,
                      child: PromoFace(
                          title: it.$4,
                          text: it.$5,
                          button: it.$6,
                          onTap: _openAd,
                          kaaba: ad.umrah,
                          note: !ad.umrah || ad.daysLeft == null ? '' : (ad.daysLeft! > 0 ? '${tr('بقي')} ${ar(ad.daysLeft!)} ${tr('يومًا')}' : tr('انتهت المسابقة')))),
                );
              }
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Pulse(
                  low: 0.98,
                  child: Material(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(26),
                    clipBehavior: Clip.antiAlias,
                    child: Ink(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: AlignmentDirectional.topStart,
                          end: AlignmentDirectional.bottomEnd,
                          colors: [Color.lerp(it.$3, Colors.white, 0.10)!, Color.lerp(it.$3, Colors.black, 0.30)!],
                        ),
                      ),
                      child: InkWell(
                        onTap: () => it.$1 < 0 ? _openAd() : widget.onTab(it.$1),
                        child: Stack(children: [
                          // the mark of the tab, large and faint, at the far corner
                          PositionedDirectional(end: -14, bottom: -22, child: Icon(it.$2, size: 124, color: Colors.white.withValues(alpha: 0.10))),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Container(
                                width: 50,
                                height: 50,
                                decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(16)),
                                child: Icon(it.$2, color: Colors.white, size: 27),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text(it.$4, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800, height: 1.4)),
                                  const SizedBox(height: 2),
                                  Text(it.$5,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(color: Colors.white.withValues(alpha: 0.86), fontSize: 12.5, height: 1.6)),
                                  const Spacer(),
                                  Container(
                                    padding: const EdgeInsetsDirectional.fromSTEB(12, 5, 8, 5),
                                    decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(20)),
                                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                                      Text(it.$6, style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w800)),
                                      const SizedBox(width: 2),
                                      const FwdIcon(color: Colors.white, size: 15),
                                    ]),
                                  ),
                                ]),
                              ),
                            ]),
                          ),
                        ]),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        if (items.length > 1) const SizedBox(height: 8),
        if (items.length > 1) Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (var k = 0; k < items.length; k++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: k == _i ? 18 : 6,
              height: 6,
              decoration: BoxDecoration(color: k == _i ? brown : brown.withValues(alpha: 0.25), borderRadius: BorderRadius.circular(3)),
            ),
        ]),
      ]),
    );
  }
}

class _TasmeeCard extends StatelessWidget {
  final int page, mistakes;
  const _TasmeeCard({required this.page, required this.mistakes});

  @override
  Widget build(BuildContext context) {
    final brown = brownOf(context);
    void go(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));
    Widget act(IconData icon, String text, VoidCallback f, [Color? tone]) => Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: f,
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 3),
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
              decoration: BoxDecoration(color: (tone ?? brown).withValues(alpha: 0.12), borderRadius: BorderRadius.circular(14)),
              child: Column(children: [
                Icon(icon, color: tone ?? brown, size: 22),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(text, maxLines: 1, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: isDark(context) ? Colors.white : const Color(0xFF1C1810))),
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
              TintSquare(Sf.mic_rounded, const Color(0xFFFF2D55), size: 46, full: true),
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
            act(Sf.play_arrow_rounded, 'صفحة ${ar(page)}', () => go(TasmeeScreen(page: page, autoStart: true)), const Color(0xFF007AFF)),
            act(Sf.spatial_audio_off_rounded, 'سورة أو جزء', () => showTasmeeRangeSheet(context), const Color(0xFFAF52DE)),
            act(Sf.rule_rounded, mistakes > 0 ? 'أخطائي ${ar(mistakes)}' : 'أخطائي', () => go(const MemorizeScreen(tab: 2)), const Color(0xFFFF9500)),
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

  /// In place of the painted picture, and in place of the quiet note at the foot.
  final Widget? artChild, foot;
  final Color? lineColor;
  const _Door(
      {required this.title,
      required this.line,
      required this.note,
      required this.art,
      required this.tone,
      required this.onTap,
      this.artChild,
      this.foot,
      this.lineColor});

  @override
  State<_Door> createState() => _DoorState();
}

class _DoorState extends State<_Door> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 14));
  // the colours drift for ever; on a weak phone they stand still (see Endless)
  late final Endless _drift = Endless(_c);

  @override
  void initState() {
    super.initState();
    _drift;
  }

  @override
  void dispose() {
    _drift.dispose();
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
                widget.artChild ??
                    RepaintBoundary(
                      child: AnimatedBuilder(
                        animation: _c,
                        builder: (_, __) => CustomPaint(size: const Size(112, 72), painter: _DoorArt(widget.art, _c.value, dark)),
                      ),
                    ),
                const SizedBox(height: 8),
                FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(tr(widget.title), maxLines: 1, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, height: 1.4))),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(tr(widget.line),
                      style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: widget.lineColor ?? (dark ? Color.lerp(tone, Colors.white, 0.5) : tone), height: 1.6)),
                ),
                const Spacer(),
                SizedBox(
                  height: 36,
                  child: widget.foot ?? Center(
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

/// A card of «استكشف»: a coloured square, the name, and a quiet line under it.
class _Tool extends StatelessWidget {
  final String title, note;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  const _Tool(this.title, this.icon, this.color, this.note, this.onTap);

  @override
  Widget build(BuildContext context) {
    // each tile in its own rich colour, so the eye finds it at once
    final t = color;
    return SoftCard(
      radius: 26,
      tint: t,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      onTap: onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Orb(icon, t),
        const SizedBox(height: 12),
        Text(tr(title), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, height: 1.45)),
        const SizedBox(height: 6),
        Text(tr(note), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.5)),
      ]),
    );
  }
}

/// The same tile over the whole width: its mark, and its words beside it.
class _ToolWide extends StatelessWidget {
  final String title, note;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  const _ToolWide(this.title, this.icon, this.color, this.note, this.onTap);

  @override
  Widget build(BuildContext context) => SoftCard(
        radius: 26,
        tint: color,
        padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
        onTap: onTap,
        child: Row(children: [
          Orb(icon, color),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr(title), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, height: 1.45)),
              Text(tr(note), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.5)),
            ]),
          ),
          FwdIcon(size: 17, color: softInk(context)),
        ]),
      );
}

class _Stat extends StatelessWidget {
  final IconData icon;
  final String value, label;
  final Color? tone;
  const _Stat(this.icon, this.value, this.label, {this.tone});
  @override
  Widget build(BuildContext context) {
    // small and quiet, the same build as the three of «ميدان الحفظ»: a wash of its own colour from one
    // corner, a small mark in that colour, the number strong and its name soft under it
    final t = tone ?? brownOf(context);
    return Expanded(
      child: SoftCard(
        tint: t,
        radius: 20,
        padding: const EdgeInsets.fromLTRB(8, 11, 8, 9),
        child: Column(
          children: [
            Icon(icon, size: 15, color: isDark(context) ? Color.lerp(t, Colors.white, 0.35) : t),
            const SizedBox(height: 5),
            Text(value, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, height: 1.3)),
            FittedBox(fit: BoxFit.scaleDown, child: Text(tr(label), maxLines: 1, style: TextStyle(fontSize: 11.5, color: softInk(context), fontWeight: FontWeight.w600))),
          ],
        ),
      ),
    );
  }
}

class _AyahOfDay extends StatelessWidget {
  const _AyahOfDay();

  @override
  Widget build(BuildContext context) {
    final q = QuranData.I;
    final g = ayahOfDay();
    final ay = q.ayahs[g];
    final soft = softInk(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: SoftCard(
        radius: 24,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AyahDayScreen())),
        child: Column(children: [
          Row(children: [
            const Icon(Sf.wb_sunny_outlined, color: kGoldDeep),
            const SizedBox(width: 8),
            Expanded(child: Text(tr('آية اليوم'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
            Text(tr('التفسير والمشاركة'), style: TextStyle(fontSize: 12.5, color: soft, fontWeight: FontWeight.w600)),
            FwdIcon(color: soft),
          ]),
          const SizedBox(height: 6),
          // the mushaf's own letters with the colours of tajweed, as on its page
          MushafAyah(g, size: 21, ink: Theme.of(context).colorScheme.onSurface, dark: isDark(context)),
          const SizedBox(height: 4),
          Text('سورة ${surahName(ay.s)}', style: const TextStyle(color: kGoldDeep, fontWeight: FontWeight.w600)),
        ]),
      ),
    );
  }
}

/// A round face of a large card: a colour, a bright rim and a soft shadow under it.
class _Face extends StatelessWidget {
  final double size;
  final Color color;
  final Widget child;
  const _Face({required this.size, required this.color, required this.child});
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: LinearGradient(
              begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(color, Colors.white, 0.16)!, color]),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white.withValues(alpha: isDark(context) ? 0.35 : 0.92), width: 2),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.16), blurRadius: 9, offset: const Offset(0, 4))],
        ),
        child: child,
      );
}

/// The season that is coming, in a large card of the same build as the adhkar: the days left in
/// its round face with the crescent behind, today's Hijri date, and the occasion after it.
class _SeasonDoor extends StatelessWidget {
  const _SeasonDoor();
  static const tone = Color(0xFF8C3B6A);

  @override
  Widget build(BuildContext context) {
    final shift = AppSettings.I.numOf('hijriShift', 0);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final all = hijriOccasions(today, shift);
    final first = all.isEmpty ? null : all.first;
    final next = all.length > 1 ? all[1] : null;
    final name = first == null ? tr('التقويم الهجري') : (first.$1 == 'أول رمضان' ? 'رمضان' : first.$1);
    final n = first?.$2 ?? 0;
    final unit = n == 1 ? 'يوم' : (n == 2 ? 'يومان' : (n <= 10 ? 'أيام' : 'يومًا'));
    return _Door(
      title: name,
      line: first == null ? hijriText(today, shift) : (n == 0 ? tr('اليوم') : 'بقي ${ar(n)} $unit'),
      note: '',
      art: 0,
      tone: tone,
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const HijriScreen())),
      artChild: SizedBox(
        width: 112,
        height: 72,
        child: Stack(clipBehavior: Clip.none, children: [
          const PositionedDirectional(
            start: 58,
            top: 0,
            child: _Face(size: 44, color: Color(0xFFB8862F), child: Icon(Sf.nightlight_round, color: Colors.white, size: 22)),
          ),
          PositionedDirectional(
            start: 18,
            top: 12,
            child: _Face(
              size: 58,
              color: tone,
              child: n == 0
                  ? const Icon(Sf.celebration_rounded, color: Colors.white, size: 26)
                  : FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Text(ar(n), style: const TextStyle(color: Colors.white, fontSize: 23, fontWeight: FontWeight.w800, height: 1.1)),
                      ),
                    ),
            ),
          ),
        ]),
      ),
      foot: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Text('${hijriText(today, shift)} هـ',
            maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: softInk(context), fontWeight: FontWeight.w700, height: 1.5)),
        if (next != null)
          Text('ثم ${next.$1} ${daysAway(next.$2)}',
              maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: softInk(context), height: 1.5)),
      ]),
    );
  }
}

/// The khatma in a large card of the same build: its living ring with the wirds done, the wird
/// to read now, how much is left today, and one press that starts reading it.
class _KhatmaDoor extends StatelessWidget {
  const _KhatmaDoor();
  static const tone = Color(0xFF2F6C8A);

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: UserStore.I, builder: (context, _) => _card(context));

  Widget _card(BuildContext context) {
    final st = UserStore.I;
    final dark = isDark(context);
    final ink = dark ? Color.lerp(tone, Colors.white, 0.5)! : tone;
    final has = st.hasKhatma;
    final n = st.khatmaDays;
    final next = has ? st.khatmaNext : 0;
    final late = has ? st.khatmaLate : 0;
    final done = st.khatmaDone.length;
    void open() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const KhatmaScreen()));
    String line;
    if (!has) {
      line = tr('ابدأ ختمة');
    } else if (next == 0) {
      line = tr('أتممت الختمة');
    } else if (late > 0) {
      line = late == 1 ? 'متأخر يومًا' : (late == 2 ? 'متأخر يومين' : 'متأخر ${ar(late)} أيام');
    } else {
      line = 'الورد ${ar(next)} من ${ar(n)}';
    }
    // what is left of today's wird, by the page he reached
    var leftPages = 0;
    if (has && next > 0) {
      final a = st.khatmaFrom(next), b = st.khatmaTo(next);
      final lp = st.lastPage;
      leftPages = lp >= a && lp < b ? b - lp : b - a + 1;
    }
    final soft = softInk(context);
    Widget foot;
    if (has && next > 0) {
      foot = Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        Flexible(
          child: Text('بقي ${ar(leftPages)} ص', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: soft, fontWeight: FontWeight.w700)),
        ),
        const SizedBox(width: 8),
        Pulse(
          low: 0.92,
          child: Material(
            color: ink.withValues(alpha: 0.14),
            shape: const StadiumBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () {
                // the wird begins walking by itself as the mushaf opens on it
                WirdRun.I.start();
                MushafScreen.open(context, st.khatmaFrom(next));
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Sf.play_arrow_rounded, size: 18, color: ink),
                  const SizedBox(width: 2),
                  Text(done == 0 ? tr('ابدأ') : tr('استئناف'), style: TextStyle(fontWeight: FontWeight.w800, color: ink, fontSize: 12.5)),
                ]),
              ),
            ),
          ),
        ),
      ]);
    } else {
      foot = Center(
        child: Text(has ? tr('تقبّل الله منك • ابدأ ختمة جديدة') : tr('يقسم التطبيق المصحف على أيامك'),
            textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: soft, height: 1.5)),
      );
    }
    return _Door(
      title: has && st.khatmaName.isNotEmpty && st.khatmaName.length <= 12 ? st.khatmaName : tr('الختمة'),
      line: line,
      lineColor: late > 0 ? const Color(0xFFB3463F) : null,
      note: '',
      art: 0,
      tone: tone,
      onTap: open,
      artChild: SizedBox(
        width: 112,
        height: 72,
        child: Center(
          child: ProgressRing(
            value: has && n > 0 ? done / n : 0,
            size: 68,
            stroke: 7,
            color: ink,
            child: has
                ? FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Text('${ar(done)}/${ar(n)}', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: ink)),
                    ),
                  )
                : Icon(Sf.menu_book_rounded, color: ink, size: 26),
          ),
        ),
      ),
      foot: foot,
    );
  }
}
