import 'dart:convert';

import 'package:flutter/material.dart' hide Icon, showModalBottomSheet, MaterialPageRoute;

import '../data/quran.dart';
import '../data/surah_names.dart';
import '../services/notify.dart';
import '../services/settings.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'glass_sheet.dart';
import 'reader.dart';

/// A surah he set for himself on a day of every week (الكهف كل جمعة), with a reminder at its minute.
class WeekGoal {
  final int surah, day, min;

  /// The day (yyyymmdd) it was last done.
  final int done;
  const WeekGoal(this.surah, this.day, this.min, [this.done = 0]);

  static int stamp([DateTime? d]) {
    final x = d ?? DateTime.now();
    return x.year * 10000 + x.month * 100 + x.day;
  }

  bool get today => DateTime.now().weekday == day;
  bool get isDone => today && done == stamp();

  static List<WeekGoal> all() {
    try {
      return [
        for (final e in jsonDecode(AppSettings.I.weekGoals) as List)
          WeekGoal((e['s'] as num).toInt(), (e['d'] as num).toInt(), (e['m'] as num).toInt(), (e['x'] as num? ?? 0).toInt())
      ];
    } catch (_) {
      return [];
    }
  }

  static void save(List<WeekGoal> l) {
    AppSettings.I.weekGoals = jsonEncode([for (final g in l) {'s': g.surah, 'd': g.day, 'm': g.min, 'x': g.done}]);
    Notify.syncGoals([for (final g in l) (g.day, g.min, 'سورة ${surahName(g.surah)}')]);
  }
}

const kWeekDays = {6: 'السبت', 7: 'الأحد', 1: 'الاثنين', 2: 'الثلاثاء', 3: 'الأربعاء', 4: 'الخميس', 5: 'الجمعة'};

String _clock(int m) => '${m ~/ 60}:${(m % 60).toString().padLeft(2, '0')}';

/// «أهدافي الأسبوعية» on the browse page.
/// «أهدافي الأسبوعية» on a page of its own, opened from «التذكيرات»: the same card that stood in «تصفح»,
/// with the same goals and the same reminders.
class WeeklyGoalsScreen extends StatelessWidget {
  const WeeklyGoalsScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: GlassAppBar(title: Text(tr('أهدافي الأسبوعية'))),
        body: ListView(
          padding: EdgeInsets.only(top: 4, bottom: barRoom(context) + 24),
          children: [
            const WeeklyGoalsCard(),
            Padding(
              padding: const EdgeInsets.fromLTRB(26, 12, 26, 0),
              child: Text(tr('اختر سورة ويومًا ووقتًا، فيذكّرك التطبيق بها كل أسبوع.'), style: TextStyle(fontSize: 13, height: 1.7, color: softInk(context))),
            ),
          ],
        ),
      );
}

class WeeklyGoalsCard extends StatelessWidget {
  const WeeklyGoalsCard({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: AppSettings.I,
        builder: (context, _) {
          final l = WeekGoal.all();
          final brown = brownOf(context), soft = softInk(context);
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: SoftCard(
              radius: 22,
              padding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Icon(Sf.event_available_rounded, color: brown, size: 20),
                  const SizedBox(width: 8),
                  Expanded(child: Text(tr('أهدافي الأسبوعية'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
                  IconButton(
                    tooltip: tr('أضف هدفًا'),
                    icon: Icon(Sf.add_rounded, color: brown),
                    onPressed: l.length >= 14 ? null : () => editWeekGoal(context),
                  ),
                ]),
                if (l.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(tr('اختر سورة ويومًا، مثل الكهف كل جمعة، ويصلك تذكير بها كل أسبوع'), style: TextStyle(fontSize: 12.5, color: soft, height: 1.6)),
                  ),
                for (var i = 0; i < l.length; i++)
                  Row(children: [
                    Expanded(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => MushafScreen.open(context, QuranData.I.surahPage(l[i].surah)),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(surahName(l[i].surah), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: l[i].isDone ? soft : null)),
                            Text('${tr('كل')} ${tr(kWeekDays[l[i].day]!)} • ${_clock(l[i].min)}', style: TextStyle(fontSize: 12.5, color: soft)),
                          ]),
                        ),
                      ),
                    ),
                    if (l[i].today)
                      IconButton(
                        tooltip: tr('تمّ'),
                        icon: Icon(l[i].isDone ? Sf.check_circle_rounded : Sf.radio_button_unchecked_rounded, color: brown),
                        onPressed: () {
                          final g = l[i];
                          l[i] = WeekGoal(g.surah, g.day, g.min, g.isDone ? 0 : WeekGoal.stamp());
                          WeekGoal.save(l);
                        },
                      ),
                    IconButton(tooltip: tr('تعديل'), icon: Icon(Sf.edit_rounded, size: 18, color: soft), onPressed: () => editWeekGoal(context, at: i)),
                  ]),
              ]),
            ),
          );
        },
      );
}

Future<void> editWeekGoal(BuildContext context, {int at = -1}) async {
  final l = WeekGoal.all();
  final old = at >= 0 && at < l.length ? l[at] : null;
  var s = old?.surah ?? 18, d = old?.day ?? 5, m = old?.min ?? 540;
  final r = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (c) => StatefulBuilder(
      builder: (c, set) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 14),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SheetHeader(title: tr('هدف كل أسبوع'), onClose: () => Navigator.pop(c)),
            // the surah: the app's own glass list, as in «الحفظ والتسميع»
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 4, bottom: 4),
              child: Text(tr('السورة'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: softInk(c))),
            ),
            SoftCard(
              radius: 16,
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: GlassPick<int>(
                wide: true,
                value: s,
                items: [for (var i = 1; i <= 114; i++) (i, '$i. ${surahName(i)}')],
                onChanged: (v) => set(() => s = v),
              ),
            ),
            const SizedBox(height: 14),
            Wrap(spacing: 8, runSpacing: 6, children: [
              for (final e in kWeekDays.entries)
                ChoiceChip(label: Text(tr(e.value)), selected: d == e.key, showCheckmark: false, onSelected: (_) => set(() => d = e.key)),
            ]),
            const SizedBox(height: 6),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Sf.schedule_rounded),
              title: Text(tr('وقت التذكير')),
              trailing: Text(_clock(m), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              onTap: () async {
                final t = await showTimePicker(context: c, initialTime: TimeOfDay(hour: m ~/ 60, minute: m % 60));
                if (t != null) set(() => m = t.hour * 60 + t.minute);
              },
            ),
            const SizedBox(height: 8),
            SoftButton(label: tr('احفظ'), icon: Sf.check_rounded, onTap: () => Navigator.pop(c, 'ok')),
            if (old != null)
              TextButton(
                onPressed: () => Navigator.pop(c, 'del'),
                child: Text(tr('احذف الهدف'), style: const TextStyle(color: Color(0xFFC62828), fontWeight: FontWeight.w700)),
              ),
          ]),
        ),
      ),
    ),
  );
  if (r == null) return;
  if (r == 'del') {
    l.removeAt(at);
  } else {
    final g = WeekGoal(s, d, m, old != null && old.surah == s && old.day == d ? old.done : 0);
    old == null ? l.add(g) : l[at] = g;
    await Notify.ask();
  }
  WeekGoal.save(l);
}
