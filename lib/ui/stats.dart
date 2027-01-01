import 'dart:math' as math;

import 'package:flutter/material.dart' hide Icon, MaterialPageRoute;
import 'page_route.dart';

import '../services/day_store.dart';
import '../services/hifz_store.dart';
import '../services/settings.dart';
import '../services/store.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'report.dart';
import 'tasmee_modes.dart' show memorizedPages;

const _dayNames = ['اثنين', 'ثلاثاء', 'أربعاء', 'خميس', 'جمعة', 'سبت', 'أحد'];
const _dayFull = ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
const _monthNames = ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'];

/// The three things the app counts by day: 0 reading (pages), 1 reciting from memory (pages),
/// 2 remembrances (times said).
Map<String, int> statSeries(int kind) {
  final st = UserStore.I;
  if (kind == 0) return st.dayPages;
  if (kind == 2) return st.dayDhikr;
  return {for (final e in st.dayStats.entries) e.key: e.value.length > 2 ? e.value[2] : 0};
}

const statTitles = ['القراءة', 'التسميع', 'الأذكار'];
const statIcons = [Sf.article_rounded, Sf.mic_rounded, Sf.wb_twilight_rounded];
const statUnits = ['صفحة', 'صفحة', 'ذكر'];
// each of the three has its colour: the bars of its chart and its large card carry it
const statTones = [Color(0xFF8A5E24), Color(0xFF2F6C8A), Color(0xFF6B4FA0)];

/// What each colour of a number's card means, the same in the three: the sum, the days kept in a row,
/// the active days, today, the average, the longest run, and those that belong to one section alone.
const kStatSum = Color(0xFF8A5E24), kStatRun = Color(0xFFE08A2E), kStatActive = Color(0xFF3478C6);
const kStatToday = Color(0xFF2E9E6B), kStatAvg = Color(0xFF7A5BC0), kStatBest = Color(0xFFC9A227);
const kStatTeal = Color(0xFF2A9D9D), kStatRed = Color(0xFFC2504A);

const _unitForms = [
  ('صفحة', 'صفحتان', 'صفحات', 'صفحةً', true),
  ('صفحة', 'صفحتان', 'صفحات', 'صفحةً', true),
  ('ذكر', 'ذكران', 'أذكار', 'ذكرًا', false),
];

/// A count of a section's unit as Arabic says it: «صفحة واحدة»، «صفحتان»، «5 صفحات»، «23 صفحةً».
String statCount(int kind, int n) {
  final f = _unitForms[kind];
  return countAr(n, f.$1, f.$2, f.$3, f.$4, fem: f.$5);
}

/// The same count in two parts, the number to be written large and its word small beside it; one and
/// two are words alone («صفحة واحدة»، «صفحتان»).
(String, String) statSplit(int kind, int n) {
  final whole = statCount(kind, n);
  if (AppSettings.I.lang == 'ar' && (n == 1 || n == 2)) return (whole, '');
  final i = whole.indexOf(' ');
  return i < 0 ? (whole, '') : (whole.substring(0, i), whole.substring(i + 1));
}

String daysCount(int n) => countAr(n, 'يوم', 'يومان', 'أيام', 'يومًا');

/// The cards of the week on «تصفح»: reading, reciting and the remembrances, each with its seven
/// bars; a swipe moves between them and a press opens the full statistics of that card.
class StatCards extends StatelessWidget {
  /// The card that stands first: 0 reading (as on «تصفح»), 1 reciting, 2 the remembrances.
  final int first;
  const StatCards({super.key, this.first = 0});
  @override
  Widget build(BuildContext context) => _Swipe(first: first, cards: const [_WeekCard(kind: 0), _WeekCard(kind: 1), _WeekCard(kind: 2)]);
}

/// The cards of the week inside «سمّع» (asked 2027-01-01: his reciting, his memorizing and his mistakes there, and
/// not the reading nor the remembrances, which stay on «تصفح»), to the same measure and with the same swipe.
class SammeCards extends StatefulWidget {
  const SammeCards({super.key});
  @override
  State<SammeCards> createState() => _SammeCardsState();
}

class _SammeCardsState extends State<SammeCards> {
  @override
  void initState() {
    super.initState();
    DayStore.I.load().then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) => const _Swipe(cards: [_WeekCard(kind: 1), _HifzCard(), _SlipCard()]);
}

/// Cards side by side, one at a time with a good part of the next showing, and the marks of where he is under them.
class _Swipe extends StatefulWidget {
  final List<Widget> cards;
  final int first;
  const _Swipe({required this.cards, this.first = 0});
  @override
  State<_Swipe> createState() => _SwipeState();
}

class _SwipeState extends State<_Swipe> {
  // a good part of the next card shows at the side, so it is plain there is more to swipe to
  late final _pc = PageController(viewportFraction: 0.86, initialPage: widget.first);
  late int _at = widget.first;

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final soft = softInk(context);
    final n = widget.cards.length;
    return Column(children: [
      SizedBox(
        height: 252,
        child: PageView.builder(
          controller: _pc,
          padEnds: false,
          itemCount: n,
          onPageChanged: (i) => setState(() => _at = i),
          itemBuilder: (context, k) => Padding(
            padding: EdgeInsetsDirectional.fromSTEB(k == 0 ? 16 : 5, 8, k == n - 1 ? 16 : 5, 6),
            child: widget.cards[k],
          ),
        ),
      ),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        for (var i = 0; i < n; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            margin: const EdgeInsets.symmetric(horizontal: 3),
            width: i == _at ? 18 : 6,
            height: 6,
            decoration: BoxDecoration(color: i == _at ? brownOf(context) : soft.withValues(alpha: 0.35), borderRadius: BorderRadius.circular(3)),
          ),
      ]),
    ]);
  }
}

/// The head of a week's card: its mark, its name, and where a press leads.
Widget _cardHead(BuildContext context, IconData icon, Color color, String title, String more) {
  final tone = isDark(context) ? Color.lerp(color, Colors.white, 0.45)! : color;
  return Row(children: [
    TintSquare(icon, color, size: 36),
    const SizedBox(width: 10),
    Expanded(child: Text(tr(title), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
    Text(tr(more), style: TextStyle(fontSize: 12.5, color: tone, fontWeight: FontWeight.w700)),
    const SizedBox(width: 2),
    FwdIcon(color: tone),
  ]);
}

/// The seven bars of a week, the last one (today) in the full colour, each with its number and the name of its day.
Widget _weekBars(BuildContext context, List<int> v, List<DateTime> days, Color tone) {
  final soft = softInk(context);
  final top = v.fold<int>(1, (a, b) => b > a ? b : a);
  return SizedBox(
    height: 104,
    child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
      for (var i = 0; i < 7; i++)
        Expanded(
          child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
            if (v[i] > 0) FittedBox(child: Text(ar(v[i]), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800))),
            const SizedBox(height: 3),
            Container(
              width: 22,
              height: v[i] == 0 ? 4.0 : 8.0 + 54.0 * v[i] / top,
              decoration: BoxDecoration(
                color: v[i] == 0 ? tone.withValues(alpha: 0.15) : (i == 6 ? tone : tone.withValues(alpha: 0.55)),
                borderRadius: BorderRadius.circular(7),
              ),
            ),
            const SizedBox(height: 5),
            // on a narrow phone the name of the day is made smaller, never broken over two lines
            FittedBox(fit: BoxFit.scaleDown, child: Text(tr(_dayNames[days[i].weekday - 1]), maxLines: 1, style: TextStyle(fontSize: 10.5, color: soft, fontWeight: FontWeight.w600))),
          ]),
        ),
    ]),
  );
}

List<DateTime> _lastSeven() {
  final now = DateTime.now();
  return [for (var i = 6; i >= 0; i--) DateTime(now.year, now.month, now.day - i)];
}

class _WeekCard extends StatelessWidget {
  final int kind;
  const _WeekCard({required this.kind});

  @override
  Widget build(BuildContext context) {
    final m = statSeries(kind);
    final tone = isDark(context) ? Color.lerp(statTones[kind], Colors.white, 0.45)! : statTones[kind];
    final soft = softInk(context);
    final days = _lastSeven();
    final v = [for (final d in days) m[UserStore.dayKey(d)] ?? 0];
    final total = v.fold<int>(0, (a, b) => a + b);
    final avg = total / 7;
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 14, 12),
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => StatsScreen(kind: kind))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _cardHead(context, statIcons[kind], statTones[kind], statTitles[kind], 'الإحصائيات'),
        const SizedBox(height: 8),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(statSplit(kind, total).$1, style: TextStyle(fontSize: statSplit(kind, total).$2.isEmpty ? 21 : 26, fontWeight: FontWeight.w800, height: 1.2)),
          const SizedBox(width: 6),
          Flexible(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text('${statSplit(kind, total).$2} ${tr('في سبعة أيام')}  •  ${tr('المعدل')} ${avg >= 10 ? avg.round() : avg.toStringAsFixed(1)}'.trim(),
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: soft, fontWeight: FontWeight.w600)),
            ),
          ),
        ]),
        const Spacer(),
        _weekBars(context, v, days, tone),
      ]),
    );
  }
}

const _hifzTone = Color(0xFF2E9E5B), _slipTone = Color(0xFFD0483F);

/// «الحفظ» among the cards of «سمّع»: how much of the mushaf he memorizes and how much of it is firm, what was
/// newly memorized this week, and the days of the week on which he reviewed.
class _HifzCard extends StatelessWidget {
  const _HifzCard();
  @override
  Widget build(BuildContext context) {
    final st = UserStore.I, h = HifzStore.I;
    final soft = softInk(context);
    final tone = isDark(context) ? Color.lerp(_hifzTone, Colors.white, 0.35)! : _hifzTone;
    final mem = {...memorizedPages(), ...h.pool()};
    final strong = st.pageStatus.entries.where((e) => e.value == 1 && mem.contains(e.key)).length;
    final cut = DateTime.now().subtract(const Duration(days: 7)).millisecondsSinceEpoch;
    final fresh = DayStore.I.hifzDone.where((x) => ((x['at'] as num?)?.toInt() ?? 0) >= cut).length;
    final today = UserStore.dayNumber();
    final days = _lastSeven();
    final (big, small) = statSplit(1, mem.length);
    Widget fact(String n, String label) => Expanded(
          child: Column(children: [
            Text(n, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, height: 1.3, color: tone)),
            FittedBox(fit: BoxFit.scaleDown, child: Text(tr(label), maxLines: 1, style: TextStyle(fontSize: 11, color: soft, fontWeight: FontWeight.w600))),
          ]),
        );
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 14, 12),
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const StatsScreen(kind: 1))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _cardHead(context, Sf.school_rounded, _hifzTone, 'الحفظ', 'الإحصائيات'),
        const SizedBox(height: 8),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(big, style: TextStyle(fontSize: small.isEmpty ? 21 : 26, fontWeight: FontWeight.w800, height: 1.2)),
          const SizedBox(width: 6),
          Flexible(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text('$small ${tr('من أصل')} ${ar(604)}'.trim(), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: soft, fontWeight: FontWeight.w600)),
            ),
          ),
        ]),
        const SizedBox(height: 8),
        // what he memorizes of the whole mushaf, and inside it what is firm
        ClipRRect(
          borderRadius: BorderRadius.circular(5),
          child: SizedBox(
            width: double.infinity,
            height: 9,
            child: Stack(children: [
              Positioned.fill(child: ColoredBox(color: tone.withValues(alpha: 0.14))),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: FractionallySizedBox(widthFactor: mem.isEmpty ? 0 : (mem.length / 604).clamp(0.02, 1.0), heightFactor: 1, child: ColoredBox(color: tone.withValues(alpha: 0.45), child: const SizedBox.expand())),
              ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: FractionallySizedBox(widthFactor: strong == 0 ? 0 : (strong / 604).clamp(0.015, 1.0), heightFactor: 1, child: ColoredBox(color: tone, child: const SizedBox.expand())),
              ),
            ]),
          ),
        ),
        const Spacer(),
        Row(children: [
          fact(ar(strong), 'صفحات متقنة'),
          fact(ar(st.memorized.length), 'سور محفوظة'),
          fact(ar(fresh), 'حفظ جديد هذا الأسبوع'),
        ]),
        const Spacer(),
        // the days of the week on which something was reviewed
        Row(children: [
          for (var i = 6; i >= 0; i--)
            Expanded(
              child: Column(children: [
                Container(
                  width: 22,
                  height: 22,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: h.days.contains(today - i) ? tone : Colors.transparent,
                    border: Border.all(color: h.days.contains(today - i) ? tone : soft.withValues(alpha: i == 0 ? 0.9 : 0.35), width: i == 0 ? 1.6 : 1.1),
                  ),
                  child: h.days.contains(today - i) ? Icon(Sf.check_rounded, size: 13, color: isDark(context) ? Colors.black : Colors.white) : null,
                ),
                const SizedBox(height: 4),
                FittedBox(fit: BoxFit.scaleDown, child: Text(tr(_dayNames[days[6 - i].weekday - 1]), maxLines: 1, style: TextStyle(fontSize: 10.5, color: soft, fontWeight: FontWeight.w600))),
              ]),
            ),
        ]),
      ]),
    );
  }
}

/// «الأخطاء» among the cards of «سمّع»: the words he missed on each day of the week, and how many places still wait
/// to be mastered; a press goes to «أخطائي».
class _SlipCard extends StatelessWidget {
  const _SlipCard();
  @override
  Widget build(BuildContext context) {
    final st = UserStore.I;
    final soft = softInk(context);
    final tone = isDark(context) ? Color.lerp(_slipTone, Colors.white, 0.35)! : _slipTone;
    final days = _lastSeven();
    final v = [for (final d in days) st.statsOf(d).length > 3 ? st.statsOf(d)[3] : 0];
    final total = v.fold<int>(0, (a, b) => a + b);
    final wait = st.mistakes.length;
    final whole = countAr(total, 'كلمة', 'كلمتان', 'كلمات', 'كلمةً', fem: true);
    final cut = whole.indexOf(' ');
    final alone = AppSettings.I.lang == 'ar' && (total == 1 || total == 2);
    final big = alone || cut < 0 ? whole : whole.substring(0, cut), small = alone || cut < 0 ? '' : whole.substring(cut + 1);
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 14, 12),
      onTap: () => hifzTab.value = 2,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _cardHead(context, Sf.error_outline_rounded, _slipTone, 'الأخطاء', 'أخطائي'),
        const SizedBox(height: 8),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(big, style: TextStyle(fontSize: small.isEmpty ? 21 : 26, fontWeight: FontWeight.w800, height: 1.2)),
          const SizedBox(width: 6),
          Flexible(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                  '$small ${tr('في سبعة أيام')}  •  ${wait == 0 ? tr('لا مواضع تنتظر') : '${countAr(wait, 'موضع', 'موضعان', 'مواضع', 'موضعًا')} ${tr('تنتظر الإتقان')}'}'.trim(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, color: soft, fontWeight: FontWeight.w600)),
            ),
          ),
        ]),
        const Spacer(),
        _weekBars(context, v, days, tone),
      ]),
    );
  }
}

/// «الإحصائيات»: reading, reciting and the remembrances. Each has its numbers and its chart by
/// week, month or year, and a second face of insights drawn from the same days.
class StatsScreen extends StatefulWidget {
  final int kind;
  const StatsScreen({super.key, this.kind = 0});
  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  late int kind = widget.kind;
  bool more = false; // «المزيد من الرؤى» opened at the end of the page
  int span = 0; // 0 week, 1 month, 2 year

  @override
  void initState() {
    super.initState();
    DayStore.I.load().then((_) {
      if (mounted) setState(() {});
    });
  }

  Widget _seg(List<String> names, int sel, ValueChanged<int> f, {bool small = false}) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: EdgeInsets.all(small ? 3 : 4),
      decoration: BoxDecoration(color: cs.onSurface.withValues(alpha: 0.07), borderRadius: BorderRadius.circular(24)),
      child: Row(children: [
        for (var i = 0; i < names.length; i++)
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => f(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                height: small ? 32 : 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: i == sel ? cs.surface : Colors.transparent,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: i == sel ? [BoxShadow(color: Colors.black.withValues(alpha: 0.07), blurRadius: 8, offset: const Offset(0, 2))] : null,
                ),
                child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(tr(names[i]), style: TextStyle(fontSize: small ? 13 : null, fontWeight: i == sel ? FontWeight.w800 : FontWeight.w600))),
              ),
            ),
          ),
      ]),
    );
  }

  Color get _tone => isDark(context) ? Color.lerp(statTones[kind], Colors.white, 0.45)! : statTones[kind];

  /// One number as a line of the card of numbers (asked 2027-01-01: no square cards): its mark in the colour of
  /// what the number means, its name, under it a thin bar when it is a part of a whole, and the number at the end.
  (IconData, String, String, Color, double?) _tile(IconData icon, String value, String label, Color tone, [double? part]) => (icon, value, label, tone, part);

  Widget _lines(List<(IconData, String, String, Color, double?)> rows) {
    final cs = Theme.of(context).colorScheme;
    final dark = isDark(context);
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(14, 6, 16, 6),
      child: Column(children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) Divider(height: 1, thickness: 1, indent: 46, color: cs.onSurface.withValues(alpha: dark ? 0.10 : 0.07)),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(children: [
              TintSquare(rows[i].$1, rows[i].$4, size: 34),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr(rows[i].$3), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: cs.onSurface.withValues(alpha: 0.86))),
                  if (rows[i].$5 != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: SizedBox(
                          width: double.infinity,
                          height: 5,
                          child: Stack(children: [
                            Positioned.fill(child: ColoredBox(color: rows[i].$4.withValues(alpha: dark ? 0.22 : 0.14))),
                            Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: FractionallySizedBox(widthFactor: rows[i].$5!.clamp(0.0, 1.0), heightFactor: 1, child: ColoredBox(color: rows[i].$4, child: const SizedBox.expand())),
                            ),
                          ]),
                        ),
                      ),
                    ),
                ]),
              ),
              const SizedBox(width: 12),
              Text(rows[i].$2, style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800, height: 1.2, color: dark ? Color.lerp(rows[i].$4, Colors.white, 0.45) : Color.lerp(rows[i].$4, Colors.black, 0.18))),
            ]),
          ),
        ],
      ]),
    );
  }

  Widget _insight(IconData icon, String title, String value, String note, [Color? tone]) => SoftCard(
        padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
        child: Row(children: [
          TintSquare(icon, tone ?? statTones[kind], size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: TextStyle(fontSize: 12.5, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.72), fontWeight: FontWeight.w700)),
              Text(value, style: const TextStyle(fontSize: 17.5, fontWeight: FontWeight.w800, height: 1.5)),
              if (note.isNotEmpty) Text(note, style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.5)),
            ]),
          ),
        ]),
      );

  /// The head of the page: today's number, large, and the days kept in a row beside it.
  Widget _hero(Map<String, int> m) {
    final today = m[UserStore.dayKey(DateTime.now())] ?? 0;
    final run = UserStore.runNow(m);
    final (big, small) = statSplit(kind, today);
    final names = [tr('قرأتَ اليوم'), tr('سمّعتَ اليوم'), tr('ذكرتَ اليوم')];
    final none = [tr('لم تقرأ اليوم بعد، صفحة واحدة تكفي للبدء.'), tr('لم تسمِّع اليوم بعد، ابدأ بصفحة تحفظها.'), tr('لم تبدأ أذكار اليوم بعد.')];
    final cs = Theme.of(context).colorScheme;
    return SoftCard(
      tint: statTones[kind],
      radius: 24,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          TintSquare(statIcons[kind], statTones[kind], size: 38),
          const SizedBox(width: 10),
          Expanded(child: Text(names[kind], style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: cs.onSurface.withValues(alpha: 0.8)))),
          // the days kept in a row, in the colour they have everywhere
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(color: kStatRun.withValues(alpha: isDark(context) ? 0.22 : 0.13), borderRadius: BorderRadius.circular(20)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Sf.local_fire_department_rounded, size: 16, color: kStatRun),
              const SizedBox(width: 4),
              Text(run == 0 ? tr('ابدأ مداومتك') : '${daysCount(run)} ${run == 1 ? '' : tr('متتالية')}'.trim(),
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: isDark(context) ? Color.lerp(kStatRun, Colors.white, 0.3) : Color.lerp(kStatRun, Colors.black, 0.25))),
            ]),
          ),
        ]),
        const SizedBox(height: 10),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(big, style: TextStyle(fontSize: small.isEmpty ? 34 : 50, fontWeight: FontWeight.w800, height: 1.15, color: _tone)),
            if (small.isNotEmpty) ...[
              const SizedBox(width: 8),
              Padding(padding: const EdgeInsets.only(bottom: 9), child: Text(small, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
            ],
          ]),
        ),
        if (today == 0) Text(none[kind], style: TextStyle(fontSize: 13, height: 1.7, color: softInk(context))),
      ]),
    );
  }

  /// The bars of the chosen span with the average as a dashed line, and how the span compares
  /// with the one before it.
  Widget _chart(Map<String, int> m) {
    final tone = _tone, soft = softInk(context);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    int of(DateTime d) => m[UserStore.dayKey(d)] ?? 0;
    late List<int> v;
    late List<String> labels;
    late int before;
    late String range;
    if (span == 2) {
      // twelve months, each the sum of its days
      final months = [for (var i = 11; i >= 0; i--) DateTime(now.year, now.month - i, 1)];
      int sum(DateTime a) {
        var t = 0;
        final n = DateTime(a.year, a.month + 1, 0).day;
        for (var d = 1; d <= n; d++) {
          t += of(DateTime(a.year, a.month, d));
        }
        return t;
      }

      v = [for (final a in months) sum(a)];
      labels = [for (final a in months) '${a.month}'];
      before = [for (var i = 23; i >= 12; i--) sum(DateTime(now.year, now.month - i, 1))].fold<int>(0, (a, b) => a + b);
      range = '${_monthNames[months.first.month - 1]} ${months.first.year} - ${_monthNames[months.last.month - 1]} ${months.last.year}';
    } else {
      final n = span == 0 ? 7 : 30;
      final days = [for (var i = n - 1; i >= 0; i--) DateTime(today.year, today.month, today.day - i)];
      v = [for (final d in days) of(d)];
      labels = span == 0 ? [for (final d in days) tr(_dayNames[d.weekday - 1])] : [for (final d in days) d.day == 1 || d == days.first || d == days.last ? '${d.day}' : ''];
      before = [for (var i = 2 * n - 1; i >= n; i--) of(DateTime(today.year, today.month, today.day - i))].fold<int>(0, (a, b) => a + b);
      range = '${days.first.day} ${_monthNames[days.first.month - 1]} - ${days.last.day} ${_monthNames[days.last.month - 1]}';
    }
    final top = math.max(1, v.fold<int>(0, math.max));
    final total = v.fold<int>(0, (a, b) => a + b);
    final avg = total / v.length;
    final change = before == 0 ? null : ((total - before) * 100 / before).round();
    final dense = v.length > 12;
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(range, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: tone))),
          if (change != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: BoxDecoration(
                  color: (change >= 0 ? const Color(0xFF2E8B63) : const Color(0xFFB3463F)).withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(change >= 0 ? Sf.trending_up_rounded : Sf.trending_down_rounded,
                    size: 15, color: change >= 0 ? const Color(0xFF2E8B63) : const Color(0xFFB3463F)),
                const SizedBox(width: 3),
                Text('${change.abs()}%',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: change >= 0 ? const Color(0xFF2E8B63) : const Color(0xFFB3463F))),
              ]),
            ),
        ]),
        const SizedBox(height: 2),
        Text(statCount(kind, total), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
        if (change != null) Text('${tr('المدة السابقة')}: ${ar(before)}', style: TextStyle(fontSize: 12.5, color: soft, height: 1.6)),
        const SizedBox(height: 10),
        // the span is chosen inside the card it changes
        _seg(const ['أسبوع', 'شهر', 'سنة'], span, (i) => setState(() => span = i), small: true),
        const SizedBox(height: 16),
        if (total == 0)
          // nothing in this span yet: a word that invites, not an empty drawing
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 14, 6, 18),
            child: Column(children: [
              TintSquare(statIcons[kind], statTones[kind], size: 46),
              const SizedBox(height: 12),
              Text(
                  [tr('اقرأ صفحة اليوم، فيبدأ رسمك من هنا.'), tr('سمِّع صفحة واحدة اليوم، وسترى تقدّمك هنا يومًا بعد يوم.'), tr('اقرأ أذكارك اليوم، وسيظهر أثرها هنا.')][kind],
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, height: 1.8)),
              Text(tr('قليل دائم خير من كثير منقطع.'), textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: soft, height: 1.8)),
            ]),
          )
        else ...[
        SizedBox(
          height: 150,
          child: Stack(children: [
            for (var k = 1; k <= 3; k++)
              Positioned(left: 0, right: 0, bottom: 150 * k / 4, child: Container(height: 1, color: soft.withValues(alpha: 0.10))),
            Positioned(
              left: 0,
              right: 0,
              bottom: 128 * avg / top,
              child: Row(children: [
                for (var k = 0; k < 40; k++) Expanded(child: Container(height: 1.5, color: k.isEven ? const Color(0xFFD9903A) : Colors.transparent)),
              ]),
            ),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              for (var i = 0; i < v.length; i++)
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: dense ? 1.5 : (v.length > 7 ? 4 : 7)),
                    child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                      if (!dense && v[i] > 0) FittedBox(child: Text('${v[i]}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800))),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 350),
                        curve: Curves.easeOutCubic,
                        height: math.max(v[i] > 0 ? 4.0 : 0.0, 128 * v[i] / top),
                        // the day (or month) we are in carries the section's colour; the others are lighter
                        decoration: BoxDecoration(
                            color: i == v.length - 1 ? tone : tone.withValues(alpha: 0.32),
                            borderRadius: BorderRadius.vertical(top: Radius.circular(dense ? 3 : 7), bottom: Radius.circular(dense ? 1.5 : 3))),
                      ),
                    ]),
                  ),
                ),
            ]),
          ]),
        ),
        const SizedBox(height: 6),
        Row(children: [
          for (final l in labels) Expanded(child: Text(l, textAlign: TextAlign.center, maxLines: 1, style: TextStyle(fontSize: 10.5, color: soft))),
        ]),
        const SizedBox(height: 10),
        // what the dashed line is
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (var k = 0; k < 3; k++) Container(width: 6, height: 1.8, margin: const EdgeInsets.symmetric(horizontal: 1.5), color: const Color(0xFFD9903A)),
          const SizedBox(width: 7),
          Text('${span == 2 ? tr('معدل الشهر') : tr('المعدل اليومي')}: ${avg >= 10 ? avg.round() : avg.toStringAsFixed(1)}',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: soft)),
        ]),
        ],
      ]),
    );
  }

  List<Widget> _numbers(Map<String, int> m) {
    final st = UserStore.I;
    final total = m.values.fold<int>(0, (a, b) => a + b);
    final active = m.values.where((x) => x > 0).length;
    final today = m[UserStore.dayKey(DateTime.now())] ?? 0;
    final avg = active == 0 ? '0' : (total / active).toStringAsFixed(1);
    final kept = m.isEmpty ? 0 : m.length;
    if (kind == 0) {
      return [
        _lines([
          _tile(Sf.today_rounded, '$today', 'صفحات اليوم', kStatToday),
          _tile(Sf.menu_book_rounded, '$total', 'صفحات مقروءة', kStatSum),
          _tile(Sf.local_fire_department_rounded, '${UserStore.runNow(m)}', 'أيام المداومة', kStatRun),
          _tile(Sf.calendar_month_rounded, '$active', 'أيام نشطة', kStatActive, kept == 0 ? null : active / kept),
          _tile(Sf.bar_chart_rounded, avg, 'معدل اليوم النشط', kStatAvg),
          _tile(Sf.event_available_rounded, st.hasKhatma ? '${st.khatmaDone.length}/${st.khatmaDays}' : '-', 'أوراد الختمة', kStatTeal,
              st.hasKhatma && st.khatmaDays > 0 ? st.khatmaDone.length / st.khatmaDays : null),
        ]),
      ];
    }
    if (kind == 1) {
      // what he told the app he memorizes counts too, as on the card of «سمّع»
      final mem = {...memorizedPages(), ...HifzStore.I.pool()};
      final strong = st.pageStatus.values.where((x) => x == 1).length;
      final now = DateTime.now();
      final n = span == 0 ? 7 : (span == 1 ? 30 : 365);
      var wrong = 0;
      for (var i = 0; i < n && i < 130; i++) {
        wrong += st.statsOf(DateTime(now.year, now.month, now.day - i))[3];
      }
      final cut = now.subtract(Duration(days: n)).millisecondsSinceEpoch;
      final fresh = DayStore.I.hifzDone.where((h) => ((h['at'] as num?)?.toInt() ?? 0) >= cut).length;
      return [
        _lines([
          _tile(Sf.school_rounded, '${mem.length}', 'صفحات محفوظة', kStatActive, mem.length / 604),
          _tile(Sf.verified_rounded, '$strong', 'صفحات متقنة', kStatToday, mem.isEmpty ? null : strong / mem.length),
          _tile(Sf.bookmark_added_rounded, '${st.memorized.length}', 'سور محفوظة', kStatAvg, st.memorized.length / 114),
          _tile(Sf.mic_rounded, '$total', 'صفحات سمّعتها', kStatSum),
          _tile(Sf.error_outline_rounded, '$wrong', 'كلمات أخطأت فيها', kStatRed),
          _tile(Sf.add_task_rounded, '$fresh', 'حفظ جديد', kStatTeal),
        ]),
      ];
    }
    return [
      _lines([
        _tile(Sf.today_rounded, '$today', 'أذكار اليوم', kStatToday),
        _tile(Sf.wb_twilight_rounded, '$total', 'مجموع الأذكار', kStatSum),
        _tile(Sf.local_fire_department_rounded, '${UserStore.runNow(m)}', 'أيام المداومة', kStatRun),
        _tile(Sf.calendar_month_rounded, '$active', 'أيام نشطة', kStatActive, kept == 0 ? null : active / kept),
        _tile(Sf.bar_chart_rounded, avg, 'معدل اليوم النشط', kStatAvg),
        _tile(Sf.emoji_events_rounded, '${UserStore.longestRun(m)}', 'أطول مداومة', kStatBest),
      ]),
    ];
  }

  List<Widget> _insights(Map<String, int> m) {
    final soft = softInk(context);
    final now = DateTime.now();
    int of(int back) => m[UserStore.dayKey(DateTime(now.year, now.month, now.day - back))] ?? 0;
    final today = of(0);
    final run = UserStore.runNow(m), best = UserStore.longestRun(m);
    var month = 0;
    for (var d = 1; d <= now.day; d++) {
      month += m[UserStore.dayKey(DateTime(now.year, now.month, d))] ?? 0;
    }
    final last30 = [for (var i = 0; i < 30; i++) of(i)];
    final act30 = last30.where((x) => x > 0).length;
    final w1 = [for (var i = 0; i < 7; i++) of(i)].fold<int>(0, (a, b) => a + b);
    final w0 = [for (var i = 7; i < 14; i++) of(i)].fold<int>(0, (a, b) => a + b);
    final sum30 = last30.fold<int>(0, (a, b) => a + b);
    final perActive = act30 == 0 ? 0.0 : sum30 / act30;
    // the day of the week he does most on, over what is kept
    final byDay = List<int>.filled(7, 0);
    m.forEach((k, v) {
      final p = k.split('-');
      if (p.length == 3) byDay[DateTime(int.parse(p[0]), int.parse(p[1]), int.parse(p[2])).weekday - 1] += v;
    });
    var bestDay = 0;
    for (var i = 1; i < 7; i++) {
      if (byDay[i] > byDay[bestDay]) bestDay = i;
    }
    final String type, typeNote;
    if (act30 == 0) {
      type = tr('ابدأ اليوم');
      typeNote = tr('لا شيء مسجَّل في آخر ثلاثين يومًا.');
    } else if (act30 >= 24) {
      type = tr('مداوم');
      typeNote = tr('أحب الأعمال إلى الله أدومها وإن قلّ.');
    } else if (act30 >= 12) {
      type = tr('منتظم');
      typeNote = tr('أيامك النشطة أكثر من نصف الشهر تقريبًا.');
    } else if (perActive >= (kind == 2 ? 100 : 15)) {
      type = tr('مكثر في أيام قليلة');
      typeNote = tr('تُنجز كثيرًا في اليوم، والأيام متباعدة.');
    } else {
      type = tr('متقطع');
      typeNote = tr('قليل دائم خير من كثير منقطع.');
    }
    final trend = w0 == 0 ? (w1 > 0 ? tr('بداية جديدة') : tr('لا تغيّر')) : (w1 >= w0 ? 'صاعد ${ar(((w1 - w0) * 100 / w0).round())}%' : 'نازل ${ar(((w0 - w1) * 100 / w0).round())}%');
    return [
      _insight(Sf.today_rounded, tr('اليوم'), statCount(kind, today), today == 0 ? tr('لم تبدأ اليوم بعد.') : '', kStatToday),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(child: _insight(Sf.local_fire_department_rounded, tr('المداومة الحالية'), daysCount(run), '', kStatRun)),
        const SizedBox(width: 10),
        Expanded(child: _insight(Sf.emoji_events_rounded, tr('أطول مداومة'), daysCount(best), '', kStatBest)),
      ]),
      const SizedBox(height: 10),
      _insight(Sf.calendar_month_rounded, 'مجموع ${_monthNames[now.month - 1]}', statCount(kind, month), '', kStatSum),
      const SizedBox(height: 10),
      _insight(Sf.rule_rounded, tr('الانتظام في آخر 30 يومًا'), '${ar((act30 * 100 / 30).round())}%', '${ar(act30)} ${tr('يومًا نشطًا من 30')}', kStatActive),
      const SizedBox(height: 10),
      _insight(w1 >= w0 ? Sf.trending_up_rounded : Sf.trending_down_rounded, tr('الاتجاه'), trend,
          'هذا الأسبوع ${ar(w1)} • الأسبوع الماضي ${ar(w0)}', w1 >= w0 ? kStatToday : kStatRed),
      const SizedBox(height: 10),
      _insight(Sf.person_rounded, tr('نمطك'), type, typeNote, kStatAvg),
      const SizedBox(height: 10),
      _insight(Sf.event_rounded, tr('أنشط أيامك'), byDay[bestDay] == 0 ? '-' : tr(_dayFull[bestDay]), '', kStatTeal),
      const SizedBox(height: 10),
      SoftCard(
        padding: const EdgeInsets.fromLTRB(14, 13, 14, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(tr('آخر 14 يومًا'), style: TextStyle(fontSize: 12.5, color: soft, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          Row(children: [
            for (var i = 13; i >= 0; i--)
              Expanded(
                child: Column(children: [
                  Container(
                    height: 22,
                    margin: const EdgeInsets.symmetric(horizontal: 2.5),
                    decoration: BoxDecoration(color: of(i) > 0 ? _tone : _tone.withValues(alpha: 0.13), borderRadius: BorderRadius.circular(7)),
                  ),
                  const SizedBox(height: 4),
                  Text('${DateTime(now.year, now.month, now.day - i).day}', style: TextStyle(fontSize: 9.5, color: soft)),
                ]),
              ),
          ]),
        ]),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final m = statSeries(kind);
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('الإحصائيات'))),
      body: ListView(padding: EdgeInsets.fromLTRB(16, 8, 16, barRoom(context) + 20), children: [
        // only the three sections stand at the top
        _seg(statTitles, kind, (i) => setState(() => kind = i)),
        const SizedBox(height: 14),
        _hero(m),
        const SizedBox(height: 12),
        _chart(m),
        const SizedBox(height: 12),
        ..._numbers(m),
        const SizedBox(height: 12),
        // «المزيد من الرؤى»: a line at the end that opens what is under it
        SoftCard(
          padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
          onTap: () => setState(() => more = !more),
          child: Row(children: [
            const TintSquare(Sf.auto_graph_rounded, kStatAvg, size: 36),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr('المزيد من الرؤى'), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
                Text(tr('المداومة، والاتجاه، ونمطك، وأنشط أيامك'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: softInk(context))),
              ]),
            ),
            AnimatedRotation(turns: more ? 0.5 : 0, duration: const Duration(milliseconds: 220), child: Icon(Sf.keyboard_arrow_down_rounded, color: softInk(context))),
          ]),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: more ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [const SizedBox(height: 10), ..._insights(m)]) : const SizedBox(width: double.infinity),
        ),
        const SizedBox(height: 16),
        SoftButton(
            label: tr('التقرير الأسبوعي'),
            icon: Sf.summarize_rounded,
            soft: true,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const WeeklyReportScreen()))),
      ]),
    );
  }
}
