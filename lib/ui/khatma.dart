import 'package:flutter/material.dart';

import '../data/quran.dart';
import '../data/surah_names.dart';
import '../services/notify.dart';
import '../services/prayer_ctl.dart';
import '../services/settings.dart';
import '../services/store.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'reader.dart';
import 'tools.dart' show hijriText;

const _red = Color(0xFFB3463F);
const _green = Color(0xFF2E8B63);
const _weekdays = ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
const _months = ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'];

String _lateText(int l) => l == 1
    ? 'أنت متأخر يومًا واحدًا عن الختمة'
    : l == 2
        ? 'أنت متأخر يومين عن الختمة'
        : 'أنت متأخر ${ar(l)} أيام عن الختمة';

/// «الختمة»: the khatma in hand with its ring, the wird to read now, and every wird of its days;
/// the record of the khatmas completed; and the sheet that starts a new one.
class KhatmaScreen extends StatelessWidget {
  const KhatmaScreen({super.key});

  @override
  Widget build(BuildContext context) {
    void go(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));
    return Scaffold(
      appBar: AppBar(title: Text(tr('الختمة')), actions: [
        IconButton(tooltip: tr('الختمات المكتملة'), icon: const Icon(Icons.history_rounded), onPressed: () => go(const _KhatmaHistory())),
        IconButton(tooltip: tr('ختمة جديدة'), icon: const Icon(Icons.add_rounded), onPressed: () => showNewKhatma(context)),
        const SizedBox(width: 4),
      ]),
      body: ListenableBuilder(
        listenable: UserStore.I,
        builder: (context, _) {
          final st = UserStore.I;
          final brown = brownOf(context);
          final soft = softInk(context);
          final cs = Theme.of(context).colorScheme;
          if (!st.hasKhatma) {
            return ListView(padding: const EdgeInsets.fromLTRB(18, 30, 18, 40), children: [
              Center(child: ProgressRing(value: 0, size: 132, stroke: 11, child: Icon(Icons.menu_book_rounded, color: brown, size: 40))),
              const SizedBox(height: 18),
              Text(tr('لا ختمة الآن'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text(tr('اختر مدة، ويقسم التطبيق المصحف إلى ورد لكل يوم، ويذكّرك به.'),
                  textAlign: TextAlign.center, style: TextStyle(color: soft, height: 1.7)),
              const SizedBox(height: 22),
              SoftButton(label: tr('أضف ختمة جديدة'), icon: Icons.add_rounded, onTap: () => showNewKhatma(context)),
            ]);
          }
          final q = QuranData.I;
          final n = st.khatmaDays;
          final next = st.khatmaNext;
          final today = st.khatmaToday;
          final late = st.khatmaLate;
          final done = st.khatmaDone.length;
          (int, int) first(int d) {
            final ids = q.pageAyahs[st.khatmaFrom(d)];
            final a = q.ayahs[ids.isEmpty ? 0 : ids.first];
            return (a.s, a.a);
          }

          (int, int) last(int d) {
            final ids = q.pageAyahs[st.khatmaTo(d)];
            final a = q.ayahs[ids.isEmpty ? 6235 : ids.last];
            return (a.s, a.a);
          }

          void open(int d) {
            final ids = q.pageAyahs[st.khatmaFrom(d)];
            MushafScreen.open(context, st.khatmaFrom(d), flashG: ids.isEmpty ? null : ids.first);
          }

          Widget end(String top, (int, int) x) => Expanded(
                child: Column(children: [
                  Text(top, style: TextStyle(fontSize: 12, color: soft, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(surahName(x.$1), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, height: 1.5)),
                  Text('الآية ${ar(x.$2)}', style: TextStyle(fontSize: 12.5, color: soft)),
                ]),
              );

          return ListView(padding: const EdgeInsets.fromLTRB(18, 8, 18, 40), children: [
            Container(
              padding: const EdgeInsets.fromLTRB(18, 22, 18, 18),
              decoration: BoxDecoration(color: cs.surface, borderRadius: BorderRadius.circular(26)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Center(
                  child: ProgressRing(
                    value: done / n,
                    size: 138,
                    stroke: 12,
                    child: Text('${ar((done * 100 / n).round())}%', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: brown)),
                  ),
                ),
                const SizedBox(height: 14),
                Text(st.khatmaName.isEmpty ? tr('الختمة') : st.khatmaName,
                    textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, height: 1.5)),
                Text('أتممت ${ar(done)} من ${ar(n)} وردًا • ${ar(st.pagesPerDay)} صفحة في اليوم',
                    textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: soft, height: 1.7)),
                if (late > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(_lateText(late), textAlign: TextAlign.center, style: const TextStyle(color: _red, fontWeight: FontWeight.w700, height: 1.6)),
                  ),
                if (!st.khatmaFinished)
                  Center(
                    child: TextButton.icon(
                      onPressed: () {
                        st.setKhatmaPaused(!st.khatmaPaused);
                        Notify.syncKhatma();
                      },
                      icon: Icon(st.khatmaPaused ? Icons.play_circle_outline_rounded : Icons.pause_circle_outline_rounded, size: 20),
                      label: Text(st.khatmaPaused ? tr('الختمة متوقفة • أكملها') : tr('إيقاف مؤقت')),
                    ),
                  ),
                const Divider(height: 22),
                if (st.khatmaFinished) ...[
                  const Icon(Icons.verified_rounded, color: _green, size: 40),
                  const SizedBox(height: 8),
                  Text(tr('أتممت الختمة، تقبّل الله منك'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, height: 1.6)),
                  const SizedBox(height: 14),
                  SoftButton(label: tr('ختمة جديدة'), icon: Icons.add_rounded, onTap: () => showNewKhatma(context)),
                ] else ...[
                  Text('الورد رقم ${ar(next)}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 10),
                  Row(children: [
                    end(tr('من'), first(next)),
                    Icon(Icons.arrow_back_rounded, color: soft, size: 20),
                    end(tr('إلى'), last(next)),
                  ]),
                  const SizedBox(height: 16),
                  SoftButton(label: done == 0 ? tr('ابدأ القراءة') : tr('استئناف'), icon: Icons.play_arrow_rounded, onTap: () => open(next)),
                  const SizedBox(height: 10),
                  SoftButton(
                      label: tr('أتممتُ هذا الوِرد'),
                      icon: Icons.check_rounded,
                      soft: true,
                      onTap: () {
                        st.toggleKhatmaDay(next);
                        Notify.syncKhatma();
                      }),
                  const SizedBox(height: 10),
                  SoftButton(label: tr('أضف الصفحات التي قرأتها'), icon: Icons.playlist_add_check_rounded, soft: true, onTap: () => _readTo(context)),
                ],
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 22, 6, 10),
              child: Text(tr('الأوراد اليومية'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            ),
            Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(color: cs.surface, borderRadius: BorderRadius.circular(26)),
              child: Column(children: [
                for (var d = 1; d <= n; d++) ...[
                  if (d > 1) Divider(height: 1, indent: 58, color: cs.outlineVariant.withValues(alpha: 0.4)),
                  Builder(builder: (context) {
                    final isDone = st.khatmaDone.contains(d);
                    final isLate = !isDone && !st.khatmaPaused && d < today;
                    final isNow = !isDone && d == next;
                    final date = st.khatmaDateOf(d);
                    final f = first(d), l = last(d);
                    return InkWell(
                      onTap: () => open(d),
                      onLongPress: () {
                        st.toggleKhatmaDay(d);
                        Notify.syncKhatma();
                      },
                      child: Container(
                        color: isNow ? brown.withValues(alpha: 0.07) : (isLate ? _red.withValues(alpha: 0.05) : null),
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                        child: Row(children: [
                          Icon(
                              isDone
                                  ? Icons.check_circle_rounded
                                  : isLate
                                      ? Icons.error_rounded
                                      : isNow
                                          ? Icons.menu_book_rounded
                                          : Icons.radio_button_unchecked_rounded,
                              size: 26,
                              color: isDone ? _green : (isLate ? _red : (isNow ? brown : soft.withValues(alpha: 0.6)))),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text('الورد رقم ${ar(d)}', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: isNow ? brown : null)),
                              Text(f.$1 == l.$1 ? surahName(f.$1) : '${surahName(f.$1)} - ${surahName(l.$1)}',
                                  maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: soft, height: 1.6)),
                            ]),
                          ),
                          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                            if (isDone)
                              Text(tr('تمّ'), style: const TextStyle(color: _green, fontWeight: FontWeight.w700, fontSize: 13))
                            else if (isLate)
                              Text(tr('متأخر'), style: const TextStyle(color: _red, fontWeight: FontWeight.w700, fontSize: 13))
                            else if (d == today)
                              Text(tr('اليوم'), style: TextStyle(color: brown, fontWeight: FontWeight.w700, fontSize: 13)),
                            Text('${_weekdays[date.weekday - 1]}، ${ar(date.day)} ${_months[date.month - 1]}', style: TextStyle(fontSize: 12, color: soft)),
                          ]),
                        ]),
                      ),
                    );
                  }),
                ],
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 10, 8, 0),
              child: Text(tr('اضغط على الورد لقراءته، واضغط مطولًا لتعليمه أو رفع علامته.'), style: TextStyle(fontSize: 12.5, color: soft, height: 1.7)),
            ),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(
                child: TextButton.icon(
                  onPressed: () async {
                    if (await _sure(context, tr('تبدأ الختمة من وردها الأول، وتُرفع علامات ما قرأت. هل تعيدها؟'))) {
                      st.restartKhatma();
                      Notify.syncKhatma();
                    }
                  },
                  icon: const Icon(Icons.restart_alt_rounded),
                  label: Text(tr('إعادة الختمة')),
                ),
              ),
              Expanded(
                child: TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: _red),
                  onPressed: () async {
                    if (await _sure(context, tr('تُحذف هذه الختمة. هل تحذفها؟'))) {
                      st.stopKhatma();
                      Notify.syncKhatma();
                    }
                  },
                  icon: const Icon(Icons.delete_outline_rounded),
                  label: Text(tr('حذف الختمة')),
                ),
              ),
            ]),
          ]);
        },
      ),
    );
  }
}

Future<bool> _sure(BuildContext context, String text) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      content: Text(text, style: const TextStyle(height: 1.7)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('لا'))),
        TextButton(onPressed: () => Navigator.pop(c, true), child: Text(tr('نعم'))),
      ],
    ),
  );
  return ok == true;
}

/// He read ahead outside the app's count: he says the page he reached, and every wird up to it is ticked.
Future<void> _readTo(BuildContext context) async {
  final c = TextEditingController();
  final v = await showDialog<int>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(tr('إلى أي صفحة وصلت؟'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
      content: TextField(
        controller: c,
        autofocus: true,
        keyboardType: TextInputType.number,
        decoration: InputDecoration(hintText: tr('رقم الصفحة من 1 إلى 604')),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('إلغاء'))),
        FilledButton(onPressed: () => Navigator.pop(ctx, int.tryParse(c.text.trim())), child: Text(tr('حفظ'))),
      ],
    ),
  );
  if (v == null || v < 1) return;
  UserStore.I.khatmaReadTo(v > 604 ? 604 : v);
  Notify.syncKhatma();
}

/// The sheet that starts a khatma: its name, its length, when to remind, and whether it goes round again.
Future<void> showNewKhatma(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const _NewKhatma(),
    );

class _NewKhatma extends StatefulWidget {
  const _NewKhatma();
  @override
  State<_NewKhatma> createState() => _NewKhatmaState();
}

class _NewKhatmaState extends State<_NewKhatma> {
  late final TextEditingController _name = TextEditingController(
      text: 'الختمة - ${hijriText(DateTime.now(), AppSettings.I.numOf('hijriShift', 0)).split(' ').skip(1).join(' ')}');
  int days = 30;

  /// -1 no reminder, -2 a time he sets, 0 2 3 4 5 after that prayer.
  int remKind = -1;
  TimeOfDay time = const TimeOfDay(hour: 16, minute: 0);
  bool loop = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  int get _rem {
    if (remKind == -1) return -1;
    if (remKind == -2) return time.hour * 60 + time.minute;
    final t = PrayerCtl.I.timesFor(DateTime.now());
    if (t == null) return -1;
    final at = t.times[remKind].add(const Duration(minutes: 20));
    return at.hour * 60 + at.minute;
  }

  @override
  Widget build(BuildContext context) {
    final soft = softInk(context);
    final cs = Theme.of(context).colorScheme;
    Widget head(String t) => Padding(
          padding: const EdgeInsets.fromLTRB(6, 18, 6, 8),
          child: Text(t, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: soft)),
        );
    Widget box(Widget child) => Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(color: cs.surface, borderRadius: BorderRadius.circular(22)),
          child: child,
        );
    const prayers = {0: 'بعد الفجر', 2: 'بعد الظهر', 3: 'بعد العصر', 4: 'بعد المغرب', 5: 'بعد العشاء'};
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(18, 14, 18, 24), children: [
        Row(children: [
          Expanded(child: Text(tr('أضف ختمة جديدة'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800))),
          TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('إلغاء'))),
        ]),
        head(tr('اسم الختمة')),
        box(TextField(controller: _name, decoration: const InputDecoration(border: InputBorder.none, isDense: true))),
        head(tr('مدة الختمة')),
        box(Pills<int>(
          values: const [3, 7, 10, 15, 20, 30, 40, 60, 90],
          selected: days,
          label: (d) => '${ar(d)} يومًا',
          onChanged: (d) => setState(() => days = d),
        )),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
          child: Text('الورد اليومي: ${ar((604 / days).ceil())} صفحة تقريبًا', style: TextStyle(fontSize: 12.5, color: soft)),
        ),
        head(tr('وقت التذكير')),
        box(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Pills<int>(
            values: [-1, -2, if (PrayerCtl.I.ready) ...prayers.keys],
            selected: remKind,
            label: (k) => k == -1 ? tr('بلا تذكير') : (k == -2 ? tr('وقت محدد') : tr(prayers[k]!)),
            onChanged: (k) => setState(() => remKind = k),
          ),
          if (remKind == -2) ...[
            const Divider(height: 22),
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () async {
                final t = await showTimePicker(context: context, initialTime: time);
                if (t != null) setState(() => time = t);
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(children: [
                  Expanded(child: Text(tr('وقت التذكير'), style: const TextStyle(fontWeight: FontWeight.w600))),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                    decoration: BoxDecoration(color: cs.onSurface.withValues(alpha: 0.07), borderRadius: BorderRadius.circular(20)),
                    child: Text(
                        '${ar(time.hourOfPeriod == 0 ? 12 : time.hourOfPeriod)}:${time.minute.toString().padLeft(2, '0')} ${time.period == DayPeriod.am ? 'ص' : 'م'}',
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ]),
              ),
            ),
          ],
        ])),
        const SizedBox(height: 14),
        box(Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr('ختمة مستمرة'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
              Text(tr('عند إتمامها تبدأ من جديد بالخطة نفسها من اليوم الأول.'), style: TextStyle(fontSize: 12.5, color: soft, height: 1.6)),
            ]),
          ),
          Switch(value: loop, onChanged: (v) => setState(() => loop = v)),
        ])),
        if (UserStore.I.hasKhatma && !UserStore.I.khatmaFinished)
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 10, 8, 0),
            child: Text(tr('تحلّ هذه الختمة محلّ ختمتك الحالية.'), style: TextStyle(fontSize: 12.5, color: soft)),
          ),
        const SizedBox(height: 20),
        SoftButton(
          label: tr('إنشاء'),
          icon: Icons.check_rounded,
          onTap: () async {
            final rem = _rem;
            if (rem >= 0) await Notify.ask();
            UserStore.I.startKhatma(days, name: _name.text.trim(), loop: loop, rem: rem);
            Notify.syncKhatma();
            if (context.mounted) Navigator.pop(context);
          },
        ),
      ]),
    );
  }
}

class _KhatmaHistory extends StatelessWidget {
  const _KhatmaHistory();
  @override
  Widget build(BuildContext context) {
    final h = UserStore.I.khatmaHist;
    final soft = softInk(context);
    return Scaffold(
      appBar: AppBar(title: Text(tr('الختمات المكتملة'))),
      body: h.isEmpty
          ? Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.check_circle_outline_rounded, size: 60, color: soft.withValues(alpha: 0.6)),
                const SizedBox(height: 12),
                Text(tr('لا توجد ختمات مكتملة'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              ]),
            )
          : ListView(padding: const EdgeInsets.fromLTRB(18, 8, 18, 40), children: [
              Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(26)),
                child: Column(children: [
                  for (final e in h)
                    ListTile(
                      leading: const Icon(Icons.verified_rounded, color: _green),
                      title: Text('${e['n'] ?? ''}'.isEmpty ? tr('الختمة') : '${e['n']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Builder(builder: (_) {
                        final d = DateTime.fromMillisecondsSinceEpoch((e['e'] as num?)?.toInt() ?? 0);
                        return Text('في ${ar((e['d'] as num?)?.toInt() ?? 0)} يومًا • أُتمّت ${ar(d.day)} ${_months[d.month - 1]} ${ar(d.year)}');
                      }),
                    ),
                ]),
              ),
            ]),
    );
  }
}

/// The page he stopped at inside today's wird (or its first page when he has not begun it).
int khatmaResumePage() {
  final st = UserStore.I;
  final next = st.khatmaNext;
  if (!st.hasKhatma || next == 0) return st.lastPage.clamp(1, 604);
  final a = st.khatmaFrom(next), b = st.khatmaTo(next);
  final lp = st.lastPage;
  return lp > a && lp <= b ? lp : a;
}

/// The khatma, from inside the mushaf: its name, today's wird from where to where, and one
/// button that takes him back to where he stopped. [onGo] opens a page of the mushaf.
Future<void> showKhatmaSheet(BuildContext context, {required void Function(int page, int? g) onGo}) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => ListenableBuilder(
        listenable: UserStore.I,
        builder: (ctx, _) {
          final st = UserStore.I;
          final q = QuranData.I;
          final dark = isDark(ctx);
          final cs = Theme.of(ctx).colorScheme;
          final soft = softInk(ctx);
          final brown = brownOf(ctx);
          final next = st.khatmaNext;
          final n = st.khatmaDays;
          Widget round(IconData i, String tip, VoidCallback f) => Tooltip(
                message: tip,
                child: Material(
                  color: cs.surface,
                  shape: const CircleBorder(),
                  child: InkWell(customBorder: const CircleBorder(), onTap: f, child: SizedBox(width: 44, height: 44, child: Icon(i, color: brown, size: 22))),
                ),
              );
          Widget side(String top, int page, bool first) {
            final ids = q.pageAyahs[page];
            final a = q.ayahs[ids.isEmpty ? 0 : (first ? ids.first : ids.last)];
            return Expanded(
              child: Column(children: [
                Text(top, style: TextStyle(fontSize: 12, color: soft, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(surahName(a.s), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, height: 1.5)),
                Text('الآية ${ar(a.a)}', style: TextStyle(fontSize: 13, color: soft, height: 1.6)),
                Text('ص ${ar(page)}', style: TextStyle(fontSize: 13, color: soft, height: 1.6)),
              ]),
            );
          }

          final body = <Widget>[
            Row(children: [
              round(Icons.format_list_bulleted_rounded, tr('كل الختمات والأوراد'), () {
                Navigator.pop(ctx);
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => const KhatmaScreen()));
              }),
              const Spacer(),
              round(Icons.close_rounded, tr('إغلاق'), () => Navigator.pop(ctx)),
            ]),
            const SizedBox(height: 6),
            Center(
              child: ProgressRing(
                value: n == 0 ? 0 : st.khatmaDone.length / n,
                size: 74,
                stroke: 7,
                alive: false,
                child: Text('${ar(n == 0 ? 0 : (st.khatmaDone.length * 100 / n).round())}%', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: brown)),
              ),
            ),
            const SizedBox(height: 10),
            Text(st.khatmaName.isEmpty ? tr('الختمة') : st.khatmaName,
                textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, height: 1.5)),
          ];
          if (st.khatmaFinished) {
            body.addAll([
              const SizedBox(height: 8),
              Text(tr('أتممت الختمة، تقبّل الله منك'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: _green, height: 1.7)),
              const SizedBox(height: 16),
              SoftButton(
                  label: tr('ختمة جديدة'),
                  icon: Icons.add_rounded,
                  onTap: () {
                    Navigator.pop(ctx);
                    showNewKhatma(context);
                  }),
            ]);
          } else {
            final from = st.khatmaFrom(next), to = st.khatmaTo(next);
            final at = khatmaResumePage();
            body.addAll([
              Text('الورد رقم ${ar(next)} من ${ar(n)}', textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: soft, height: 1.7)),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.fromLTRB(12, 16, 12, 16),
                decoration: BoxDecoration(color: cs.surface, borderRadius: BorderRadius.circular(24)),
                child: Row(children: [
                  side(tr('من'), from, true),
                  Icon(uiRtl ? Icons.arrow_back_rounded : Icons.arrow_forward_rounded, color: soft, size: 22),
                  side(tr('إلى'), to, false),
                ]),
              ),
              const SizedBox(height: 14),
              SoftButton(
                  label: at == from ? 'ابدأ من ص ${ar(from)}' : 'استئناف من ص ${ar(at)}',
                  icon: Icons.play_arrow_rounded,
                  onTap: () {
                    Navigator.pop(ctx);
                    final ids = q.pageAyahs[at];
                    onGo(at, at == from && ids.isNotEmpty ? ids.first : null);
                  }),
              const SizedBox(height: 10),
              SoftButton(
                  label: tr('أتممتُ هذا الوِرد'),
                  icon: Icons.check_rounded,
                  soft: true,
                  onTap: () {
                    st.toggleKhatmaDay(next);
                    Notify.syncKhatma();
                  }),
              if (st.khatmaPaused)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(tr('الختمة متوقفة مؤقتًا'), textAlign: TextAlign.center, style: TextStyle(color: soft, fontWeight: FontWeight.w600)),
                ),
            ]);
          }
          return Container(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.9),
            decoration: BoxDecoration(color: dark ? const Color(0xFF070709) : const Color(0xFFF2F2F7), borderRadius: const BorderRadius.vertical(top: Radius.circular(30))),
            child: SafeArea(
              top: false,
              child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(18, 14, 18, 18), children: body),
            ),
          );
        },
      ),
    );
