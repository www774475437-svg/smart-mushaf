import 'dart:math' as math;

import 'package:flutter/material.dart' hide Icon, MaterialPageRoute;
import 'package:flutter/services.dart';

import '../data/quran.dart';
import '../data/surah_names.dart';
import '../services/hifz_store.dart';
import '../services/majlis_cloud.dart';
import '../services/majlis_store.dart';
import 'majlis.dart' show MajlisScreen;
import '../services/mistake_clips.dart';
import '../services/notify.dart';
import '../services/offline_asr.dart';
import '../services/prayer_ctl.dart';
import '../services/promo.dart' show PromoStore;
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
import 'voice_kit.dart';

const _rose = Color(0xFFFF2D55), _blue = Color(0xFF007AFF), _green = Color(0xFF2E9E5B), _amber = Color(0xFFFF9500);
const _violet = Color(0xFF5856D6), _teal = Color(0xFF1F8FA6), _brown = Color(0xFF8A5E24), _red = Color(0xFFD0483F);

String _pagesCount(int n) => countAr(n, 'صفحة', 'صفحتان', 'صفحات', 'صفحة', fem: true);

void _push(BuildContext c, Widget w) => Navigator.of(c).push(MaterialPageRoute(builder: (_) => w));

/// The section of memorizing, one of the main sections in the bar. It has four pages of its own, chosen from the
/// section's bar at the bottom (asked 2027-01-01): «اليوم» what is his today, «تسميع» every way of reciting, «اختبار»
/// the tests, «أخطائي» what he missed and how he masters it. Every door that was on the one long page is on one of
/// the four, as a large card in its own colour; every door that was elsewhere in the app stays where it was as well.
class HifzScreen extends StatefulWidget {
  final ValueChanged<int> onTab;
  const HifzScreen({super.key, required this.onTab});
  @override
  State<HifzScreen> createState() => _HifzScreenState();
}

class _HifzScreenState extends State<HifzScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _fade = AnimationController(vsync: this, duration: const Duration(milliseconds: 190), value: 1);

  void _onTab() {
    if (!mounted) return;
    setState(() {});
    _fade.forward(from: 0.35);
  }

  /// «أخطائي»: which kind of mistake is shown, 0 for all of them.
  int _slipKind = 0;

  bool _majlisSeen = false;

  @override
  void initState() {
    super.initState();
    hifzTab.addListener(_onTab);
    MistakeClips.I.load();
  }

  @override
  void dispose() {
    hifzTab.removeListener(_onTab);
    _fade.dispose();
    super.dispose();
  }

  List<(IconData, String, VoidCallback)> _acts(BuildContext context) => [
        (Sf.search_rounded, tr('البحث'), () => _push(context, const SearchScreen())),
        bellAct(context),
        (Sf.settings_outlined, tr('الإعدادات'), () => widget.onTab(kTabSettings)),
      ];

  Widget _page(BuildContext context, String title, List<Widget> children) => HeadedList(
        padding: EdgeInsets.only(bottom: barRoom(context)),
        head: BigHead(title, actions: _acts(context)),
        children: children,
      );

  /// The doors of a page, one wide card under another (he asked for no square cards, 2027-01-01).
  static Widget _grid(List<Widget> tiles) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 2),
        child: Column(children: [
          for (final t in tiles) Padding(padding: const EdgeInsets.only(bottom: 10), child: t),
        ]),
      );

  // ---------------------------------------------------------------- تسميع
  /// The first page of the section (asked 2027-01-01: «اليوم» made one with «تسميع», which is the first seen, and
  /// nothing said twice): reciting and the day's share first, the ways of reciting and of memorizing as small marks
  /// side by side, his progress, and «المزيد» for what is opened seldom. «اختبار اليوم» is on «اختبار» alone.
  Widget _recite(BuildContext context) {
    final h = HifzStore.I, st = UserStore.I;
    final pool = h.pool();
    final lp = st.lastPage.clamp(1, 604);
    return _page(context, kHifzName, [
      const MaxOffer(),
      if (!h.asked) const _FirstAsk(),
      // «من أي مكان» first, as one thin line (asked 2027-01-01: raised to the top, slimmer and smaller, and plain about
      // what it is)
      if (OfflineAsr.supported)
        _Slim(
          icon: Sf.my_location_rounded,
          tone: _teal,
          title: 'من أي مكان',
          line: tr('اقرأ من أي موضع، فنعرفه ونتابعك'),
          onTap: () => _push(context, const VoiceFindScreen(toTasmee: true)),
        ),
      _ReciteCard(page: lp),
      // what is reviewed today, under the circle whose ring counts it
      if (pool.isNotEmpty) const _TodayCard() else if (h.asked) const _NoPool(),
      _grid([
        _Tile(
          icon: Sf.flag_rounded,
          tone: _blue,
          art: 'plan',
          title: 'خطة الحفظ اليومية',
          line: tr(st.hasPlan ? (st.planDoneToday ? 'أتممت ورد الحفظ اليوم' : 'ورد اليوم ينتظرك') : 'مقدار كل يوم، وتذكير في وقته'),
          onTap: () => _push(context, const HifzPlanScreen()),
        ),
      ]),
      // the other ways, small marks side by side
      _Marks([
        (Sf.spatial_audio_off_rounded, const Color(0xFFAF52DE), 'سورة أو جزء', () => showTasmeeRangeSheet(context)),
        (Sf.shuffle_rounded, _amber, 'عشوائي من حفظي', () => _ReciteCard.random(context)),
        (Sf.link_rounded, _violet, 'ربط الصفحات', () => _push(context, const PageLinkScreen())),
        (Sf.manage_search_rounded, _blue, 'ابحث بصوتك', () => _push(context, const VoiceFindScreen())),
        (Sf.school_rounded, _green, 'طريقة الحفظ', () => _push(context, const HifzMethodScreen())),
        (Sf.grid_view_rounded, _teal, 'خريطة الحفظ', () => _push(context, const HifzMapScreen())),
      ]),
      // how far he has come: the week and its numbers, then his reciting, memorizing and mistakes card by card
      const SectionTitle('تقدّمي'),
      const _Progress(),
      const SammeCards(),
      // what is opened seldom
      const SectionTitle('المزيد'),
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
      ]),
    ]);
  }

  // ---------------------------------------------------------------- اختبار
  /// The tests (asked 2027-01-01: every card tells what is inside it and is steered from outside, «حتى يستطيع أن يتحكم
  /// من دون أن يدخل»): the day's test with the results of the week on it, one card that sets what all the tests ask
  /// of and how many questions, and under each test a word of what it is, or its own choices that begin it at once.
  Widget _tests(BuildContext context) {
    final s = AppSettings.I, h = HifzStore.I;
    final test = h.testToday;
    final scope = s.quizScope < 0 ? (h.known().length >= 8 ? 0 : 1) : s.quizScope;
    final juz = s.quizJuz, count = s.quizCount;
    final of = scope == 0 ? tr('من محفوظك') : (scope == 1 ? '${tr('الجزء')} ${ar(juz)}' : tr('القرآن كله'));
    final many = count == 0 ? tr('بلا حدّ للأسئلة') : countAr(count, 'سؤال', 'سؤالان', 'أسئلة', 'سؤالًا');
    QuizScreen quiz(int kind, {int? type}) => QuizScreen(kind: kind, limit: count, scope: scope, juz: juz, type: type);
    Widget facts(List<(IconData?, String)> l) => Wrap(spacing: 6, runSpacing: 6, children: [for (final f in l) _Fact(f.$2, icon: f.$1)]);
    Widget line(List<Widget> l) => SizedBox(
          height: 34,
          child: ListView.separated(scrollDirection: Axis.horizontal, itemCount: l.length, separatorBuilder: (_, __) => const SizedBox(width: 7), itemBuilder: (_, i) => l[i]),
        );
    return _page(context, 'اختبار', [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
        child: SoftCard(
          tint: _green,
          radius: 26,
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              TintSquare(test == null ? Sf.today_rounded : Sf.check_circle_rounded, _green, size: 50, full: true),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr('اختبار اليوم'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, height: 1.5)),
                  Text(test == null ? tr('10 أسئلة من حفظك') : '${tr('نتيجتك')} ${ar(test[0])} ${tr('من أصل')} ${ar(test[1])}',
                      style: TextStyle(fontSize: 13, color: softInk(context), height: 1.6, fontWeight: FontWeight.w700)),
                ]),
              ),
            ]),
            const SizedBox(height: 12),
            const _TestWeek(),
            const SizedBox(height: 12),
            SoftButton(
              label: tr(test == null ? 'ابدأ الاختبار' : 'أعد الاختبار'),
              icon: Sf.play_arrow_rounded,
              height: 50,
              onTap: () => _push(context, const QuizScreen(kind: 2, limit: 10, daily: true)),
            ),
          ]),
        ),
      ),
      _QuizSetup(scope: scope, juz: juz, count: count),
      // the look-alike ayahs, a part of their own: read side by side, then tested
      const SectionTitle('المتشابهات'),
      _grid([
        _Tile(
          icon: Sf.compare_arrows_rounded,
          tone: _amber,
          art: 'alike',
          title: 'تصفّح المتشابهات',
          line: tr('آيتان متشابهتان معًا، والفرق بينهما بلون'),
          onTap: () => _push(context, const AlikeScreen()),
          foot: facts([(Sf.menu_book_rounded, tr('للقراءة، بلا أسئلة'))]),
        ),
        _Tile(
          icon: kLookAlike.icon,
          tone: kLookAlike.tone,
          art: 'alikeq',
          title: 'اختبار المتشابهات',
          line: tr('الآيات التي يشتبه بعضها ببعض، مع بيان الفرق'),
          onTap: () => _push(context, quiz(1)),
          foot: facts([(null, of), (null, many), (null, tr('4 خيارات'))]),
        ),
      ]),
      const SectionTitle('اختبارات الحفظ'),
      _grid([
        if (OfflineAsr.supported)
          _Tile(
            icon: Sf.record_voice_over_rounded,
            tone: _rose,
            art: 'voiceq',
            title: 'أكمل بصوتك',
            line: tr('يظهر أول الآية، وتكملها بصوتك من حفظك'),
            onTap: () => _push(context, const VoiceQuizScreen()),
            foot: facts([(Sf.mic_rounded, tr('بصوتك')), (null, tr('بلا إنترنت'))]),
          ),
        _Tile(
          icon: kLookHifz.icon,
          tone: kLookHifz.tone,
          art: 'hifzq',
          title: 'اختبار الحفظ',
          line: '${tr('ثمانية أنواع من الأسئلة. اختر نوعًا لتبدأ به')} • $of',
          onTap: () => _push(context, quiz(2)),
          // its kinds, each beginning the test in that kind at once
          foot: line([for (var t = 0; t < kQuizTypes.length; t++) _Go(tr(kQuizTypes[t]), kLookHifz.tone, () => _push(context, quiz(2, type: t)))]),
        ),
        _Tile(
          icon: kLookComplete.icon,
          tone: kLookComplete.tone,
          art: 'complete',
          title: 'أكمل الآية',
          line: tr('اختر تكملة الآية أو الآية التي بعدها'),
          onTap: () => _push(context, quiz(0)),
          foot: facts([(null, of), (null, many), (null, tr('4 خيارات'))]),
        ),
        _Tile(
          icon: kLookFirst.icon,
          tone: kLookFirst.tone,
          art: 'first',
          title: 'أول الآية',
          line: tr('يظهر أول الآية وتكملها في نفسك ثم تكشفها'),
          onTap: () => _push(context, const FirstWordsScreen()),
          foot: facts([(null, tr('بلا خيارات')), (null, tr('تحكم على نفسك'))]),
        ),
        _Tile(
          icon: Sf.fact_check_rounded,
          tone: _brown,
          art: 'juz',
          title: 'اختبار الجزء',
          line: tr('خمسة مواضع متفرقة من جزء، كأنك أمام لجنة. اختر الجزء'),
          onTap: () => _push(context, JuzExamScreen(juz: scope == 1 ? juz : null)),
          // the thirty, each beginning the examination in that juz at once
          foot: line([for (var j = 30; j >= 1; j--) _Go(ar(j), _brown, () => _push(context, JuzExamScreen(juz: j)), wide: false)]),
        ),
      ]),
    ]);
  }

  // ---------------------------------------------------------------- أخطائي
  /// What he missed (asked 2027-01-01: told and steered from outside, «وراجع بصوتك تكون خارج كذلك»): how many wait and
  /// of which kinds, each kind a press that shows its places alone; the round microphone that goes over them by his
  /// voice; and each place with its words, how near it is to leaving, his own voice at it, and what is done with it.
  Widget _mistakes(BuildContext context) {
    final st = UserStore.I, q = QuranData.I;
    final all = [for (final m in st.mistakes) if (m.g >= 0 && m.g < q.ayahs.length) m];
    final wrong = all.length;
    if (_slipKind != 0 && !all.any((m) => m.kinds & _slipKind != 0)) _slipKind = 0;
    final shown = [for (final m in all) if (_slipKind == 0 || m.kinds & _slipKind != 0) m]..sort((a, b) => b.time.compareTo(a.time));
    final soft = softInk(context);
    final kinds = [for (final k in kMistakeKinds) (k, all.where((m) => m.kinds & k.$1 != 0).length)].where((e) => e.$2 > 0).toList();
    final sum = kinds.fold<int>(0, (a, e) => a + e.$2);
    Widget pick(int k, String name, int n, Color c) {
      final on = _slipKind == k;
      final ink = isDark(context) ? Color.lerp(c, Colors.white, 0.35)! : c;
      return Material(
        color: on ? ink : ink.withValues(alpha: isDark(context) ? 0.20 : 0.11),
        borderRadius: BorderRadius.circular(15),
        child: InkWell(
          borderRadius: BorderRadius.circular(15),
          onTap: () {
            HapticFeedback.selectionClick();
            setState(() => _slipKind = k);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
            child: Text('${tr(name)} ${ar(n)}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: on ? (isDark(context) ? Colors.black : Colors.white) : ink)),
          ),
        ),
      );
    }

    return _page(context, 'أخطائي', [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
        child: SoftCard(
          tint: wrong == 0 ? _green : _amber,
          radius: 26,
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              TintSquare(wrong == 0 ? Sf.check_circle_rounded : Sf.cancel_rounded, wrong == 0 ? _green : _amber, size: 50, full: true),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(wrong == 0 ? tr('لا أخطاء محفوظة') : '${countAr(wrong, 'موضع', 'موضعان', 'مواضع', 'موضعًا')} ${tr('تنتظر الإتقان')}',
                      style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, height: 1.5)),
                  Text(tr('كل خطأ يبقى حتى تصيب فيه 3 مرات متتالية، ومعه صوتك'), style: TextStyle(fontSize: 12.5, color: soft, height: 1.6)),
                ]),
              ),
            ]),
            if (wrong > 0 && sum > 0) ...[
              const SizedBox(height: 12),
              // of which kinds they are, as parts of one line
              ClipRRect(
                borderRadius: BorderRadius.circular(5),
                child: SizedBox(
                  height: 9,
                  child: Row(children: [
                    for (var i = 0; i < kinds.length; i++)
                      Expanded(
                        flex: kinds[i].$2,
                        child: Container(margin: EdgeInsetsDirectional.only(end: i == kinds.length - 1 ? 0 : 2), color: Color(kinds[i].$1.$3).withValues(alpha: _slipKind == 0 || _slipKind == kinds[i].$1.$1 ? 1 : 0.28)),
                      ),
                  ]),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(spacing: 7, runSpacing: 7, children: [
                pick(0, 'الكل', wrong, _brown),
                for (final e in kinds) pick(e.$1.$1, e.$1.$2, e.$2, Color(e.$1.$3)),
              ]),
            ],
            const SizedBox(height: 12),
            SoftButton(label: tr('افتح أخطائي'), icon: Sf.cancel_rounded, height: 50, soft: true, onTap: () => _push(context, const MemorizeScreen(tab: 2))),
          ]),
        ),
      ),
      // going over them by his voice, begun from here: the round microphone itself, and the place it begins with
      if (wrong > 0 && OfflineAsr.supported) _SlipVoice([for (final m in shown.take(10)) m.g]),
      if (wrong > 0)
        _grid([
          _Tile(
            icon: Sf.fact_check_rounded,
            tone: _red,
            art: 'wrongq',
            title: 'أسئلة أخطائي',
            line: tr('ما أخطأت فيه يعود أسئلةً حتى تتقنه'),
            onTap: () => _push(context, const QuizScreen(kind: 3)),
            foot: Wrap(spacing: 6, runSpacing: 6, children: [_Fact(tr('4 خيارات')), _Fact(tr('كل جواب صحيح يقرّبه من الحذف'))]),
          ),
        ]),
      if (wrong > 0) ...[
        SectionTitle(_slipKind == 0 ? 'آخر الأخطاء' : kMistakeKinds.firstWhere((k) => k.$1 == _slipKind).$2),
        for (final m in shown.take(5)) _SlipRow(m),
        if (shown.length > 5)
          Center(
            child: TextButton(
              onPressed: () => _push(context, const MemorizeScreen(tab: 2)),
              child: Text('${tr('كل الأخطاء')} (${ar(shown.length)})', style: const TextStyle(fontWeight: FontWeight.w800)),
            ),
          ),
      ],
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListenableBuilder(
          listenable: Listenable.merge([HifzStore.I, UserStore.I, AppSettings.I, MistakeClips.I, majlisVisible, barExtra, hifzOrder]),
          builder: (context, _) {
            // «المقرأة» is the fourth page while it has a place in this bar; a page the developer took out of the bar
            // is not opened from a place kept from before
            final on = hifzShown;
            final i = on.contains(hifzTab.value) ? hifzTab.value : on.first;
            final withMajlis = on.contains(kHifzMajlis);
            // it is made the first time it is opened, and kept after
            if (i == kHifzMajlis) _majlisSeen = true;
            final pages = [
              _recite(context),
              _tests(context),
              _mistakes(context),
              if (withMajlis) _majlisSeen ? MajlisScreen(inSamme: true, acts: _acts(context)) : const SizedBox.shrink(),
            ];
            // only the page shown moves and takes part in the top marks' flight, as among the app's own sections
            return FadeTransition(
              opacity: _fade,
              child: IndexedStack(index: i, children: [
                for (var k = 0; k < pages.length; k++) TickerMode(enabled: k == i, child: HeroMode(enabled: k == i, child: pages[k])),
              ]),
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
    // where the model is brought by obligation before the first recitation, this card has nothing to offer: it is
    // for the phones with little room and for when the obligation is turned off from our site
    final free = OfflineAsr.tight || PromoStore.I.hidden.contains('maxGate');
    final there = MaxOffer.peek == 1 || (OfflineAsr.supported && OfflineAsr.I.maxThere && !_has && free);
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

/// «سمّع حفظك»: going on from the last page in one press. The other ways of beginning are large cards under it.
class _ReciteCard extends StatelessWidget {
  final int page;
  const _ReciteCard({required this.page});

  /// A few ayahs of what he memorizes, chosen by the app (of the last juz while he has told nothing).
  static void random(BuildContext context) {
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
    final q = QuranData.I, h = HifzStore.I;
    // today's share of the review round the microphone (asked 2027-01-01): empty at the start of the day, a part
    // more with every page of it recited, whole with a mark when it is done. The share follows the round he chose
    // (a month: what he memorizes over thirty days), and there is no ring while he has told nothing of what he memorizes
    final all = h.today.length, left = h.left.length, done = all - left;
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
          // the round microphone itself, as on the pages of reciting, so the way in is known at a glance
          Center(
            child: Stack(alignment: Alignment.center, children: [
              if (all > 0) IgnorePointer(child: ProgressRing(value: done / all, size: 114, stroke: 5, color: left == 0 ? _green : _blue, alive: false)),
              MicButton(on: false, size: 84, onTap: () => _push(context, TasmeeScreen(page: page, autoStart: true))),
              if (all > 0 && left == 0)
                PositionedDirectional(
                  end: 8,
                  top: 8,
                  child: IgnorePointer(
                    child: Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: _green, border: Border.all(color: Theme.of(context).colorScheme.surface, width: 2)),
                      child: const Icon(Sf.check_rounded, size: 16, color: Colors.white),
                    ),
                  ),
                ),
            ]),
          ),
          Text('${tr('تابع التسميع')} • ${tr('صفحة')} ${ar(page)} • ${surahName(q.surahOfPage(page))}',
              textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, height: 1.5)),
          Text(tr('المس الدائرة واقرأ'), textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.6)),
          // what the ring counts is named in the card of today's share right under this one
          const SizedBox(height: 4),
        ]),
      ),
    );
  }
}

/// A door of «سمّع»: a slim wide card in its own colour. At its start stands a small picture of the page it leads
/// to (a leaf with its words as short bars, what is hidden grey and what matters in the colour, and under it the
/// round mark of what is done there: the microphone, a question…), so the door is known at a glance for what it is
/// (asked 2027-01-01: no square cards, shapes instead, «حتى يعرف ما هي»). Then its name and a line, and the way in.
/// Small marks side by side, three in a row, each with its name under it: the ways that need no card of their own.
class _Marks extends StatelessWidget {
  final List<(IconData, Color, String, VoidCallback)> items;
  const _Marks(this.items);
  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    Widget one((IconData, Color, String, VoidCallback) m) {
      final tone = dark ? Color.lerp(m.$2, Colors.white, 0.35)! : m.$2;
      return Expanded(
        child: Semantics(
          button: true,
          label: tr(m.$3),
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () {
              HapticFeedback.selectionClick();
              m.$4();
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    color: m.$2.withValues(alpha: dark ? 0.24 : 0.12),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: m.$2.withValues(alpha: dark ? 0.34 : 0.18)),
                  ),
                  alignment: Alignment.center,
                  child: Icon(m.$1, size: 26, color: tone),
                ),
                const SizedBox(height: 7),
                Text(tr(m.$3), maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, height: 1.35)),
              ]),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 2, 12, 6),
      child: Column(children: [
        for (var i = 0; i < items.length; i += 3)
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (var k = i; k < i + 3; k++) k < items.length ? one(items[k]) : const Expanded(child: SizedBox()),
          ]),
      ]),
    );
  }
}

class _Tile extends StatelessWidget {
  final IconData icon;
  final Color tone;
  final String title, line;
  final VoidCallback onTap;

  /// Which small picture stands at its start; with none, the mark alone in its colour.
  final String art;

  /// Under its name, inside the card: a word of what is in it, or its own choices that begin it at once.
  final Widget? foot;
  const _Tile({required this.icon, required this.tone, required this.title, required this.line, required this.onTap, this.art = '', this.foot});
  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    return Semantics(
      button: true,
      child: SoftCard(
        tint: tone,
        radius: 22,
        padding: EdgeInsets.zero,
        onTap: onTap,
        child: Stack(children: [
          PositionedDirectional(
            end: -34,
            top: -40,
            child: IgnorePointer(child: Container(width: 112, height: 112, decoration: BoxDecoration(shape: BoxShape.circle, color: tone.withValues(alpha: dark ? 0.12 : 0.07)))),
          ),
          Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: EdgeInsetsDirectional.fromSTEB(12, 10, 8, foot == null ? 10 : 7),
              child: Row(children: [
                SizedBox(width: 66, child: Center(child: _Mini(art, tone, icon))),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(tr(title), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, height: 1.5)),
                    Text(line, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.55)),
                  ]),
                ),
                const SizedBox(width: 4),
                FwdIcon(color: softInk(context)),
              ]),
            ),
            if (foot != null) Padding(padding: const EdgeInsetsDirectional.fromSTEB(12, 0, 10, 11), child: foot),
          ]),
        ]),
      ),
    );
  }
}

/// The small picture at the start of a door. A leaf: rows of short bars, each a word (1 a word in the colour, 2 a
/// word in red, 0 a word hidden); under the leaf, the round mark of what is done on that page.
class _Mini extends StatelessWidget {
  final String kind;
  final Color tone;
  final IconData icon;
  const _Mini(this.kind, this.tone, this.icon);

  /// For each picture: the rows of its leaf as (width, colour) of every bar, and whether the round mark under it is
  /// the dark round of the microphone (true) or the door's own mark in its colour.
  static const Map<String, (List<List<(double, int)>>, bool)> _leaf = {
    'voiceq': ([[(11, 1), (15, 0), (10, 0)], [(18, 0), (13, 0)]], true),
    'any': ([[(10, 0), (13, 1), (11, 1)], [(15, 1), (10, 0)]], true),
    'range': ([[(8, 1), (26, 0)], [(8, 1), (20, 0)], [(8, 1), (24, 0)]], true),
    'random': ([[(14, 0), (10, 0)], [(9, 1), (17, 1)], [(18, 0), (8, 0)]], false),
    'link': ([[(16, 0), (10, 1)], [(11, 1), (16, 0)]], false),
    'find': ([[(34, 1)], [(20, 0), (12, 0)]], true),
    'alike': ([[(11, 0), (11, 0), (10, 2)], [(11, 0), (11, 0), (10, 1)]], false),
    'alikeq': ([[(11, 0), (11, 0), (10, 2)], [(11, 0), (11, 0), (10, 1)]], false),
    'hifzq': ([[(7, 0), (24, 0)], [(7, 1), (24, 1)], [(7, 0), (24, 0)]], false),
    'complete': ([[(13, 1), (11, 1), (9, 1)], [(16, 0), (12, 0)]], false),
    'first': ([[(12, 1), (14, 0), (9, 0)], [(20, 0), (11, 0)]], false),
    'juz': ([[(6, 1), (6, 0), (6, 1), (6, 0), (6, 1)], [(36, 0)]], true),
    'daily': ([[(7, 1), (24, 0)], [(7, 1), (20, 0)], [(7, 0), (24, 0)]], false),
    'plan': ([[(24, 1), (8, 0)], [(16, 0), (14, 0)]], false),
    'method': ([[(7, 1), (22, 0)], [(7, 1), (16, 0)], [(7, 1), (24, 0)]], false),
    'wrongv': ([[(12, 0), (10, 2), (11, 0)], [(16, 0), (12, 0)]], true),
    'wrongq': ([[(12, 0), (10, 2), (11, 0)], [(14, 2), (14, 0)]], false),
  };

  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    final face = dark ? const Color(0xFF26262A) : Colors.white;
    final grey = (dark ? Colors.white : Colors.black).withValues(alpha: dark ? 0.20 : 0.12);
    final ink = dark ? Color.lerp(tone, Colors.white, 0.25)! : tone;
    Widget round(IconData i, Color c, [double d = 23]) => Container(
          width: d,
          height: d,
          decoration: BoxDecoration(shape: BoxShape.circle, color: c, border: Border.all(color: Colors.white.withValues(alpha: dark ? 0.25 : 0.9), width: 1.4)),
          child: Icon(i, size: d * 0.56, color: Colors.white),
        );
    Widget paper(Widget child) => Container(
          padding: const EdgeInsets.fromLTRB(5, 5, 5, 5),
          decoration: BoxDecoration(
            color: face,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: tone.withValues(alpha: dark ? 0.45 : 0.30)),
            boxShadow: dark ? null : [BoxShadow(color: tone.withValues(alpha: 0.14), blurRadius: 5, offset: const Offset(0, 2))],
          ),
          child: child,
        );
    // the numbers of a reciter's days, as a small chart
    if (kind == 'stats') {
      return paper(Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
        for (final h in const [10.0, 18.0, 13.0, 26.0, 20.0])
          Container(width: 6, height: h, margin: const EdgeInsets.symmetric(horizontal: 1.6), decoration: BoxDecoration(color: h > 17 ? ink : ink.withValues(alpha: 0.45), borderRadius: BorderRadius.circular(2))),
      ]));
    }
    // the pages of the mushaf in the colours of his memorizing
    if (kind == 'map') {
      return paper(Column(mainAxisSize: MainAxisSize.min, children: [
        for (var r = 0; r < 3; r++)
          Row(mainAxisSize: MainAxisSize.min, children: [
            for (var c = 0; c < 5; c++)
              Container(width: 7, height: 7, margin: const EdgeInsets.all(1.3), decoration: BoxDecoration(color: (r * 5 + c) % 4 == 3 ? grey : ink.withValues(alpha: (r * 5 + c) % 3 == 0 ? 1 : 0.5), borderRadius: BorderRadius.circular(2))),
          ]),
      ]));
    }
    final spec = _leaf[kind];
    if (spec == null) return TintSquare(icon, tone, size: 48, full: true);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      paper(Column(mainAxisSize: MainAxisSize.min, children: [
        for (final row in spec.$1)
          Row(mainAxisSize: MainAxisSize.min, children: [
            for (final (w, c) in row)
              Container(
                width: w,
                height: 5,
                margin: const EdgeInsets.symmetric(horizontal: 1.5, vertical: 2),
                decoration: BoxDecoration(color: c == 1 ? ink : (c == 2 ? _red : grey), borderRadius: BorderRadius.circular(3)),
              ),
          ]),
      ])),
      // the mark stands half on the leaf, as the round of the microphone stands under the ayah on its page
      Transform.translate(offset: const Offset(0, -5), child: round(spec.$2 ? Sf.mic_rounded : icon, spec.$2 ? (dark ? const Color(0xFF3A3632) : const Color(0xFF2A2622)) : tone)),
    ]);
  }
}

/// A door as one thin line: its mark, its name, and a word of what it does.
class _Slim extends StatelessWidget {
  final IconData icon;
  final Color tone;
  final String title, line;
  final VoidCallback onTap;
  const _Slim({required this.icon, required this.tone, required this.title, required this.line, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    final ink = dark ? Color.lerp(tone, Colors.white, 0.35)! : tone;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),
      child: Semantics(
        button: true,
        child: SoftCard(
          tint: tone,
          radius: 18,
          padding: const EdgeInsetsDirectional.fromSTEB(9, 7, 8, 7),
          onTap: onTap,
          child: Row(children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(shape: BoxShape.circle, color: tone.withValues(alpha: dark ? 0.26 : 0.13)),
              child: Icon(icon, size: 17, color: ink),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(tr(title), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, height: 1.35)),
                Text(line, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: softInk(context), height: 1.4)),
              ]),
            ),
            const SizedBox(width: 6),
            FwdIcon(color: softInk(context), size: 19),
          ]),
        ),
      ),
    );
  }
}

/// A word under a door about what is inside it: grey and still.
class _Fact extends StatelessWidget {
  final String text;
  final IconData? icon;
  const _Fact(this.text, {this.icon});
  @override
  Widget build(BuildContext context) {
    final soft = softInk(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(color: Theme.of(context).colorScheme.onSurface.withValues(alpha: isDark(context) ? 0.10 : 0.055), borderRadius: BorderRadius.circular(9)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 13, color: soft), const SizedBox(width: 4)],
        Flexible(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: soft, height: 1.4))),
      ]),
    );
  }
}

/// A choice on a door that begins it at once in that choice, without going in first.
class _Go extends StatelessWidget {
  final String text;
  final Color tone;
  final VoidCallback onTap;
  final bool wide;
  const _Go(this.text, this.tone, this.onTap, {this.wide = true});
  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    final ink = dark ? Color.lerp(tone, Colors.white, 0.4)! : tone;
    return Material(
      color: tone.withValues(alpha: dark ? 0.24 : 0.11),
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        borderRadius: BorderRadius.circular(15),
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Container(
          constraints: const BoxConstraints(minWidth: 38),
          alignment: Alignment.center,
          padding: EdgeInsets.symmetric(horizontal: wide ? 12 : 8),
          child: Text(text, maxLines: 1, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: ink)),
        ),
      ),
    );
  }
}

/// The daily test over the last seven days: each day a round with how many he got right (green from eight of ten
/// up), and an empty round for a day without it.
class _TestWeek extends StatelessWidget {
  const _TestWeek();
  @override
  Widget build(BuildContext context) {
    final h = HifzStore.I;
    final today = UserStore.dayNumber();
    final soft = softInk(context);
    final now = DateTime.now();
    final names = AppSettings.I.lang == 'ar' ? const ['ن', 'ث', 'ر', 'خ', 'ج', 'س', 'ح'] : const ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    return Row(children: [
      for (var i = 6; i >= 0; i--)
        Expanded(
          child: Builder(builder: (context) {
            final t = h.tests[today - i];
            final has = t != null && t.length > 1 && t[1] > 0;
            final c = !has ? soft.withValues(alpha: i == 0 ? 0.9 : 0.35) : (t[0] * 10 >= t[1] * 8 ? _green : _amber);
            return Column(children: [
              Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(shape: BoxShape.circle, color: has ? c.withValues(alpha: isDark(context) ? 0.28 : 0.15) : Colors.transparent, border: Border.all(color: c, width: i == 0 ? 1.8 : 1.2)),
                child: has ? Text(ar(t[0]), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: isDark(context) ? Color.lerp(c, Colors.white, 0.4) : Color.lerp(c, Colors.black, 0.2))) : null,
              ),
              const SizedBox(height: 4),
              Text(names[(now.subtract(Duration(days: i)).weekday - 1) % 7], style: TextStyle(fontSize: 11.5, color: soft, fontWeight: i == 0 ? FontWeight.w800 : FontWeight.w600)),
            ]);
          }),
        ),
    ]);
  }
}

/// What all the tests under it ask of and how many questions, set once on the page itself and not inside each test.
class _QuizSetup extends StatelessWidget {
  final int scope, juz, count;
  const _QuizSetup({required this.scope, required this.juz, required this.count});
  @override
  Widget build(BuildContext context) {
    final soft = softInk(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
      child: SoftCard(
        radius: 22,
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const TintSquare(Sf.tune_rounded, _blue, size: 34),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr('إعداد الاختبارات'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, height: 1.4)),
                Text(tr('تختاره هنا مرة، فيسري على الاختبارات تحته'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: soft, height: 1.5)),
              ]),
            ),
          ]),
          const SizedBox(height: 11),
          LensTabs(
            items: [(null, tr('محفوظي')), (null, tr('جزء')), (null, tr('القرآن كله'))],
            selected: scope,
            onChanged: (v) => AppSettings.I.quizScope = v,
          ),
          if (scope == 1)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(children: [
                Expanded(child: Text(tr('الجزء الذي تُختبر فيه'), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700))),
                GlassPick<int>(
                  value: juz,
                  items: [for (var j = 1; j <= 30; j++) (j, '${tr('الجزء')} ${ar(j)}')],
                  onChanged: (v) => AppSettings.I.quizJuz = v,
                ),
              ]),
            ),
          const SizedBox(height: 10),
          // its name over its choices, so a long name in another tongue is never broken beside them
          Text(tr('عدد الأسئلة'), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          const SizedBox(height: 7),
          Pills<int>(values: const [0, 5, 10, 20], selected: count, label: (v) => v == 0 ? tr('بلا حدّ') : ar(v), onChanged: (v) => AppSettings.I.quizCount = v),
        ]),
      ),
    );
  }
}

/// «راجعها بصوتك» on the page of «أخطائي» itself: the round microphone as on the pages of reciting, and the place it
/// begins with; one touch and he is reading it from memory.
class _SlipVoice extends StatelessWidget {
  final List<int> gs;
  const _SlipVoice(this.gs);
  @override
  Widget build(BuildContext context) {
    final q = QuranData.I;
    final soft = softInk(context);
    void go() => _push(context, VoiceQuizScreen(mistakes: gs));
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
      child: SoftCard(
        tint: _rose,
        radius: 24,
        padding: const EdgeInsetsDirectional.fromSTEB(14, 6, 2, 6),
        onTap: go,
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(tr('راجعها بصوتك'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, height: 1.5)),
              Text(tr('تُخفى الآية وتقرؤها من حفظك'), style: TextStyle(fontSize: 12.5, color: soft, height: 1.6)),
              if (gs.isNotEmpty) ...[
                const SizedBox(height: 6),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  _Fact('${tr('تبدأ بـ')} ${q.ayahs[gs.first].ref}', icon: Sf.play_arrow_rounded),
                  _Fact(countAr(gs.length, 'موضع', 'موضعان', 'مواضع', 'موضعًا')),
                ]),
              ],
            ]),
          ),
          MicButton(on: false, size: 62, onTap: go),
        ]),
      ),
    );
  }
}

/// One place he missed, on the page of «أخطائي» itself: where it is and of which kinds, the words, how near it is to
/// leaving (three right in a row), his own voice at it when it was kept, and what is done with it from here.
class _SlipRow extends StatelessWidget {
  final Mistake m;
  const _SlipRow(this.m);
  @override
  Widget build(BuildContext context) {
    final q = QuranData.I;
    final soft = softInk(context);
    final dark = isDark(context);
    Widget act(IconData i, String t, Color c, VoidCallback f) => Expanded(
          child: TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: dark ? Color.lerp(c, Colors.white, 0.35) : c, padding: EdgeInsets.zero, visualDensity: VisualDensity.compact),
            onPressed: f,
            icon: Icon(i, size: 18),
            label: FittedBox(fit: BoxFit.scaleDown, child: Text(tr(t), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13))),
          ),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: SoftCard(
        radius: 20,
        padding: const EdgeInsets.fromLTRB(14, 11, 14, 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text(q.ayahs[m.g].ref, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, height: 1.5))),
            Text(countAr(m.count, 'مرة', 'مرتان', 'مرات', 'مرة', fem: true), style: TextStyle(fontSize: 12, color: soft, fontWeight: FontWeight.w700)),
          ]),
          if (m.kinds != 0)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Wrap(spacing: 6, runSpacing: 4, children: [
                for (final k in kMistakeKinds)
                  if (m.kinds & k.$1 != 0)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(color: Color(k.$3).withValues(alpha: dark ? 0.22 : 0.10), borderRadius: BorderRadius.circular(8)),
                      child: Text(tr(k.$2), style: TextStyle(fontSize: 11.5, color: dark ? Color.lerp(Color(k.$3), Colors.white, 0.4) : Color(k.$3), fontWeight: FontWeight.w700)),
                    ),
              ]),
            ),
          if (m.missing.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              // the words in the mushaf's own letters; the mark between them is not of that font, so it is drawn apart
              child: Text.rich(
                TextSpan(children: [
                  for (var i = 0; i < m.missing.length && i < 5; i++) ...[
                    if (i > 0) TextSpan(text: '  •  ', style: TextStyle(fontSize: 12, color: soft)),
                    TextSpan(text: m.missing[i], style: TextStyle(fontFamily: quranFont(), fontSize: 17, height: 1.7, color: dark ? const Color(0xFFFF8A80) : _red)),
                  ],
                ]),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textDirection: TextDirection.rtl,
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(children: [
              for (var i = 0; i < Mistake.enough; i++)
                Container(
                  width: 26,
                  height: 5,
                  margin: const EdgeInsetsDirectional.only(end: 5),
                  decoration: BoxDecoration(color: i < m.right ? _green : soft.withValues(alpha: 0.28), borderRadius: BorderRadius.circular(3)),
                ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(m.right == 0 ? tr('تُحذف بعد 3 إجابات صحيحة متتالية') : '${tr('أصبت')} ${ar(m.right)} ${tr('من أصل')} ${ar(Mistake.enough)}',
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: soft, fontWeight: FontWeight.w600)),
              ),
            ]),
          ),
          if (MistakeClips.I.has(m.g)) Padding(padding: const EdgeInsets.only(top: 8), child: ClipBar(m.g)),
          const SizedBox(height: 2),
          Row(children: [
            act(Sf.mic_rounded, 'سمّعها', _rose, () => _push(context, OfflineAsr.supported ? VoiceQuizScreen(mistakes: [m.g]) : VoiceTestScreen(fromG: 0, toG: 0, list: [m.g]))),
            act(Sf.volume_up_rounded, 'استمع', _blue, () => hearAyah(context, m.g)),
            act(Sf.check_rounded, 'أتقنتها', _green, () => UserStore.I.removeMistake(m.g)),
          ]),
        ]),
      ),
    );
  }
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

  /// A new order of the bar of «سمّع»: here at once, then for everyone; not written, it goes back.
  Future<void> _order(List<int> l) async {
    if (_busy) return;
    final was = hifzOrder.value;
    setState(() => _busy = true);
    MajlisStore.I.setSamme(l);
    final ok = await MajlisCloud.I.setSamme(hifzOrderText(l));
    if (!mounted) return;
    if (!ok) {
      MajlisStore.I.setSamme(was);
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
                subtitle: Text(tr('وهي خارج شريط التطبيق تبقى صفحةً في شريط «سمّع»، فلا يفقدها أحد.'), style: const TextStyle(fontSize: 12.5, height: 1.6)),
              ),
            ]),
            // the bar of «سمّع»: its places in his order, and what he takes out of it (asked 2027-01-02)
            ValueListenableBuilder<List<int>>(
              valueListenable: hifzOrder,
              builder: (context, order, _) {
                final out = [for (var i = 1; i < kHifzTabs.length; i++) if (!order.contains(i)) i];
                Widget arrow(IconData icon, String tip, VoidCallback? go) => IconButton(
                    tooltip: tip, visualDensity: VisualDensity.compact, onPressed: _busy ? null : go, icon: Icon(icon, size: 22, color: go == null ? soft.withValues(alpha: 0.35) : brownOf(context)));
                return GroupCard(title: tr('شريط «سمّع»'), children: [
                  for (var k = 0; k < order.length; k++)
                    ListTile(
                      leading: Icon(kHifzTabs[order[k]].$1, color: kHifzTabs[order[k]].$3),
                      title: Text(tr(kHifzTabs[order[k]].$2), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
                      subtitle: order[k] == kHifzMajlis && (v.$1 || !kMajlisOn)
                          ? Text(tr(v.$1 ? 'هي الآن في شريط التطبيق، فلا تظهر هنا حتى تخرجها منه.' : 'مخفية الآن عن الجميع من خانة المقرأة.'), style: const TextStyle(fontSize: 12.5, height: 1.6))
                          : null,
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        arrow(Sf.keyboard_arrow_up_rounded, tr('قدّمها'), k == 0 ? null : () => _order([...order]..insert(k - 1, order[k])..removeAt(k + 1))),
                        arrow(Sf.keyboard_arrow_down_rounded, tr('أخّرها'), k == order.length - 1 ? null : () => _order([...order]..insert(k + 2, order[k])..removeAt(k))),
                        if (order[k] != 0) arrow(Sf.visibility_off_outlined, tr('أخفِها من الشريط'), () => _order([...order]..removeAt(k))),
                      ]),
                    ),
                  for (final i in out)
                    ListTile(
                      leading: Icon(kHifzTabs[i].$1, color: soft),
                      title: Text(tr(kHifzTabs[i].$2), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5, color: soft)),
                      subtitle: Text(tr('مخفية من الشريط. لم يُحذف منها شيء.'), style: const TextStyle(fontSize: 12.5, height: 1.6)),
                      trailing: TextButton(onPressed: _busy ? null : () => _order([...order, i]), child: Text(tr('أظهرها'), style: const TextStyle(fontWeight: FontWeight.w800))),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                    child: Text(tr('الترتيب والإخفاء يسريان عند الجميع حين يفتحون التطبيق. «تسميع» لا تُخفى، والمخفية تبقى كما هي وتعود متى أظهرتها.'),
                        style: TextStyle(fontSize: 12.5, height: 1.7, color: soft)),
                  ),
                ]);
              },
            ),
            GroupCard(title: tr('نماذج التسميع'), children: [
              ListenableBuilder(
                listenable: PromoStore.I,
                builder: (context, _) => SwitchListTile(
                  value: !PromoStore.I.hidden.contains('asrPlus'),
                  onChanged: (x) async {
                    final ok = await PromoStore.I.showCard('asrPlus', x);
                    if (!ok && context.mounted) toast(context, tr('تعذّر الحفظ. تأكد من الإنترنت ومن دخولك بحساب المطوّر.'));
                  },
                  title: Text(tr('خانة «بلس»'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
                  subtitle: Text(tr('تظهر بين نماذج الصوت في خيارات التسميع، مكتوبًا عليها: يتوفر قريبًا إن شاء الله.'), style: const TextStyle(fontSize: 12.5, height: 1.6)),
                ),
              ),
              ListenableBuilder(
                listenable: PromoStore.I,
                builder: (context, _) => SwitchListTile(
                  value: !PromoStore.I.hidden.contains('maxGate'),
                  onChanged: (x) async {
                    final ok = await PromoStore.I.showCard('maxGate', x);
                    if (!ok && context.mounted) toast(context, tr('تعذّر الحفظ. تأكد من الإنترنت ومن دخولك بحساب المطوّر.'));
                  },
                  title: Text(tr('صفحة عرض النموذج الأقوى'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
                  subtitle: Text(tr('تظهر عند دخول «سمّع» أو التسميع والإنترنت موجود: «تنزيل الآن» أو «لاحقًا». أطفئها فيبقى العرض بطاقة في أعلى «سمّع» فقط، عند الجميع بلا تحديث.'), style: const TextStyle(fontSize: 12.5, height: 1.6)),
                ),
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
