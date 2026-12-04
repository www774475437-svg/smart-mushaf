import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/day_store.dart';
import '../services/settings.dart';
import '../services/store.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'tasmee_modes.dart' show memorizedPages;

/// «الإحصائيات»: what he read, and what he memorized and recited, in white cards of one tone.
class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});
  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  int tab = 0; // 0 reading, 1 memorizing and reciting
  int span = 7; // 7 or 30 days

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
      decoration: BoxDecoration(color: cs.surfaceContainerHighest.withValues(alpha: 0.55), borderRadius: BorderRadius.circular(24)),
      child: Row(children: [
        for (var i = 0; i < names.length; i++)
          Expanded(
            child: GestureDetector(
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
                child: Text(tr(names[i]), style: TextStyle(fontWeight: i == sel ? FontWeight.w800 : FontWeight.w600)),
              ),
            ),
          ),
      ]),
    );
  }

  Widget _tile(IconData icon, String value, String label) => Expanded(
        child: SoftCard(
          padding: const EdgeInsets.fromLTRB(10, 14, 10, 12),
          child: Column(children: [
            Icon(icon, color: brownOf(context), size: 24),
            const SizedBox(height: 8),
            FittedBox(child: Text(value, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800))),
            const SizedBox(height: 2),
            Text(tr(label), textAlign: TextAlign.center, maxLines: 2, style: TextStyle(fontSize: 11.5, height: 1.4, color: softInk(context))),
          ]),
        ),
      );

  /// One bar for each day, the tallest day filling the height; the dashed line is the average.
  Widget _chart(String title, List<DateTime> days, List<int> v, String unit) {
    final brown = brownOf(context), soft = softInk(context);
    final top = math.max(1, v.fold<int>(0, math.max));
    final total = v.fold<int>(0, (a, b) => a + b);
    final avg = total / v.length;
    const names = ['اثنين', 'ثلاثاء', 'أربعاء', 'خميس', 'جمعة', 'سبت', 'أحد'];
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${days.first.day}/${days.first.month} - ${days.last.day}/${days.last.month}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: brown)),
        Text('${tr(title)}: ${avg >= 10 ? avg.round() : avg.toStringAsFixed(1)} $unit', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
        const SizedBox(height: 14),
        SizedBox(
          height: 150,
          child: LayoutBuilder(builder: (context, c) {
            return Stack(children: [
              for (var k = 1; k <= 3; k++)
                Positioned(left: 0, right: 0, bottom: 150 * k / 4, child: Container(height: 1, color: soft.withValues(alpha: 0.10))),
              Positioned(
                left: 0,
                right: 0,
                bottom: 148 * avg / top,
                child: Row(children: [
                  for (var k = 0; k < 40; k++) Expanded(child: Container(height: 1.5, color: k.isEven ? const Color(0xFFD9903A) : Colors.transparent)),
                ]),
              ),
              Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                for (var i = 0; i < v.length; i++)
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: v.length > 10 ? 1.5 : 7),
                      child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                        if (v.length <= 10 && v[i] > 0) Text('${v[i]}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 350),
                          curve: Curves.easeOutCubic,
                          height: math.max(v[i] > 0 ? 4.0 : 0.0, 128 * v[i] / top),
                          decoration: BoxDecoration(color: brown, borderRadius: BorderRadius.circular(v.length > 10 ? 2 : 5)),
                        ),
                      ]),
                    ),
                  ),
              ]),
            ]);
          }),
        ),
        const SizedBox(height: 6),
        if (v.length <= 10)
          Row(children: [
            for (final d in days) Expanded(child: Text(tr(names[d.weekday - 1]), textAlign: TextAlign.center, style: TextStyle(fontSize: 10.5, color: soft))),
          ])
        else
          Row(children: [
            Text('${days.first.day}/${days.first.month}', style: TextStyle(fontSize: 10.5, color: soft)),
            const Spacer(),
            Text('${days.last.day}/${days.last.month}', style: TextStyle(fontSize: 10.5, color: soft)),
          ]),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final st = UserStore.I;
    final now = DateTime.now();
    final days = [for (var i = span - 1; i >= 0; i--) DateTime(now.year, now.month, now.day - i)];
    final pages = [for (final d in days) st.dayPages[UserStore.dayKey(d)] ?? 0];
    final recited = [for (final d in days) st.statsOf(d)[2]];
    final wrong = days.fold<int>(0, (a, d) => a + st.statsOf(d)[3]);
    final totalRead = st.dayPages.values.fold<int>(0, (a, b) => a + b);
    final active = st.totalDays;
    final mem = memorizedPages();
    final strong = st.pageStatus.values.where((x) => x == 1).length;
    final cut = now.subtract(Duration(days: span)).millisecondsSinceEpoch;
    final newPages = DayStore.I.hifzDone.where((h) => ((h['at'] as num?)?.toInt() ?? 0) >= cut).length;
    return Scaffold(
      appBar: AppBar(title: Text(tr('الإحصائيات'))),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
        _seg(const ['القراءة', 'الحفظ والتسميع'], tab, (i) => setState(() => tab = i)),
        const SizedBox(height: 14),
        if (tab == 0) ...[
          Row(children: [
            _tile(Icons.menu_book_rounded, '$totalRead', 'صفحات مقروءة'),
            const SizedBox(width: 10),
            _tile(Icons.local_fire_department_rounded, '${st.streak}', 'أيام المداومة'),
            const SizedBox(width: 10),
            _tile(Icons.calendar_month_rounded, '$active', 'أيام نشطة'),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            _tile(Icons.today_rounded, '${st.pagesToday}', 'صفحات اليوم'),
            const SizedBox(width: 10),
            _tile(Icons.bar_chart_rounded, active == 0 ? '0' : (totalRead / active).toStringAsFixed(1), 'معدل اليوم النشط'),
            const SizedBox(width: 10),
            _tile(Icons.event_available_rounded, st.hasKhatma ? '${st.khatmaDone.length}/${st.khatmaDays}' : '-', 'أوراد الختمة'),
          ]),
        ] else ...[
          Row(children: [
            _tile(Icons.school_rounded, '${mem.length}', 'صفحات محفوظة'),
            const SizedBox(width: 10),
            _tile(Icons.verified_rounded, '$strong', 'صفحات متقنة'),
            const SizedBox(width: 10),
            _tile(Icons.bookmark_added_rounded, '${st.memorized.length}', 'سور محفوظة'),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            _tile(Icons.mic_rounded, '${recited.fold<int>(0, (a, b) => a + b)}', 'صفحات سمّعتها'),
            const SizedBox(width: 10),
            _tile(Icons.error_outline_rounded, '$wrong', 'كلمات أخطأت فيها'),
            const SizedBox(width: 10),
            _tile(Icons.add_task_rounded, '$newPages', 'حفظ جديد'),
          ]),
        ],
        const SizedBox(height: 14),
        _seg(const ['أسبوع', 'شهر'], span == 7 ? 0 : 1, (i) => setState(() => span = i == 0 ? 7 : 30)),
        const SizedBox(height: 14),
        tab == 0 ? _chart('معدل الصفحات اليومي', days, pages, tr('صفحة')) : _chart('معدل التسميع اليومي', days, recited, tr('صفحة')),
        if (tab == 1)
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 12, 6, 0),
            child: Text(tr('المربعان الأخيران والرسم يتبعان المدة المختارة (أسبوع أو شهر).'), style: TextStyle(fontSize: 12, color: softInk(context))),
          ),
      ]),
    );
  }
}
