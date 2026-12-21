import 'dart:math' as math;

import 'package:flutter/material.dart' hide Icon, MaterialPageRoute;
import 'page_route.dart';

import '../services/day_store.dart';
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
// one colour for all three cards, the app's own
const statTones = [Color(0xFF8A5E24), Color(0xFF2F6C8A), Color(0xFF6B4FA0)];

/// The cards of the week on «تصفح»: reading, reciting and the remembrances, each with its seven
/// bars; a swipe moves between them and a press opens the full statistics of that card.
class StatCards extends StatefulWidget {
  const StatCards({super.key});
  @override
  State<StatCards> createState() => _StatCardsState();
}

class _StatCardsState extends State<StatCards> {
  // a good part of the next card shows at the side, so it is plain there is more to swipe to
  final _pc = PageController(viewportFraction: 0.86);
  int _at = 0;

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final soft = softInk(context);
    return Column(children: [
      SizedBox(
        height: 252,
        child: PageView.builder(
          controller: _pc,
          padEnds: false,
          itemCount: 3,
          onPageChanged: (i) => setState(() => _at = i),
          itemBuilder: (context, k) => Padding(
            padding: EdgeInsetsDirectional.fromSTEB(k == 0 ? 16 : 5, 8, k == 2 ? 16 : 5, 6),
            child: _WeekCard(kind: k),
          ),
        ),
      ),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        for (var i = 0; i < 3; i++)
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

class _WeekCard extends StatelessWidget {
  final int kind;
  const _WeekCard({required this.kind});

  @override
  Widget build(BuildContext context) {
    final m = statSeries(kind);
    final tone = isDark(context) ? Color.lerp(statTones[kind], Colors.white, 0.45)! : statTones[kind];
    final soft = softInk(context);
    final now = DateTime.now();
    final days = [for (var i = 6; i >= 0; i--) DateTime(now.year, now.month, now.day - i)];
    final v = [for (final d in days) m[UserStore.dayKey(d)] ?? 0];
    final total = v.fold<int>(0, (a, b) => a + b);
    final top = v.fold<int>(1, (a, b) => b > a ? b : a);
    final avg = total / 7;
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 14, 12),
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => StatsScreen(kind: kind))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          TintSquare(statIcons[kind], statTones[kind], size: 36),
          const SizedBox(width: 10),
          Expanded(child: Text(tr(statTitles[kind]), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
          Text(tr('الإحصائيات'), style: TextStyle(fontSize: 12.5, color: tone, fontWeight: FontWeight.w700)),
          const SizedBox(width: 2),
          FwdIcon(color: tone),
        ]),
        const SizedBox(height: 8),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(ar(total), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, height: 1.2)),
          const SizedBox(width: 6),
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text('${tr(statUnits[kind])} ${tr('في سبعة أيام')}  •  ${tr('المعدل')} ${avg >= 10 ? avg.round() : avg.toStringAsFixed(1)}',
                style: TextStyle(fontSize: 12.5, color: soft, fontWeight: FontWeight.w600)),
          ),
        ]),
        const Spacer(),
        SizedBox(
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
                  Text(tr(_dayNames[days[i].weekday - 1]), style: TextStyle(fontSize: 10.5, color: soft, fontWeight: FontWeight.w600)),
                ]),
              ),
          ]),
        ),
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
  int face = 0; // 0 the numbers, 1 the insights
  int span = 0; // 0 week, 1 month, 2 year

  @override
  void initState() {
    super.initState();
    DayStore.I.load().then((_) {
      if (mounted) setState(() {});
    });
  }

  Widget _seg(List<String> names, int sel, ValueChanged<int> f) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: cs.onSurface.withValues(alpha: 0.07), borderRadius: BorderRadius.circular(24)),
      child: Row(children: [
        for (var i = 0; i < names.length; i++)
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => f(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: i == sel ? cs.surface : Colors.transparent,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: i == sel ? [BoxShadow(color: Colors.black.withValues(alpha: 0.07), blurRadius: 8, offset: const Offset(0, 2))] : null,
                ),
                child: FittedBox(
                    fit: BoxFit.scaleDown, child: Text(tr(names[i]), style: TextStyle(fontWeight: i == sel ? FontWeight.w800 : FontWeight.w600))),
              ),
            ),
          ),
      ]),
    );
  }

  Color get _tone => isDark(context) ? Color.lerp(statTones[kind], Colors.white, 0.45)! : statTones[kind];

  Widget _tile(IconData icon, String value, String label) => Expanded(
        child: SoftCard(
          padding: const EdgeInsets.fromLTRB(10, 14, 10, 12),
          child: Column(children: [
            Icon(icon, color: _tone, size: 24),
            const SizedBox(height: 8),
            FittedBox(child: Text(value, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800))),
            const SizedBox(height: 2),
            Text(tr(label), textAlign: TextAlign.center, maxLines: 2, style: TextStyle(fontSize: 11.5, height: 1.4, color: softInk(context))),
          ]),
        ),
      );

  Widget _insight(IconData icon, String title, String value, String note) => SoftCard(
        padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
        child: Row(children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: _tone.withValues(alpha: 0.13), borderRadius: BorderRadius.circular(14)),
            child: Icon(icon, color: _tone, size: 23),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: TextStyle(fontSize: 12.5, color: softInk(context), fontWeight: FontWeight.w700)),
              Text(value, style: const TextStyle(fontSize: 17.5, fontWeight: FontWeight.w800, height: 1.5)),
              if (note.isNotEmpty) Text(note, style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.5)),
            ]),
          ),
        ]),
      );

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
        Text('${ar(total)} ${tr(statUnits[kind])}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
        Text(
            '${span == 2 ? tr('معدل الشهر') : tr('المعدل اليومي')}: ${avg >= 10 ? avg.round() : avg.toStringAsFixed(1)}'
            '${change == null ? '' : '  •  ${tr('المدة السابقة')}: ${ar(before)}'}',
            style: TextStyle(fontSize: 12.5, color: soft, height: 1.6)),
        const SizedBox(height: 14),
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
                        decoration: BoxDecoration(color: i == v.length - 1 ? tone : tone.withValues(alpha: 0.6), borderRadius: BorderRadius.circular(dense ? 2 : 5)),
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
      ]),
    );
  }

  List<Widget> _numbers(Map<String, int> m) {
    final st = UserStore.I;
    final total = m.values.fold<int>(0, (a, b) => a + b);
    final active = m.values.where((x) => x > 0).length;
    final today = m[UserStore.dayKey(DateTime.now())] ?? 0;
    final avg = active == 0 ? '0' : (total / active).toStringAsFixed(1);
    final rows = <Widget>[];
    Widget row3(List<Widget> t) => Row(children: [t[0], const SizedBox(width: 10), t[1], const SizedBox(width: 10), t[2]]);
    if (kind == 0) {
      rows.add(row3([
        _tile(Sf.menu_book_rounded, '$total', 'صفحات مقروءة'),
        _tile(Sf.local_fire_department_rounded, '${UserStore.runNow(m)}', 'أيام المداومة'),
        _tile(Sf.calendar_month_rounded, '$active', 'أيام نشطة'),
      ]));
      rows.add(const SizedBox(height: 10));
      rows.add(row3([
        _tile(Sf.today_rounded, '$today', 'صفحات اليوم'),
        _tile(Sf.bar_chart_rounded, avg, 'معدل اليوم النشط'),
        _tile(Sf.event_available_rounded, st.hasKhatma ? '${st.khatmaDone.length}/${st.khatmaDays}' : '-', 'أوراد الختمة'),
      ]));
    } else if (kind == 1) {
      final mem = memorizedPages();
      final strong = st.pageStatus.values.where((x) => x == 1).length;
      final now = DateTime.now();
      final n = span == 0 ? 7 : (span == 1 ? 30 : 365);
      var wrong = 0;
      for (var i = 0; i < n && i < 130; i++) {
        wrong += st.statsOf(DateTime(now.year, now.month, now.day - i))[3];
      }
      final cut = now.subtract(Duration(days: n)).millisecondsSinceEpoch;
      final fresh = DayStore.I.hifzDone.where((h) => ((h['at'] as num?)?.toInt() ?? 0) >= cut).length;
      rows.add(row3([
        _tile(Sf.school_rounded, '${mem.length}', 'صفحات محفوظة'),
        _tile(Sf.verified_rounded, '$strong', 'صفحات متقنة'),
        _tile(Sf.bookmark_added_rounded, '${st.memorized.length}', 'سور محفوظة'),
      ]));
      rows.add(const SizedBox(height: 10));
      rows.add(row3([
        _tile(Sf.mic_rounded, '$total', 'صفحات سمّعتها'),
        _tile(Sf.error_outline_rounded, '$wrong', 'كلمات أخطأت فيها'),
        _tile(Sf.add_task_rounded, '$fresh', 'حفظ جديد'),
      ]));
    } else {
      rows.add(row3([
        _tile(Sf.wb_twilight_rounded, '$total', 'مجموع الأذكار'),
        _tile(Sf.local_fire_department_rounded, '${UserStore.runNow(m)}', 'أيام المداومة'),
        _tile(Sf.calendar_month_rounded, '$active', 'أيام نشطة'),
      ]));
      rows.add(const SizedBox(height: 10));
      rows.add(row3([
        _tile(Sf.today_rounded, '$today', 'أذكار اليوم'),
        _tile(Sf.bar_chart_rounded, avg, 'معدل اليوم النشط'),
        _tile(Sf.emoji_events_rounded, '${UserStore.longestRun(m)}', 'أطول مداومة'),
      ]));
    }
    return rows;
  }

  List<Widget> _insights(Map<String, int> m) {
    final soft = softInk(context);
    final now = DateTime.now();
    int of(int back) => m[UserStore.dayKey(DateTime(now.year, now.month, now.day - back))] ?? 0;
    final unit = tr(statUnits[kind]);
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
      _insight(Sf.today_rounded, tr('اليوم'), '${ar(today)} $unit', today == 0 ? tr('لم تبدأ اليوم بعد.') : ''),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(child: _insight(Sf.local_fire_department_rounded, tr('المداومة الحالية'), '${ar(run)} ${tr('يوم')}', '')),
        const SizedBox(width: 10),
        Expanded(child: _insight(Sf.emoji_events_rounded, tr('أطول مداومة'), '${ar(best)} ${tr('يوم')}', '')),
      ]),
      const SizedBox(height: 10),
      _insight(Sf.calendar_month_rounded, 'مجموع ${_monthNames[now.month - 1]}', '${ar(month)} $unit', ''),
      const SizedBox(height: 10),
      _insight(Sf.rule_rounded, tr('الانتظام في آخر 30 يومًا'), '${ar((act30 * 100 / 30).round())}%', '${ar(act30)} ${tr('يومًا نشطًا من 30')}'),
      const SizedBox(height: 10),
      _insight(w1 >= w0 ? Sf.trending_up_rounded : Sf.trending_down_rounded, tr('الاتجاه'), trend,
          'هذا الأسبوع ${ar(w1)} • الأسبوع الماضي ${ar(w0)}'),
      const SizedBox(height: 10),
      _insight(Sf.person_rounded, tr('نمطك'), type, typeNote),
      const SizedBox(height: 10),
      _insight(Sf.event_rounded, tr('أنشط أيامك'), byDay[bestDay] == 0 ? '-' : tr(_dayFull[bestDay]), ''),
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
        _seg(statTitles, kind, (i) => setState(() => kind = i)),
        const SizedBox(height: 10),
        _seg(const ['إحصائيات', 'المزيد من الرؤى'], face, (i) => setState(() => face = i)),
        const SizedBox(height: 14),
        if (face == 0) ...[
          ..._numbers(m),
          const SizedBox(height: 14),
          _seg(const ['أسبوع', 'شهر', 'سنة'], span, (i) => setState(() => span = i)),
          const SizedBox(height: 14),
          _chart(m),
        ] else
          ..._insights(m),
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
