import 'package:flutter/material.dart' hide Icon, showModalBottomSheet, MaterialPageRoute;
import 'page_route.dart';
import 'glass_sheet.dart';

import '../data/browse_data.dart';
import '../data/quran.dart';
import '../data/surah_names.dart';
import '../data/tafsir.dart';
import '../services/listen_wird.dart';
import '../services/audio.dart';
import '../services/day_store.dart';
import '../services/settings.dart';
import '../services/store.dart';
import 'adhkar.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'hifz_method.dart';
import 'khatma.dart';
import 'reader.dart';

const _icons = <String, IconData>{
  'hifz': Sf.school_rounded,
  'khatma': Sf.event_available_rounded,
  'tafsir': Sf.menu_book_rounded,
  'adhkarM': Sf.wb_sunny_rounded,
  'adhkarE': Sf.nightlight_round,
  'listen': Sf.headphones_rounded,
};

/// Each item of «اليوم» in a calm colour of its own, as the marks of the «الأذكار» page are.
const kDayTones = <String, Color>{
  'hifz': Color(0xFF2F6F5E),
  'khatma': Color(0xFF7A8A3A),
  'tafsir': Color(0xFF4E6E8E),
  'adhkarM': Color(0xFFB07A2A),
  'adhkarE': Color(0xFF4A5A94),
  'listen': Color(0xFF8C5A7A),
};

/// The calm green of a thing done, in the whole card.
Color dayGreen(BuildContext c) => isDark(c) ? const Color(0xFF6FBF9A) : const Color(0xFF3E8E6E);

/// «اليوم»: one tidy list of what he set for himself, each with its tick. What is done sinks
/// to the bottom and fades, so what remains stays before him.
class TodayCard extends StatefulWidget {
  const TodayCard({super.key});
  @override
  State<TodayCard> createState() => _TodayCardState();
}

class _TodayCardState extends State<TodayCard> {
  DayStore get ds => DayStore.I;

  @override
  void initState() {
    super.initState();
    ds.load();
    ListenWird.I.load();
  }

  void _go(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));

  bool _hint = false;

  /// A small word beside the listening row when he tries to tick it himself.
  void _listenHint() {
    setState(() => _hint = true);
    Future.delayed(const Duration(seconds: 4), () {
      if (mounted) setState(() => _hint = false);
    });
  }

  String _sub(String k) {
    final st = UserStore.I;
    final q = QuranData.I;
    switch (k) {
      case 'khatma':
        if (!st.hasKhatma) return 'ابدأ ختمة لتظهر صفحات يومك';
        final d = st.khatmaToday;
        return 'من صفحة ${ar(st.khatmaFrom(d))} إلى ${ar(st.khatmaTo(d))} • اليوم ${ar(d)} من ${ar(st.khatmaDays)}';
      case 'tafsir':
        final g = ds.tafsirG.clamp(0, q.ayahs.length - 1);
        return '${TafsirService.I.byId(ds.tafsirId).name} • ${surahName(q.ayahs[g].s)}: ${ar(q.ayahs[g].a)}';
      case 'hifz':
        final h = ds.hifz;
        if (h == null) return ds.hifzDone.isEmpty ? 'اختر مقطعًا وابدأ' : 'حفظتَ ${ar(ds.hifzDone.length)} مقطعًا • اختر الجديد';
        return 'صفحة ${ar((h['page'] as num).toInt())} • ${(h['step'] as num) == 6 ? 'بانتظار تسميع التأكد' : 'أكمل من حيث وقفت'}';
      case 'listen':
        final w = ListenWird.I;
        final ay = QuranData.I.ayahs[w.g];
        final got = w.bySurah ? '${ar(w.surahs)} من ${ar(w.amount)} ${w.amount == 1 ? 'سورة' : 'سور'}' : '${ar(w.sec ~/ 60)} من ${ar(w.amount)} د';
        return '${surahName(ay.s)}: ${ar(ay.a)} • $got${w.on ? ' • يُسمع الآن' : ''}';
      default:
        return kDayKinds[k]!.$2;
    }
  }

  void _open(String k) {
    switch (k) {
      case 'khatma':
        _go(const KhatmaScreen());
      case 'tafsir':
        showTafsirOfDay(context);
      case 'hifz':
        _go(const HifzMethodScreen());
      case 'adhkarM' || 'adhkarE':
        // straight into the morning and evening remembrances themselves; saying them all ticks this line
        AdhkarData.I.load().then((_) {
          if (!mounted) return;
          final c = AdhkarData.I.cats;
          _go(c.isEmpty ? const AdhkarScreen() : DhikrScreen(cat: c[0], dayKey: k));
        });
      case 'listen':
        // the wird's own listening: it goes on from where it stopped, whatever else was heard since
        ListenWird.I.start();
        MushafScreen.open(context, ListenWird.I.page, flashG: ListenWird.I.g);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([ds, UserStore.I, ListenWird.I]),
      builder: (context, _) {
        final brown = brownOf(context);
        final soft = softInk(context);
        final items = [...ds.items.where((k) => !ds.isDone(k)), ...ds.items.where(ds.isDone)];
        final n = ds.doneToday;
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
          child: SoftCard(
            padding: const EdgeInsets.fromLTRB(4, 12, 4, 6),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 6, 4),
                child: Row(children: [
                  Text(tr('اليوم'), style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
                  const SizedBox(width: 10),
                  if (ds.items.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                      decoration: BoxDecoration(color: brown.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(6)),
                      child: Text(ds.resting ? tr('يوم راحة') : '${ar(n)} ${tr('من')} ${ar(ds.items.length)}',
                          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: brown)),
                    ),
                  if (ds.streak > 1) ...[
                    const SizedBox(width: 8),
                    Icon(Sf.local_fire_department_rounded, size: 17, color: brown),
                    Text(ar(ds.streak), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: brown)),
                  ],
                  const Spacer(),
                  TextButton(onPressed: () => _go(const TodayEditScreen()), child: Text(ds.items.isEmpty ? tr('أضف وِردك') : tr('تعديل'), style: const TextStyle(fontWeight: FontWeight.w700))),
                ]),
              ),
              if (ds.items.isEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
                  child: Text(tr('ضع هنا ما تريد أن تداوم عليه كل يوم: الحفظ، والختمة، وقراءة التفسير، والأذكار.'), style: TextStyle(color: soft, height: 1.7, fontSize: 13.5)),
                ),
              for (final k in items)
                Opacity(
                  opacity: ds.isDone(k) ? 0.5 : 1,
                  child: InkWell(
                    onTap: () => _open(k),
                    child: Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(14, 7, 2, 7),
                      child: Row(children: [
                        TintSquare(_icons[k]!, kDayTones[k] ?? brown, size: 38),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(tr(kDayKinds[k]!.$1),
                                style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, decoration: ds.isDone(k) ? TextDecoration.lineThrough : null)),
                            Text(_sub(k), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: soft)),
                            if (k == 'listen' && _hint)
                              Container(
                                margin: const EdgeInsets.only(top: 5),
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                decoration: BoxDecoration(color: brown.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
                                child: Text(tr('اضغط «الاستماع» لإكمال وِردك، وتوضع العلامة تلقائيًا'),
                                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: brown, height: 1.5)),
                              ),
                          ]),
                        ),
                        // the tick: a square, like a line ticked in a notebook
                        IconButton(
                          tooltip: tr('تمّ'),
                          onPressed: () {
                            // the listening ticks itself when the day's amount is heard
                            if (k == 'listen') {
                              if (!ds.isDone(k)) _listenHint();
                              return;
                            }
                            ds.setDone(k, !ds.isDone(k));
                          },
                          // the round mark of the iPhone's lists, in the app's colour
                          icon: Icon(ds.isDone(k) ? Sf.check_circle_rounded : Sf.circle_outlined, color: ds.isDone(k) ? dayGreen(context) : soft.withValues(alpha: 0.7), size: 27),
                        ),
                      ]),
                    ),
                  ),
                ),
            ]),
          ),
        );
      },
    );
  }
}

/// Today's ayah of the chosen tafsir; ticking it moves him to the next ayah.
void showTafsirOfDay(BuildContext context) {
  final ds = DayStore.I;
  final q = QuranData.I;
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (c) => StatefulBuilder(builder: (c, set) {
      final g = ds.tafsirG.clamp(0, q.ayahs.length - 1);
      final src = TafsirService.I.byId(ds.tafsirId);
      return DraggableScrollableSheet(
        expand: false,
        initialChildSize: 1.0,
        maxChildSize: 1.0,
        minChildSize: 0.2,
        snap: true,
        snapSizes: const [0.5],
        snapAnimationDuration: const Duration(milliseconds: 260),
        builder: (c, sc) => ListView(controller: sc, padding: const EdgeInsets.fromLTRB(20, 0, 20, 24), children: [
          Text('${src.name} • ${q.ayahs[g].ref}', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800, color: kGoldDeep)),
          const SizedBox(height: 10),
          Text('${q.ayahs[g].text} ﴿${ar(q.ayahs[g].a)}﴾', textDirection: TextDirection.rtl, textAlign: TextAlign.center, style: TextStyle(fontFamily: quranFont(), fontSize: 23, height: 2.1)),
          const Divider(height: 26),
          FutureBuilder<String>(
            future: TafsirService.I.get(ds.tafsirId, g),
            builder: (c, snap) {
              if (snap.hasError) return Text(tr('تعذّر تحميل التفسير. تأكد من الاتصال، أو حمّل الكتاب من المكتبة.'), textAlign: TextAlign.center);
              if (!snap.hasData) return const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator()));
              return Text(snap.data!.isEmpty ? tr('لا تفسير مستقل لهذه الآية في هذا الكتاب؛ فُسِّرت مع ما قبلها.') : snap.data!, textDirection: TextDirection.rtl, style: const TextStyle(fontSize: 17, height: 2));
            },
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 52,
            child: FilledButton.icon(
                style: FilledButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                onPressed: () {
                  if (g < q.ayahs.length - 1) ds.tafsirG = g + 1;
                  ds.setDone('tafsir', true);
                  set(() {});
                },
                icon: const Icon(Sf.check_rounded),
                label: Text(tr('قرأتُها • الآية التالية'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
          ),
        ]),
      );
    }),
  );
}

/// What shows in «اليوم», in what order, the rest day, and the evening word.
class TodayEditScreen extends StatelessWidget {
  const TodayEditScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final ds = DayStore.I;
    const days = ['لا يوم', 'الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('وِرد اليوم'))),
      body: ListenableBuilder(
        listenable: ds,
        builder: (context, _) {
          final off = kDayKinds.keys.where((k) => !ds.items.contains(k)).toList();
          return ListView(padding: const EdgeInsets.only(bottom: 40), children: [
            if (ds.items.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 12, 22, 4),
                child: Text(tr('في قائمتك • اسحب لترتّبها'), style: const TextStyle(fontWeight: FontWeight.w800, color: kGoldDeep, fontSize: 13)),
              ),
            // the list in one white card, as the app's groups
            if (ds.items.isNotEmpty) Container(
              margin: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(22)),
              clipBehavior: Clip.antiAlias,
              child: Material(
              color: Colors.transparent,
              child: ReorderableListView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              onReorder: (a, b) {
                if (b > a) b--;
                ds.items.insert(b, ds.items.removeAt(a));
                ds.save();
              },
              children: [
                for (final k in ds.items)
                  ListTile(
                    key: ValueKey(k),
                    leading: Icon(_icons[k], color: kGoldDeep),
                    title: Text(tr(kDayKinds[k]!.$1), style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: k == 'tafsir' ? Text(TafsirService.I.byId(ds.tafsirId).name, style: const TextStyle(fontSize: 12.5)) : null,
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      IconButton(
                          tooltip: tr('أزِله'),
                          icon: const Icon(Sf.remove_circle_rounded, color: Color(0xFFFF3B30)),
                          onPressed: () {
                            ds.items.remove(k);
                            ds.save();
                          }),
                      const Icon(Sf.drag_handle_rounded),
                    ]),
                  ),
              ],
            ),
            ),
            ),
            if (off.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 16, 22, 4),
                child: Text(tr('أضف إلى قائمتك'), style: const TextStyle(fontWeight: FontWeight.w800, color: kGoldDeep, fontSize: 13)),
              ),
            for (var n = 0; n < off.length; n++)
              GroupRow(index: n, count: off.length, child: Builder(builder: (context) {
              final k = off[n];
              return ListTile(
                leading: Icon(_icons[k], color: kGoldDeep),
                title: Text(tr(kDayKinds[k]!.$1)),
                subtitle: Text(tr(kDayKinds[k]!.$2), style: const TextStyle(fontSize: 12.5)),
                trailing: Icon(Sf.add_circle_rounded, color: brownOf(context)),
                onTap: () {
                  ds.items.add(k);
                  ds.save();
                },
              );
              })),
            if (ds.items.contains('listen'))
              ListenableBuilder(
                listenable: ListenWird.I,
                builder: (context, _) => GroupCard(title: tr('مقدار الاستماع كل يوم'), children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(tr('وِرد الاستماع يكمل من حيث وقف أمس، ولا يُحسب فيه إلا ما تسمعه من زر «الاستماع» في «اليوم».'),
                          style: const TextStyle(fontSize: 13, height: 1.6)),
                      const SizedBox(height: 10),
                      Pills<int>(
                          values: const [10, 15, 20, 30, 101, 102],
                          selected: ListenWird.I.bySurah ? 100 + ListenWird.I.amount : ListenWird.I.amount,
                          label: (v) => v == 101 ? tr('سورة') : (v == 102 ? tr('سورتان') : '${ar(v)} ${tr('دقيقة')}'),
                          onChanged: (v) => v > 100 ? ListenWird.I.setAmount(true, v - 100) : ListenWird.I.setAmount(false, v)),
                    ]),
                  ),
                ]),
              ),
            if (ds.items.contains('tafsir'))
              GroupCard(title: tr('كتاب التفسير'), children: [
                for (final t in TafsirService.I.active.where((t) => t.lang == 'ar' && t.group == 'tafsir'))
                  // the chosen one carries the app's round check, as the iPhone's lists
                  ListTile(
                    dense: true,
                    title: Text(t.name, style: TextStyle(fontSize: 15.5, fontWeight: t.id == ds.tafsirId ? FontWeight.w700 : FontWeight.w500)),
                    trailing: t.id == ds.tafsirId ? Icon(Sf.check_circle_rounded, color: brownOf(context), size: 24) : null,
                    onTap: () {
                      ds.tafsirId = t.id;
                      ds.save();
                    },
                  ),
              ]),
            GroupCard(title: tr('يوم الراحة'), children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr('يوم في الأسبوع بلا وِرد، ولا تنقطع به أيامك المتتالية.'), style: const TextStyle(fontSize: 13, height: 1.6)),
                  const SizedBox(height: 10),
                  Pills<int>(
                      values: const [0, 5, 6, 7, 1, 2, 3, 4],
                      selected: ds.restDay,
                      label: (v) => tr(days[v]),
                      onChanged: (v) {
                        ds.restDay = v;
                        ds.save();
                      }),
                ]),
              ),
            ]),
            GroupCard(children: [
              SwitchListTile(
                  value: ds.evening,
                  title: Text(tr('ملخّص المساء'), style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(tr('إشعار واحد في التاسعة مساءً: كم أنجزتَ من وِردك'), style: const TextStyle(fontSize: 12.5)),
                  onChanged: (v) {
                    ds.evening = v;
                    ds.save();
                  }),
            ]),
          ]);
        },
      ),
    );
  }
}
