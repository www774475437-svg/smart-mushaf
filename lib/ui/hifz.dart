import 'dart:math' as math;

import 'package:flutter/material.dart' hide Icon, MaterialPageRoute;
import 'package:flutter/services.dart';

import '../data/quran.dart';
import '../data/surah_names.dart';
import '../services/hifz_store.dart';
import '../services/majlis_cloud.dart';
import '../services/majlis_store.dart';
import '../services/notify.dart';
import '../services/offline_asr.dart';
import '../services/prayer_ctl.dart';
import '../services/settings.dart';
import '../services/store.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'extras.dart';
import 'hifz_extras.dart';
import 'hifz_method.dart';
import 'hifz_plan.dart';
import 'hifz_voice.dart';
import 'memorize.dart';
import 'more_screen.dart' show HifzMapScreen;
import 'notices.dart';
import 'page_route.dart';
import 'quiz.dart';
import 'search.dart';
import 'stats.dart';
import 'tasmee.dart';
import 'tasmee_modes.dart';

const _rose = Color(0xFFFF2D55), _blue = Color(0xFF007AFF), _green = Color(0xFF2E9E5B), _amber = Color(0xFFFF9500);
const _violet = Color(0xFF5856D6), _teal = Color(0xFF1F8FA6), _brown = Color(0xFF8A5E24), _red = Color(0xFFD0483F);

String _pagesCount(int n) => countAr(n, 'صفحة', 'صفحتان', 'صفحات', 'صفحة', fem: true);

void _push(BuildContext c, Widget w) => Navigator.of(c).push(MaterialPageRoute(builder: (_) => w));

/// The section of memorizing, one of the main sections in the bar: everything a memorizer does each day stands on one
/// page, in the order he does it. What is reviewed today first, then reciting, then testing, then his mistakes, then
/// the new memorizing, then how far he has come. Every door that was elsewhere in the app stays where it was as well.
class HifzScreen extends StatelessWidget {
  final ValueChanged<int> onTab;
  const HifzScreen({super.key, required this.onTab});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListenableBuilder(
          listenable: Listenable.merge([HifzStore.I, UserStore.I, AppSettings.I, majlisVisible, barExtra]),
          builder: (context, _) {
            final h = HifzStore.I;
            final st = UserStore.I;
            final pool = h.pool();
            final wrong = st.mistakes.length;
            final lp = st.lastPage.clamp(1, 604);
            final test = h.testToday;
            return HeadedList(
              padding: EdgeInsets.only(bottom: barRoom(context)),
              head: BigHead(kHifzName, actions: [
                (Sf.search_rounded, tr('البحث'), () => _push(context, const SearchScreen())),
                bellAct(context),
                (Sf.settings_outlined, tr('الإعدادات'), () => onTab(kTabSettings)),
              ]),
              children: [
                const MaxOffer(),
                if (!h.asked) const _FirstAsk(),
                // 1. what is reviewed today
                if (pool.isNotEmpty) const _TodayCard() else if (h.asked) const _NoPool(),
                // 2. reciting
                _ReciteCard(page: lp),
                // 3. the test of the day, and finding an ayah by voice
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                  child: IntrinsicHeight(
                    child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Expanded(
                        child: _Tile(
                          icon: test == null ? Sf.today_rounded : Sf.check_circle_rounded,
                          tone: _green,
                          title: 'اختبار اليوم',
                          line: test == null ? tr('10 أسئلة من حفظك') : '${tr('نتيجتك')} ${ar(test[0])} ${tr('من أصل')} ${ar(test[1])}',
                          onTap: () => _push(context, const QuizScreen(kind: 2, limit: 10, daily: true)),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _Tile(
                          icon: Sf.manage_search_rounded,
                          tone: _teal,
                          title: 'ابحث بصوتك',
                          line: tr('اقرأ آية، فنخبرك أين هي'),
                          // one place for searching: the search page itself, already listening
                          onTap: () => _push(context, OfflineAsr.supported ? const SearchScreen(voice: true) : const VoiceFindScreen()),
                        ),
                      ),
                    ]),
                  ),
                ),
                // 4. his mistakes
                const SectionTitle('أخطائي'),
                ListCard([
                  RowTile(
                    leading: const TintSquare(Sf.rule_rounded, _amber),
                    title: wrong == 0 ? 'لا أخطاء محفوظة' : '${countAr(wrong, 'موضع', 'موضعان', 'مواضع', 'موضعًا')} ${tr('تنتظر الإتقان')}',
                    sub: 'كل خطأ يبقى حتى تصيب فيه 3 مرات متتالية، ومعه صوتك',
                    onTap: () => _push(context, const MemorizeScreen(tab: 2)),
                  ),
                  if (wrong > 0 && OfflineAsr.supported)
                    RowTile(
                      leading: const TintSquare(Sf.mic_rounded, _rose),
                      title: 'راجعها بصوتك',
                      sub: 'تُخفى الآية وتقرؤها من حفظك',
                      onTap: () => _push(context, VoiceQuizScreen(mistakes: [for (final m in st.mistakes.take(10)) m.g])),
                    ),
                  if (wrong > 0)
                    RowTile(
                      leading: const TintSquare(Sf.fact_check_rounded, _red),
                      title: 'أسئلة أخطائي',
                      sub: 'ما أخطأت فيه يعود أسئلةً حتى تتقنه',
                      onTap: () => _push(context, const QuizScreen(kind: 3)),
                    ),
                ]),
                // 5. the tests
                const SectionTitle('الاختبارات'),
                ListCard([
                  if (OfflineAsr.supported)
                    RowTile(
                      leading: const TintSquare(Sf.record_voice_over_rounded, _rose),
                      title: 'أكمل بصوتك',
                      sub: 'يظهر أول الآية، وتكملها بصوتك من حفظك',
                      onTap: () => _push(context, const VoiceQuizScreen()),
                    ),
                  RowTile(
                    leading: TintSquare(kLookHifz.icon, kLookHifz.tone),
                    title: 'اختبار الحفظ',
                    sub: 'ثمانية أنواع: التالية والسابقة والكلمة الناقصة والترتيب وبدايات الصفحات والأجزاء',
                    onTap: () => _push(context, const QuizScreen(kind: 2)),
                  ),
                  RowTile(
                    leading: TintSquare(kLookAlike.icon, kLookAlike.tone),
                    title: 'المتشابهات',
                    sub: 'الآيات التي يشتبه بعضها ببعض، مع بيان الفرق',
                    onTap: () => _push(context, const QuizScreen(kind: 1)),
                  ),
                  RowTile(
                    leading: TintSquare(kLookComplete.icon, kLookComplete.tone),
                    title: 'أكمل الآية',
                    sub: 'اختر تكملة الآية أو الآية التي بعدها',
                    onTap: () => _push(context, const QuizScreen(kind: 0)),
                  ),
                  RowTile(
                    leading: TintSquare(kLookFirst.icon, kLookFirst.tone),
                    title: 'أول الآية',
                    sub: 'يظهر أول الآية وتكملها في نفسك ثم تكشفها',
                    onTap: () => _push(context, const FirstWordsScreen()),
                  ),
                  RowTile(
                    leading: const TintSquare(Sf.fact_check_rounded, _brown),
                    title: 'اختبار الجزء',
                    sub: 'خمسة مواضع متفرقة من جزء، كأنك أمام لجنة',
                    onTap: () => _push(context, const JuzExamScreen()),
                  ),
                ]),
                // 6. the new memorizing
                const SectionTitle('الحفظ الجديد'),
                ListCard([
                  RowTile(
                    leading: const TintSquare(Sf.school_rounded, _green),
                    title: 'طريقة الحفظ',
                    sub: 'قراءة فاستماع فتكرار، ثم يسمّع لك التطبيق',
                    onTap: () => _push(context, const HifzMethodScreen()),
                  ),
                  RowTile(
                    leading: const TintSquare(Sf.flag_rounded, _blue),
                    title: 'خطة الحفظ اليومية',
                    sub: st.hasPlan ? (st.planDoneToday ? 'أتممت ورد الحفظ اليوم' : 'ورد اليوم ينتظرك') : 'مقدار كل يوم، وتذكير في وقته',
                    onTap: () => _push(context, const HifzPlanScreen()),
                  ),
                  RowTile(
                    leading: const TintSquare(Sf.link_rounded, _violet),
                    title: 'ربط الصفحات',
                    sub: 'آخر الصفحة مع أول التي بعدها، حيث يتعثّر الحافظ',
                    onTap: () => _push(context, const PageLinkScreen()),
                  ),
                  RowTile(
                    leading: const TintSquare(Sf.grid_view_rounded, _teal),
                    title: 'خريطة الحفظ',
                    sub: 'صفحات المصحف بألوان حفظك',
                    onTap: () => _push(context, const HifzMapScreen()),
                  ),
                ]),
                // 7. how far he has come
                const SectionTitle('تقدّمي'),
                const _Progress(),
                // «المقرأة» lives here while it is out of the bar
                if (kMajlisOn && !kMajlisInBar) ...[
                  const SizedBox(height: 12),
                  ListCard([
                    RowTile(
                      leading: const TintSquare(Sf.groups_rounded, _brown),
                      title: 'المقرأة',
                      sub: 'اقرأ على شيخ مجاز، ويصحّح لك تلاوتك وحفظك',
                      onTap: () => onTab(kTabMajlis),
                    ),
                  ]),
                ],
                const SectionTitle('إعدادات الحفظ'),
                ListCard([
                  RowTile(
                    leading: const TintSquare(Sf.bookmark_added_rounded, _green),
                    title: 'محفوظي',
                    sub: pool.isEmpty ? 'حدّد الأجزاء والسور التي تحفظها' : '${_pagesCount(pool.length)} ${tr('من أصل')} ${ar(604)}',
                    onTap: () => _push(context, const HifzPickScreen()),
                  ),
                  RowTile(
                    leading: const TintSquare(Sf.event_repeat_rounded, _blue),
                    title: 'دورة المراجعة والتذكير',
                    sub: '${tr('تختم مراجعة حفظك كل')} ${cycleName(h.cycle)} • ${remindName(h.remind)}',
                    onTap: () => _push(context, const HifzReviewScreen()),
                  ),
                  RowTile(
                    leading: const TintSquare(Sf.tune_rounded, _brown),
                    title: 'سمِّع سورة أو جزءًا كاملًا',
                    sub: 'من أول آية إلى آخر آية، صفحةً بعد صفحة',
                    onTap: () => showTasmeeRangeSheet(context),
                  ),
                ]),
              ],
            );
          },
        ),
      ),
    );
  }
}

String cycleName(int d) => switch (d) { 7 => tr('أسبوع'), 14 => tr('أسبوعين'), 30 => tr('شهر'), 60 => tr('شهرين'), _ => daysCountOf(d) };
String daysCountOf(int n) => countAr(n, 'يوم', 'يومين', 'أيام', 'يومًا');

String remindName(int v) {
  if (v < 0) return tr('بلا تذكير');
  if (v >= 2000) return '${tr('تذكير بعد')} ${tr(HifzStore.prayers[(v - 2000).clamp(0, 4)])}';
  final h = v ~/ 60, m = v % 60;
  final half = AppSettings.I.lang == 'ar' ? (h < 12 ? 'ص' : 'م') : (h < 12 ? 'AM' : 'PM');
  return '${tr('تذكير')} ${h % 12 == 0 ? 12 : h % 12}:${m.toString().padLeft(2, '0')} $half';
}

/// The first question, once: what he memorizes. It can be passed over, and answered later from the page's foot.
class _FirstAsk extends StatelessWidget {
  const _FirstAsk();
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        child: SoftCard(
          tint: _green,
          radius: 26,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              const TintSquare(Sf.bookmark_added_rounded, _green, size: 48),
              const SizedBox(width: 12),
              Expanded(child: Text(tr('ماذا تحفظ من القرآن؟'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, height: 1.5))),
            ]),
            const SizedBox(height: 8),
            Text(tr('اختر الأجزاء أو السور التي تحفظها. نرتّب لك منها مراجعة كل يوم، ونختبرك فيها، ونذكّرك بما طال عهدك به.'),
                style: TextStyle(fontSize: 13.5, height: 1.8, color: softInk(context))),
            const SizedBox(height: 12),
            SoftButton(label: tr('اختر محفوظي'), icon: Sf.check_rounded, height: 50, onTap: () => _push(context, const HifzPickScreen())),
            TextButton(onPressed: HifzStore.I.setAsked, child: Text(tr('لاحقًا'), style: TextStyle(color: softInk(context), fontWeight: FontWeight.w700))),
          ]),
        ),
      );
}

/// «الفوري برو متوفر»: shown at the head of «سمّع» every time it is opened, from the day our site lists the stronger
/// model until he brings it or says he keeps the one he has (asked 2027-01-01). «لاحقًا» hides it until the next time.
/// While the model is not on our site nothing is shown at all.
class MaxOffer extends StatefulWidget {
  const MaxOffer({super.key});

  /// For the picture tests: 1 shows the card with no asking.
  static int peek = 0;
  @override
  State<MaxOffer> createState() => _MaxOfferState();
}

class _MaxOfferState extends State<MaxOffer> {
  bool _later = false, _has = true;
  double? _dl;

  @override
  void initState() {
    super.initState();
    OfflineAsr.I.maxTick.addListener(_look);
    OfflineAsr.I.askMax();
    _look();
  }

  @override
  void dispose() {
    OfflineAsr.I.maxTick.removeListener(_look);
    super.dispose();
  }

  Future<void> _look() async {
    final has = await OfflineAsr.I.installed('max');
    if (mounted) setState(() => _has = has);
  }

  Future<void> _get() async {
    if (_dl != null) return;
    setState(() => _dl = 0);
    try {
      await OfflineAsr.I.download('max', (p) {
        if (mounted) setState(() => _dl = p);
      });
      AppSettings.I.tasModel = 'max';
      if (mounted) toast(context, tr('صار التسميع بنموذج «الفوري برو»'));
    } catch (_) {
      if (mounted) toast(context, tr('تعذّر التحميل، تأكد من الإنترنت وأعد المحاولة'));
    }
    if (mounted) setState(() => _dl = null);
    _look();
  }

  @override
  Widget build(BuildContext context) {
    final there = MaxOffer.peek == 1 || (OfflineAsr.supported && OfflineAsr.I.maxThere && !_has);
    final show = there && !_later && AppSettings.I.numOf('maxKeep') == 0;
    if (!show) return const SizedBox.shrink();
    final green = Pills.green(context);
    final mb = MaxOffer.peek == 1 ? 36 : (OfflineAsr.I.maxBytes / 1000000).round();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: SoftCard(
        radius: 24,
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            TintSquare(Sf.offline_bolt_rounded, green, size: 46),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr('نموذج «الفوري برو» متوفر'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, height: 1.5)),
                Text('${tr('أقوى في سماع تلاوتك، ويعمل بلا إنترنت.')} ${ar(mb)} ${tr('م.ب')}', style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.6)),
              ]),
            ),
          ]),
          const SizedBox(height: 12),
          if (_dl != null) ...[
            ClipRRect(borderRadius: BorderRadius.circular(4), child: LinearProgressIndicator(value: _dl, minHeight: 6, color: green, backgroundColor: green.withValues(alpha: 0.15))),
            const SizedBox(height: 8),
            Center(child: Text('${tr('جارٍ التنزيل')} ${ar((_dl! * 100).round())}٪', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: green))),
            const SizedBox(height: 6),
          ] else ...[
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: green, foregroundColor: Colors.white, minimumSize: const Size.fromHeight(46), shape: const StadiumBorder()),
              onPressed: _get,
              child: Text(tr('تنزيل الآن'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
            ),
            Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
              TextButton(onPressed: () => setState(() => _later = true), child: Text(tr('لاحقًا'), style: TextStyle(fontWeight: FontWeight.w800, color: softInk(context)))),
              TextButton(
                onPressed: () {
                  AppSettings.I.setNum('maxKeep', 1);
                  setState(() {});
                  toast(context, tr('تجده متى شئت في خيارات التسميع'));
                },
                child: Text(tr('اعتمد هذا'), style: TextStyle(fontWeight: FontWeight.w800, color: softInk(context))),
              ),
            ]),
          ],
        ]),
      ),
    );
  }
}

class _NoPool extends StatelessWidget {
  const _NoPool();
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        child: SoftCard(
          radius: 24,
          onTap: () => _push(context, const HifzPickScreen()),
          padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
          child: Row(children: [
            const TintSquare(Sf.event_repeat_rounded, _blue, size: 46),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr('مراجعة اليوم'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, height: 1.5)),
                Text(tr('حدّد محفوظك أولًا، فيظهر هنا نصيب كل يوم من المراجعة.'), style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.6)),
              ]),
            ),
            FwdIcon(color: softInk(context)),
          ]),
        ),
      );
}

/// «مراجعة اليوم»: today's share of the round, a line for each run of pages, with the press that recites it.
class _TodayCard extends StatelessWidget {
  const _TodayCard();
  @override
  Widget build(BuildContext context) {
    final h = HifzStore.I;
    final runs = h.runs();
    final all = h.today.length, left = h.left.length, done = all - left;
    final (seen, whole) = h.round;
    final soft = softInk(context);
    final open = [for (final r in runs) if (!r.pages.every(h.doneToday)) r];
    final shown = (open.isEmpty ? runs : open).take(3).toList();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: SoftCard(
        tint: _blue,
        radius: 26,
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => _push(context, const HifzReviewScreen()),
            child: Row(children: [
              ProgressRing(
                value: all == 0 ? 0 : done / all,
                size: 58,
                stroke: 6,
                color: left == 0 ? _green : _blue,
                alive: false,
                child: Text('${ar(done)}/${ar(all)}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr('مراجعة اليوم'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, height: 1.5)),
                  Text(left == 0 ? tr('أتممت مراجعة اليوم، بارك الله فيك') : '${tr('بقي')} ${_pagesCount(left)}',
                      style: TextStyle(fontSize: 13, height: 1.6, fontWeight: FontWeight.w700, color: left == 0 ? _green : soft)),
                ]),
              ),
              FwdIcon(color: soft),
            ]),
          ),
          const SizedBox(height: 10),
          for (final r in shown) RunRow(r),
          if (runs.length > shown.length)
            TextButton(
              onPressed: () => _push(context, const HifzReviewScreen()),
              child: Text('${tr('كل مراجعة اليوم')} (${ar(runs.length)})', style: const TextStyle(fontWeight: FontWeight.w800)),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 2, 4, 4),
            child: Text('${tr('الدورة')} ${cycleName(h.cycle)} • ${tr('راجعت')} ${ar(seen)} ${tr('من أصل')} ${_pagesCount(whole)}',
                style: TextStyle(fontSize: 12, color: soft, height: 1.6)),
          ),
        ]),
      ),
    );
  }
}

/// One run of today's review: an empty ring that fills when it is done (pressed, for what was recited away from the
/// app), the surah and its ayahs, and «سمّع».
class RunRow extends StatelessWidget {
  final ReviewRun r;
  const RunRow(this.r, {super.key});
  @override
  Widget build(BuildContext context) {
    final q = QuranData.I, h = HifzStore.I;
    final a = q.ayahs[r.from], b = q.ayahs[r.to];
    final done = r.pages.every(h.doneToday);
    final whole = r.from == q.surahStart[a.s] && r.to == q.surahEndG(a.s);
    final name = 'سورة ${surahName(a.s)}${whole ? '' : ' ${ar(a.a)}–${ar(b.a)}'}';
    final where = r.pages.length == 1 ? '${tr('صفحة')} ${ar(r.pages.first)}' : '${tr('الصفحات')} ${ar(r.pages.first)}–${ar(r.pages.last)}';
    final soft = softInk(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(children: [
        Tooltip(
          message: tr(done ? 'إلغاء العلامة' : 'راجعتها خارج التطبيق'),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () {
              HapticFeedback.selectionClick();
              h.markAll(r.pages, !done);
            },
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Icon(done ? Sf.check_circle_rounded : Sf.circle_outlined, size: 25, color: done ? _green : soft.withValues(alpha: 0.7)),
            ),
          ),
        ),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, height: 1.5, color: done ? soft : null)),
            Text(where, style: TextStyle(fontSize: 12, color: soft, height: 1.4)),
          ]),
        ),
        const SizedBox(width: 8),
        Pulse(
          low: 0.94,
          child: Material(
            color: (done ? soft : _blue).withValues(alpha: isDark(context) ? 0.22 : 0.12),
            borderRadius: BorderRadius.circular(18),
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () => _push(context, TasmeeScreen(page: a.page, fromG: r.from, toG: r.to, rangeName: 'مراجعة اليوم')),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Sf.mic_rounded, size: 17, color: done ? soft : _blue),
                  const SizedBox(width: 5),
                  Text(tr(done ? 'أعد' : 'سمّع'), style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: done ? soft : _blue)),
                ]),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

/// «سمّع حفظك»: going on from the last page in one press, and under it the three other ways of beginning.
class _ReciteCard extends StatelessWidget {
  final int page;
  const _ReciteCard({required this.page});

  void _random(BuildContext context) {
    final q = QuranData.I;
    final known = HifzStore.I.known().toList();
    final r = math.Random();
    int g;
    if (known.length >= 6) {
      g = known[r.nextInt(known.length)];
    } else {
      final a = q.juzStartG[30];
      g = a + r.nextInt(q.ayahs.length - a);
    }
    final to = math.min(g + 4, q.surahEndG(q.ayahs[g].s));
    _push(context, TasmeeScreen(page: q.ayahs[g].page, fromG: g, toG: to, rangeName: 'تسميع عشوائي', autoStart: true));
  }

  @override
  Widget build(BuildContext context) {
    final q = QuranData.I;
    Widget act(IconData icon, String text, Color tone, VoidCallback f) => Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: f,
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 3),
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
              decoration: BoxDecoration(color: tone.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(14)),
              child: Column(children: [
                Icon(icon, color: tone, size: 22),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(tr(text), maxLines: 1, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: isDark(context) ? Colors.white : const Color(0xFF1C1810))),
                ),
              ]),
            ),
          ),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
      child: SoftCard(
        radius: 26,
        padding: const EdgeInsets.fromLTRB(13, 14, 13, 13),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: Row(children: [
              const TintSquare(Sf.mic_rounded, _rose, size: 46, full: true),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr('سمّع حفظك بصوتك'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, height: 1.5)),
                  Text(tr('بلا إنترنت • تظهر الكلمات وأنت تقرأ، وتُلوَّن أخطاؤك'), maxLines: 2, style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.6)),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 12),
          SoftButton(
            label: '${tr('تابع التسميع')} • ${tr('صفحة')} ${ar(page)} • ${surahName(q.surahOfPage(page))}',
            icon: Sf.mic_rounded,
            height: 52,
            onTap: () => _push(context, TasmeeScreen(page: page, autoStart: true)),
          ),
          const SizedBox(height: 10),
          Row(children: [
            if (OfflineAsr.supported) act(Sf.my_location_rounded, 'من أي مكان', _teal, () => _push(context, const VoiceFindScreen(toTasmee: true))),
            act(Sf.spatial_audio_off_rounded, 'سورة أو جزء', const Color(0xFFAF52DE), () => showTasmeeRangeSheet(context)),
            act(Sf.shuffle_rounded, 'عشوائي من حفظي', _amber, () => _random(context)),
          ]),
        ]),
      ),
    );
  }
}

/// A half-width door: its mark in its colour, its name, and a line under it.
class _Tile extends StatelessWidget {
  final IconData icon;
  final Color tone;
  final String title, line;
  final VoidCallback onTap;
  const _Tile({required this.icon, required this.tone, required this.title, required this.line, required this.onTap});
  @override
  Widget build(BuildContext context) => SoftCard(
        tint: tone,
        radius: 24,
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
        onTap: onTap,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          TintSquare(icon, tone, size: 44),
          const SizedBox(height: 10),
          FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: Text(tr(title), maxLines: 1, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, height: 1.5))),
          const SizedBox(height: 2),
          Text(line, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.6)),
        ]),
      );
}

/// «تقدّمي»: the last seven days, the days in a row, how much of the round is behind him, and the way to the numbers.
class _Progress extends StatelessWidget {
  const _Progress();
  @override
  Widget build(BuildContext context) {
    final h = HifzStore.I;
    final today = UserStore.dayNumber();
    final soft = softInk(context);
    final (seen, whole) = h.round;
    final names = AppSettings.I.lang == 'ar' ? const ['ن', 'ث', 'ر', 'خ', 'ج', 'س', 'ح'] : const ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    final now = DateTime.now();
    Widget num(String n, String label, Color tone) => Expanded(
          child: Column(children: [
            Text(n, style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800, height: 1.3, color: isDark(context) ? Color.lerp(tone, Colors.white, 0.3) : tone)),
            FittedBox(fit: BoxFit.scaleDown, child: Text(tr(label), maxLines: 1, style: TextStyle(fontSize: 11.5, color: soft, fontWeight: FontWeight.w600))),
          ]),
        );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: SoftCard(
        radius: 24,
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
        onTap: () => _push(context, const StatsScreen(kind: 1)),
        child: Column(children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            for (var i = 6; i >= 0; i--)
              Column(children: [
                Container(
                  width: 30,
                  height: 30,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: h.days.contains(today - i) ? _green : Colors.transparent,
                    border: Border.all(color: h.days.contains(today - i) ? _green : soft.withValues(alpha: i == 0 ? 0.9 : 0.35), width: i == 0 ? 1.8 : 1.2),
                  ),
                  child: h.days.contains(today - i) ? const Icon(Sf.check_rounded, size: 17, color: Colors.white) : null,
                ),
                const SizedBox(height: 4),
                Text(names[(now.subtract(Duration(days: i)).weekday - 1) % 7], style: TextStyle(fontSize: 11.5, color: soft, fontWeight: i == 0 ? FontWeight.w800 : FontWeight.w600)),
              ]),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            num(ar(h.streak), 'أيام متتالية', _amber),
            num(whole == 0 ? '—' : '${ar((seen * 100 / whole).round())}%', 'من دورة المراجعة', _blue),
            num(ar(UserStore.I.mistakes.length), 'خطأ ينتظر', _red),
          ]),
          const SizedBox(height: 6),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(tr('إحصائيات التسميع'), style: TextStyle(fontSize: 12.5, color: soft, fontWeight: FontWeight.w700)),
            FwdIcon(color: soft, size: 18),
          ]),
        ]),
      ),
    );
  }
}

/// «محفوظي»: what he memorizes, by juz and its quarters, or by whole surahs.
class HifzPickScreen extends StatefulWidget {
  const HifzPickScreen({super.key});
  @override
  State<HifzPickScreen> createState() => _HifzPickScreenState();
}

class _HifzPickScreenState extends State<HifzPickScreen> {
  late final Set<int> _q = {...HifzStore.I.quarters};
  late final Set<int> _s = {...UserStore.I.memorized};
  int _tab = 0;

  int get _pages {
    final q = QuranData.I;
    final out = <int>{};
    for (final h in _q) {
      final (a, b) = HifzStore.quarterRange(h);
      for (var g = a; g >= 0 && g <= b; g++) {
        out.add(q.ayahs[g].page);
      }
    }
    for (final s in _s) {
      for (var g = q.surahStart[s]; g <= q.surahEndG(s); g++) {
        out.add(q.ayahs[g].page);
      }
    }
    return out.length;
  }

  void _save() {
    HifzStore.I.choose(_q, _s);
    Navigator.of(context).pop();
    toast(context, tr('حُفظ محفوظك، ورُتّبت مراجعة اليوم'));
  }

  Widget _juz(int j) {
    final qs = HifzStore.quartersOfJuz(j);
    final n = qs.where(_q.contains).length;
    final soft = softInk(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: SoftCard(
        radius: 18,
        padding: const EdgeInsetsDirectional.fromSTEB(6, 6, 10, 6),
        child: Row(children: [
          InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => setState(() {
              HapticFeedback.selectionClick();
              n == 8 ? _q.removeAll(qs) : _q.addAll(qs);
            }),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(n == 8 ? Sf.check_circle_rounded : (n > 0 ? Sf.remove_circle_rounded : Sf.circle_outlined), size: 24, color: n > 0 ? _green : soft.withValues(alpha: 0.7)),
                const SizedBox(width: 8),
                SizedBox(width: 62, child: Text('${tr('الجزء')} ${ar(j)}', style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800))),
              ]),
            ),
          ),
          Expanded(
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              for (var i = 0; i < 8; i++)
                Expanded(
                  child: Semantics(
                    button: true,
                    label: '${tr('الربع')} ${ar(i + 1)}',
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => setState(() {
                        HapticFeedback.selectionClick();
                        _q.contains(qs[i]) ? _q.remove(qs[i]) : _q.add(qs[i]);
                      }),
                      child: Container(
                        height: 30,
                        margin: const EdgeInsets.symmetric(horizontal: 1.5, vertical: 6),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _q.contains(qs[i]) ? _green : Colors.transparent,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: _q.contains(qs[i]) ? _green : soft.withValues(alpha: 0.35)),
                        ),
                        child: Text(ar(i + 1), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _q.contains(qs[i]) ? Colors.white : soft)),
                      ),
                    ),
                  ),
                ),
            ]),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final q = QuranData.I;
    final soft = softInk(context);
    final n = _pages;
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('محفوظي'))),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 4, 18, 6),
          child: LensTabs(selected: _tab, onChanged: (i) => setState(() => _tab = i), items: [(null, tr('الأجزاء والأرباع')), (null, tr('السور'))]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 2, 20, 8),
          child: Text(
              tr(_tab == 0 ? 'اضغط اسم الجزء لتختاره كله، أو اختر أرباعًا منه: كل جزء 8 أرباع.' : 'اختر السور التي تحفظها كاملة. ويمكنك الجمع بين الأجزاء والسور.'),
              style: TextStyle(fontSize: 12.5, height: 1.7, color: soft)),
        ),
        Expanded(
          child: _tab == 0
              ? ListView.builder(padding: const EdgeInsets.only(bottom: 12), itemCount: 30, itemBuilder: (_, i) => _juz(i + 1))
              : ListView.builder(
                  padding: const EdgeInsets.only(bottom: 12),
                  itemCount: 114,
                  itemBuilder: (_, i) {
                    final s = i + 1, on = _s.contains(s);
                    return GroupRow(
                      index: i,
                      count: 114,
                      child: InkWell(
                        onTap: () => setState(() {
                          HapticFeedback.selectionClick();
                          on ? _s.remove(s) : _s.add(s);
                        }),
                        child: Padding(
                          padding: const EdgeInsetsDirectional.fromSTEB(14, 11, 16, 11),
                          child: Row(children: [
                            Icon(on ? Sf.check_circle_rounded : Sf.circle_outlined, size: 24, color: on ? _green : soft.withValues(alpha: 0.7)),
                            const SizedBox(width: 12),
                            Expanded(child: Text('${ar(s)}. ${surahName(s)}', style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700))),
                            Text('${ar(q.surahCount[s])} ${tr('آية')}', style: TextStyle(fontSize: 12.5, color: soft)),
                          ]),
                        ),
                      ),
                    );
                  },
                ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
            child: SoftButton(label: n == 0 ? tr('حفظ') : '${tr('حفظ')} • ${_pagesCount(n)}', icon: Sf.check_rounded, onTap: _save),
          ),
        ),
      ]),
    );
  }
}

/// All of today's review, the length of the round, and the reminder.
class HifzReviewScreen extends StatelessWidget {
  const HifzReviewScreen({super.key});

  Future<void> _remind(BuildContext context, int v) async {
    final h = HifzStore.I;
    if (v == -2) {
      final was = h.remind >= 0 && h.remind < 2000 ? TimeOfDay(hour: h.remind ~/ 60, minute: h.remind % 60) : const TimeOfDay(hour: 17, minute: 0);
      final t = await showTimePicker(context: context, initialTime: was);
      if (t == null) return;
      v = t.hour * 60 + t.minute;
    }
    if (v >= 2000 && !PrayerCtl.I.ready) {
      if (context.mounted) toast(context, tr('حدّد موقعك في «أوقات الصلاة» أولًا، ليُعرف وقت كل صلاة'));
      return;
    }
    if (v >= 0) await Notify.ask();
    h.setRemind(v);
  }

  @override
  Widget build(BuildContext context) {
    final soft = softInk(context);
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('مراجعة اليوم'))),
      body: ListenableBuilder(
        listenable: Listenable.merge([HifzStore.I, UserStore.I]),
        builder: (context, _) {
          final h = HifzStore.I;
          final runs = h.runs();
          final pool = h.pool().length;
          final per = pool == 0 ? 0 : (pool / h.cycle).ceil();
          final (seen, whole) = h.round;
          final r = h.remind;
          final sel = r < 0 ? -1 : (r >= 2000 ? r : -2);
          Widget cap(String t) => Padding(
                padding: const EdgeInsets.fromLTRB(24, 18, 24, 8),
                child: Text(tr(t), style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: brownOf(context))),
              );
          return ListView(padding: barPad(context, const EdgeInsets.only(top: 6, bottom: 30)), children: [
            if (pool == 0)
              const _NoPool()
            else ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SoftCard(
                  tint: _blue,
                  radius: 24,
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text('${tr('راجعت')} ${ar(seen)} ${tr('من أصل')} ${_pagesCount(whole)} ${tr('في هذه الدورة')}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, height: 1.6)),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(value: whole == 0 ? 0 : seen / whole, minHeight: 6, color: _blue, backgroundColor: _blue.withValues(alpha: 0.15)),
                    ),
                    const SizedBox(height: 12),
                    if (runs.isEmpty) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(tr('لا مراجعة اليوم.'), style: TextStyle(color: soft))),
                    for (final x in runs) RunRow(x),
                  ]),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 10, 24, 0),
                child: Text(tr('الدائرة الفارغة تمتلئ إذا سمّعت الصفحة هنا، أو اضغطها إن راجعتها في صلاتك أو عند شيخك. يبدأ النصيب بما تخطئ فيه، ثم بما طال عهدك به.'),
                    style: TextStyle(fontSize: 12.5, height: 1.8, color: soft)),
              ),
            ],
            cap('أختم مراجعة حفظي كل'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Pills<int>(values: HifzStore.cycles, selected: h.cycle, label: cycleName, onChanged: h.setCycle),
              ),
            ),
            if (per > 0)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
                child: Text('${tr('نصيب كل يوم')}: ${_pagesCount(per)}', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: soft)),
              ),
            cap('ذكّرني بالمراجعة'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Pills<int>(
                  values: const [-1, 2000, 2001, 2002, 2003, 2004, -2],
                  selected: sel,
                  label: (v) => v == -1 ? tr('بلا تذكير') : (v == -2 ? (sel == -2 ? remindName(r) : tr('وقت أحدده')) : '${tr('بعد صلاة')} ${tr(HifzStore.prayers[v - 2000])}'),
                  onChanged: (v) => _remind(context, v),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
              child: Text(tr('يقول لك التذكير كم صفحة تنتظرك، ولا يأتي في يوم أتممت مراجعته.'), style: TextStyle(fontSize: 12.5, height: 1.7, color: soft)),
            ),
            const SizedBox(height: 14),
            ListCard([
              RowTile(
                leading: const TintSquare(Sf.bookmark_added_rounded, _green),
                title: 'محفوظي',
                sub: pool == 0 ? 'حدّد الأجزاء والسور التي تحفظها' : _pagesCount(pool),
                onTap: () => _push(context, const HifzPickScreen()),
              ),
            ]),
          ]);
        },
      ),
    );
  }
}

/// «أيقونات الشريط», in the developer's box: whether «المقرأة» and «الجوائز» stand in the bar, for every phone. The
/// five others are the app itself and always stand. Hiding takes nothing away: the page stays, with all that is in it.
class BarDevScreen extends StatefulWidget {
  const BarDevScreen({super.key});
  @override
  State<BarDevScreen> createState() => _BarDevScreenState();
}

class _BarDevScreenState extends State<BarDevScreen> {
  bool _busy = false;

  Future<void> _set({bool? majlis, bool? prizes}) async {
    if (_busy) return;
    final was = barExtra.value;
    setState(() => _busy = true);
    MajlisStore.I.setBar(majlis: majlis, prizes: prizes);
    final ok = await MajlisCloud.I.setBar(majlis: majlis, prizes: prizes);
    if (!mounted) return;
    if (!ok) {
      // not written: this phone goes back to what everyone else still sees
      MajlisStore.I.setBar(majlis: was.$1, prizes: was.$2);
      toast(context, tr('تعذّر الحفظ. تأكد من الإنترنت ومن دخولك بحساب المطوّر.'));
    }
    setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final soft = softInk(context);
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('أيقونات الشريط'))),
      body: ValueListenableBuilder<(bool, bool)>(
        valueListenable: barExtra,
        builder: (context, v, _) {
          final names = ['المصحف', 'تصفح', kHifzName, if (v.$1 && kMajlisOn) 'المقرأة', if (v.$2 && kUmrahOn) 'الجوائز', 'استمع', 'المكتبة'];
          return ListView(padding: barPad(context, const EdgeInsets.only(top: 8, bottom: 30)), children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SoftCard(
                radius: 22,
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text('${tr('الشريط الآن')}: ${ar(names.length)} ${tr('أيقونات')}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 10),
                  Row(children: [
                    for (final n in names)
                      Expanded(
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(color: brownOf(context).withValues(alpha: 0.10), borderRadius: BorderRadius.circular(12)),
                          child: FittedBox(fit: BoxFit.scaleDown, child: Text(tr(n), maxLines: 1, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700))),
                        ),
                      ),
                  ]),
                ]),
              ),
            ),
            GroupCard(title: tr('تظهر وتختفي عند الجميع'), children: [
              SwitchListTile(
                value: v.$2,
                onChanged: _busy ? null : (x) => _set(prizes: x),
                title: Text(tr('الجوائز'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
                subtitle: Text(tr('أخفِها بعد انتهاء المسابقة. تبقى النقاط والأسماء، ويصل الفائزون إلى صفحتها من الإشعارات.'), style: const TextStyle(fontSize: 12.5, height: 1.6)),
              ),
              SwitchListTile(
                value: v.$1,
                onChanged: _busy ? null : (x) => _set(majlis: x),
                title: Text(tr('المقرأة'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
                subtitle: Text(tr('وهي مخفية من الشريط تبقى بطاقةً داخل صفحة «سمّع»، فلا يفقدها أحد.'), style: const TextStyle(fontSize: 12.5, height: 1.6)),
              ),
            ]),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
              child: Text(
                  tr('الخمس الباقية أساس التطبيق فلا تُخفى. يتغيّر الشريط عند القرّاء حين يفتحون التطبيق، بلا تحديث جديد، عند من وصلته هذه النسخة. ومع الأيقونتين معًا يصير الشريط 7 أيقونات، فتصغر قليلًا.'),
                  style: TextStyle(fontSize: 12.5, height: 1.8, color: soft)),
            ),
          ]);
        },
      ),
    );
  }
}
