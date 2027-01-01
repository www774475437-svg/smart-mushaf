import 'package:flutter/material.dart' hide Icon, MaterialPageRoute;
import 'page_route.dart';

import '../services/settings.dart';

import '../data/quran.dart';
import '../data/surah_names.dart';
import '../services/audio.dart';
import '../services/notify.dart';
import '../services/store.dart';
import 'common.dart';
import 'majlis.dart' show askSure;
import 'reader.dart';
import 'tasmee.dart';

const Map<int, String> kPlanAmounts = {1: 'نصف صفحة', 2: 'صفحة', 4: 'صفحتان', 6: 'ثلاث صفحات'};

/// The portion that begins at [pos] of the plan (counted in half pages), in a few words.
String planPortion(int pos, int per) {
  final from = (pos ~/ 2 + 1).clamp(1, 604), to = ((pos + per - 1) ~/ 2 + 1).clamp(1, 604);
  if (per == 1) return '${tr('صفحة')} ${ar(from)} (${tr(pos.isEven ? 'نصفها الأول' : 'نصفها الثاني')})';
  return from == to ? '${tr('صفحة')} ${ar(from)}' : '${tr('الصفحات')} ${ar(from)}-${ar(to)}';
}

/// Words that describe today's portion of the memorization plan.
String planText() {
  final st = UserStore.I;
  if (st.planFinished) return 'أتممت الخطة، بارك الله لك';
  final from = st.planFromPage, to = st.planToPage;
  if (st.planPer == 1) return 'النصف ${st.planPos.isEven ? 'الأول' : 'الثاني'} من صفحة ${ar(from)}';
  return from == to ? 'صفحة ${ar(from)}' : 'من صفحة ${ar(from)} إلى صفحة ${ar(to)}';
}

class HifzPlanScreen extends StatefulWidget {
  const HifzPlanScreen({super.key});
  @override
  State<HifzPlanScreen> createState() => _HifzPlanScreenState();
}

class _HifzPlanScreenState extends State<HifzPlanScreen> {
  int surah = 78;
  int per = 2;

  String _time(int h, int m) {
    final pm = h >= 12;
    final hh = h % 12 == 0 ? 12 : h % 12;
    return '${ar(hh)}:${m < 10 ? ar(0) : ''}${ar(m)} ${pm ? 'مساءً' : 'صباحًا'}';
  }

  Future<void> _pickTime() async {
    final st = UserStore.I;
    final t = await showTimePicker(context: context, initialTime: TimeOfDay(hour: st.planHour, minute: st.planMin));
    if (t == null) return;
    st.setPlanTime(t.hour, t.minute, st.planNotify);
    await Notify.syncPlan();
  }

  @override
  Widget build(BuildContext context) {
    final q = QuranData.I;
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('خطة الحفظ اليومية'))),
      body: ListenableBuilder(
        listenable: UserStore.I,
        builder: (context, _) {
          final st = UserStore.I;
          if (!st.hasPlan) {
            return ListView(
              padding: const EdgeInsets.only(bottom: 30),
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(24, 16, 24, 6),
                  child: Text(tr('اختر من أين تبدأ وكم تحفظ كل يوم، والتطبيق يعطيك ورد كل يوم ويذكّرك به.'),
                      style: TextStyle(height: 1.8)),
                ),
                GroupCard(title: tr('بداية الحفظ'), children: [
                  ListTile(
                    leading: const IconSquare(Sf.menu_book_rounded, kEmerald),
                    title: Text(tr('من سورة')),
                    subtitle: Text('صفحة ${ar(q.surahPage(surah))}'),
                    trailing: GlassPick<int>(
                      value: surah,
                      items: [for (var i = 1; i <= 114; i++) (i, '${ar(i)}. ${surahName(i)}')],
                      onChanged: (v) => setState(() => surah = v),
                    ),
                  ),
                ]),
                GroupCard(title: tr('مقدار الحفظ كل يوم'), children: [
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Pills<int>(
                        values: kPlanAmounts.keys.toList(),
                        selected: per,
                        label: (v) => kPlanAmounts[v]!,
                        onChanged: (v) => setState(() => per = v),
                      ),
                    ),
                  ),
                ]),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 10),
                  child: Text(
                      'بهذا المقدار تتمّ من هذه السورة إلى آخر المصحف في ${ar((((605 - q.surahPage(surah)) * 2) / per).ceil())} يومًا تقريبًا.',
                      style: const TextStyle(color: Colors.grey, fontSize: 13)),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
                    onPressed: () async {
                      st.setPlan(startPage: q.surahPage(surah), per: per);
                      await Notify.ask();
                      await Notify.syncPlan();
                    },
                    icon: const Icon(Sf.flag_rounded),
                    label: Text(tr('ابدأ الخطة')),
                  ),
                ),
              ],
            );
          }
          final done = st.planDoneToday;
          final page = st.planFromPage;
          final pct = (st.planPos / 1208).clamp(0.0, 1.0);
          // what is left of the mushaf, how many days that is at this amount, and the day it ends
          final rest = (1208 - st.planPos).clamp(0, 1208);
          final left = (rest / 2).ceil();
          final days = (rest / st.planPer).ceil();
          final now = DateTime.now();
          final last = DateTime(now.year, now.month, now.day).add(Duration(days: (done ? days : days - 1).clamp(0, 100000)));
          final end = '${ar(last.day)}/${ar(last.month)}/${ar(last.year)}';
          // the portions of the days after this one
          const week = ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
          final next = <(String, String, String)>[];
          for (var k = 1; k <= 4; k++) {
            final pos = st.planPos + k * st.planPer;
            if (pos >= 1208) break;
            final d = DateTime(now.year, now.month, now.day).add(Duration(days: done ? k + 1 : k));
            final pg = (pos ~/ 2 + 1).clamp(1, 604);
            next.add((tr(week[d.weekday - 1]), planPortion(pos, st.planPer), surahName(q.surahOfPage(pg))));
          }
          return ListView(
            padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 30),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    gradient: const LinearGradient(colors: [Color(0xFF0B4436), kEmerald, Color(0xFF167A61)]),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(done ? tr('أتممت ورد اليوم • ورد الغد') : 'ورد اليوم',
                          style: const TextStyle(color: Colors.white70, fontSize: 13)),
                      const SizedBox(height: 6),
                      Text(planText(), style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700)),
                      if (!st.planFinished)
                        Text('سورة ${surahName(q.surahOfPage(page))} • الجزء ${ar(q.juzOfPage(page))}',
                            style: const TextStyle(color: kGold, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(value: pct, minHeight: 6, backgroundColor: Colors.white12, color: kGold),
                      ),
                      const SizedBox(height: 8),
                      Text('${tr('صفحة')} ${ar(page)} ${tr('من أصل')} ${ar(604)}',
                          style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
                    ],
                  ),
                ),
              ),
              if (!st.planFinished) _PlanFacts(left: left, days: days, end: end),
              if (!st.planFinished)
                GroupCard(title: tr(done ? 'ورد الغد' : 'ورد اليوم'), children: [
                  GroupTile(
                      icon: Sf.auto_stories_rounded,
                      color: kEmerald,
                      title: tr('افتح الورد في المصحف'),
                      onTap: () => MushafScreen.open(context, page)),
                  GroupTile(
                      icon: Sf.mic_rounded,
                      color: const Color(0xFFC62828),
                      title: tr('سمِّع الورد'),
                      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => TasmeeScreen(page: page)))),
                  GroupTile(
                      icon: Sf.headphones_rounded,
                      color: const Color(0xFF1F8FA6),
                      title: tr('استمع إلى الورد'),
                      subtitle: tr('بصوت قارئك، لتثبّته قبل أن تسمّعه'),
                      onTap: () {
                        final a = q.pageAyahs[page], b = q.pageAyahs[st.planToPage];
                        if (a.isEmpty || b.isEmpty) return;
                        AudioCtl.I.playRange(a.first, b.last);
                      }),
                  if (!done)
                    GroupTile(
                        icon: Sf.check_circle_rounded,
                        color: const Color(0xFF2E7D32),
                        title: tr('أتممت ورد اليوم'),
                        subtitle: tr('ينتقل الورد إلى ما بعده'),
                        onTap: () async {
                          st.planDone();
                          await Notify.syncPlan();
                          if (context.mounted) toast(context, tr('بارك الله فيك، سُجّل ورد اليوم'));
                        }),
                ]),
              if (!st.planFinished && next.isNotEmpty)
                GroupCard(title: tr('الأيام القادمة'), children: [
                  for (final n in next)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 11, 16, 11),
                      child: Row(children: [
                        SizedBox(width: 74, child: Text(n.$1, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6)))),
                        Expanded(child: Text(n.$2, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600))),
                        Text(n.$3, style: TextStyle(fontSize: 12.5, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6))),
                      ]),
                    ),
                ]),
              GroupCard(title: tr('التذكير'), children: [
                SwitchListTile(
                  secondary: const IconSquare(Sf.notifications_active_rounded, kGoldDeep),
                  title: Text(tr('إشعار يومي بالورد')),
                  subtitle: Text(tr('يذكّرك التطبيق بوردك كل يوم في وقته')),
                  value: st.planNotify,
                  onChanged: (v) async {
                    st.setPlanTime(st.planHour, st.planMin, v);
                    if (v) await Notify.ask();
                    await Notify.syncPlan();
                  },
                ),
                GroupTile(
                    icon: Sf.schedule_rounded,
                    color: const Color(0xFF1565C0),
                    title: tr('وقت التذكير'),
                    subtitle: _time(st.planHour, st.planMin),
                    onTap: _pickTime),
              ]),
              GroupCard(title: tr('الخطة'), children: [
                // the amount of each day is changed here, from where the plan stands: nothing of it is lost
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(tr('المقدار اليومي'), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 10),
                    Pills<int>(
                      values: kPlanAmounts.keys.toList(),
                      selected: st.planPer,
                      label: (v) => kPlanAmounts[v]!,
                      onChanged: (v) async {
                        st.setPlanPer(v);
                        await Notify.syncPlan();
                      },
                    ),
                  ]),
                ),
                GroupTile(
                    icon: Sf.restart_alt_rounded,
                    color: Colors.red,
                    title: tr('إلغاء الخطة وبدء خطة جديدة'),
                    subtitle: tr('يبقى ما حفظته، وتختار بداية ومقدارًا من جديد'),
                    onTap: () async {
                      if (!await askSure(context, 'إلغاء الخطة؟', body: 'تتوقف هذه الخطة وتذكيرها، وتبدأ خطة جديدة متى شئت.', ok: 'ألغِها')) return;
                      st.stopPlan();
                      await Notify.syncPlan();
                    }),
              ]),
            ],
          );
        },
      ),
    );
  }
}

/// The numbers of the plan in one line of three: what is left of the mushaf, the days that takes, and its last day.
class _PlanFacts extends StatelessWidget {
  final int left, days;
  final String end;
  const _PlanFacts({required this.left, required this.days, required this.end});
  @override
  Widget build(BuildContext context) {
    final soft = Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6);
    Widget one(String n, String label, Color tone) => Expanded(
          child: Column(children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(n, maxLines: 1, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, height: 1.3, color: isDark(context) ? Color.lerp(tone, Colors.white, 0.35) : tone)),
            ),
            const SizedBox(height: 2),
            FittedBox(fit: BoxFit.scaleDown, child: Text(tr(label), maxLines: 1, style: TextStyle(fontSize: 12, color: soft, fontWeight: FontWeight.w600))),
          ]),
        );
    return GroupCard(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(10, 14, 10, 14),
        child: Row(children: [
          one(ar(left), 'صفحة باقية', kEmerald),
          one(ar(days), 'يومًا باقيًا', const Color(0xFF1565C0)),
          one(end, 'تختم الخطة', kGoldDeep),
        ]),
      ),
    ]);
  }
}
