import 'package:flutter/material.dart' hide Icon, showModalBottomSheet, MaterialPageRoute;
import 'page_route.dart';
import 'glass_sheet.dart';

import '../data/quran.dart';
import '../data/surah_names.dart';
import '../services/notify.dart';
import '../services/prayer_ctl.dart';
import '../services/ramadan.dart';
import '../services/settings.dart';
import '../services/store.dart';
import 'books.dart' show HintCard;
import 'browse_kit.dart';
import 'common.dart';
import 'hifz_plan.dart' show HifzPlanScreen;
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
      appBar: GlassAppBar(title: Text(tr('الختمة')), actions: [
        BarIcon(tooltip: tr('الختمات المكتملة'), icon: const Icon(Sf.history_rounded), onPressed: () => go(const _KhatmaHistory())),
        BarIcon(tooltip: tr('ختمة جديدة'), icon: const Icon(Sf.add_rounded), onPressed: () => showNewKhatma(context)),
        const SizedBox(width: 4),
      ]),
      body: ListenableBuilder(
        listenable: UserStore.I,
        builder: (context, _) {
          final st = UserStore.I;
          final brown = brownOf(context);
          final soft = softInk(context);
          if (!st.hasKhatma) {
            return ListView(padding: EdgeInsets.fromLTRB(18, 8, 18, barRoom(context) + 20), children: [
              const RamadanCard(),
              const SizedBox(height: 22),
              Center(child: ProgressRing(value: 0, size: 132, stroke: 11, child: Icon(Sf.menu_book_rounded, color: brown, size: 40))),
              const SizedBox(height: 18),
              Text(tr('لا ختمة الآن'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text(tr('اختر مدة، ويقسم التطبيق المصحف إلى ورد لكل يوم، ويذكّرك به.'),
                  textAlign: TextAlign.center, style: TextStyle(color: soft, height: 1.7)),
              const SizedBox(height: 22),
              SoftButton(label: tr('أضف ختمة جديدة'), icon: Sf.add_rounded, onTap: () => showNewKhatma(context)),
            ]);
          }
          final count = 1 + st.khatmaOthers.length;
          return ListView(padding: EdgeInsets.fromLTRB(16, 6, 16, barRoom(context) + 20), children: [
            const RamadanCard(),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
              child: Row(children: [
                Expanded(child: Text(tr('الحالية'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800))),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 3),
                  decoration: BoxDecoration(color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(20)),
                  child: Text(ar(count), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: soft)),
                ),
              ]),
            ),
            _KhatmaTile(active: true, onTap: () => go(const KhatmaDetailScreen())),
            for (var i = 0; i < st.khatmaOthers.length; i++)
              st.peekKhatma(i, () => _KhatmaTile(active: false, onTap: () => _otherMenu(context, i))),
            const SizedBox(height: 14),
            SoftButton(label: tr('أضف ختمة جديدة'), icon: Sf.add_rounded, soft: true, onTap: () => showNewKhatma(context)),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 12, 8, 0),
              child: Text(tr('الختمة المفعّلة هي التي يتابعها التطبيق في المصحف وفي «تصفح» وفي التذكير. اضغط على أي ختمة أخرى لتفعيلها.'),
                  style: TextStyle(fontSize: 12.5, color: soft, height: 1.7)),
            ),
          ]);
        },
      ),
    );
  }
}

/// «ختمة رمضان», at the head of the khatmas from some weeks before it until its end: how many days are left,
/// every how many days he wishes to complete the Quran (three at the least), what that makes of each day, and a
/// press that opens the sheet with all of it set. One who has made it already sees nothing here, unless Ramadan
/// has come and his khatma still waits among the others.
class RamadanCard extends StatefulWidget {
  const RamadanCard({super.key});

  /// For the pictures only: the day it is.
  static DateTime? peek;
  @override
  State<RamadanCard> createState() => _RamadanCardState();
}

class _RamadanCardState extends State<RamadanCard> {
  int _every = 0;

  @override
  Widget build(BuildContext context) {
    final now = RamadanCard.peek ?? DateTime.now();
    final r = ramadanNear(now, AppSettings.I.numOf('hijriShift', 0));
    if (r == null || AppSettings.shots) return const SizedBox.shrink();
    final st = UserStore.I;
    final soft = softInk(context);
    final started = r.away <= 0;
    final ms = now.millisecondsSinceEpoch;
    final wait = st.khatmaOthers.indexWhere((m) => ((m['ku'] as num?)?.toInt() ?? 0) > ms);
    if ((st.hasKhatma && st.khatmaUntil > ms) || (wait >= 0 && !started)) return const SizedBox.shrink();
    final from = started ? DateTime(now.year, now.month, now.day) : r.first;
    final days = (r.last.difference(from).inHours / 24).round() + 1;
    // its last two days are no time for a new one
    if (days < 3 && wait < 0) return const SizedBox.shrink();
    final all = [
      for (final d in const [3, 7, 10, 15])
        if (d < days) d,
      days
    ];
    final e = all.contains(_every) ? _every : days;
    final times = days ~/ e, pages = (604 / e).ceil();
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: SoftCard(
        radius: 26,
        padding: const EdgeInsets.fromLTRB(16, 15, 16, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const TintSquare(Sf.nights_stay_rounded, Color(0xFF4B5C9B), size: 42, full: true),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr('ختمة رمضان'), style: const TextStyle(fontSize: 18.5, fontWeight: FontWeight.w800, height: 1.5)),
                Text(started ? tr('رمضان مبارك') : '${tr('بقي على رمضان')} ${ar(r.away)} ${tr(r.away <= 10 && r.away > 2 ? 'أيام' : 'يومًا')}', style: TextStyle(fontSize: 13, color: soft, height: 1.5)),
              ]),
            ),
          ]),
          if (wait >= 0) ...[
            const SizedBox(height: 12),
            Text(tr('ختمتك لرمضان جاهزة.'), style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            SoftButton(
                label: tr('فعّلها الآن'),
                icon: Sf.check_rounded,
                height: 50,
                onTap: () {
                  st.activateKhatma(wait);
                  Notify.syncKhatma();
                }),
          ] else ...[
            const SizedBox(height: 14),
            Text(tr('كل كم يوم تختم؟'), style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800)),
            const SizedBox(height: 9),
            Pills<int>(
                values: all,
                selected: e,
                label: (d) => d == days ? tr(started ? 'ختمة فيما بقي' : 'ختمة في الشهر') : '${tr('كل')} ${ar(d)} ${tr(d <= 10 ? 'أيام' : 'يومًا')}',
                onChanged: (v) => setState(() => _every = v)),
            const SizedBox(height: 11),
            Text('${times > 1 ? '${tr('عدد الختمات')}: ${ar(times)}  •  ' : ''}${tr('كل يوم')}: ${ar(pages)} ${tr('صفحة تقريبًا')}', style: TextStyle(fontSize: 13, color: soft, height: 1.6)),
            const SizedBox(height: 13),
            SoftButton(
                label: tr('جهّز ختمتي'),
                icon: Sf.menu_book_rounded,
                height: 50,
                onTap: () => showNewKhatma(context, ramadan: (from: from, last: r.last, every: e, whole: e == days))),
            const SizedBox(height: 9),
            SoftButton(
                label: tr('خطة للحفظ في رمضان'),
                icon: Sf.edit_note_rounded,
                soft: true,
                height: 46,
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const HifzPlanScreen()))),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
              child: Text(tr('قد يتقدّم أول رمضان أو يتأخر يومًا بحسب الرؤية.'), style: TextStyle(fontSize: 12, color: soft, height: 1.6)),
            ),
          ],
        ]),
      ),
    );
  }
}

/// What may be done with a khatma that is not the active one.
Future<void> _otherMenu(BuildContext context, int i) async {
  final st = UserStore.I;
  final name = st.peekKhatma(i, () => st.khatmaName.isEmpty ? tr('الختمة') : st.khatmaName);
  final v = await showModalBottomSheet<int>(
    context: context,
    backgroundColor: Theme.of(context).scaffoldBackgroundColor,
    builder: (c) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(name, textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 16),
          SoftButton(label: tr('اجعلها الختمة المفعّلة'), icon: Sf.check_circle_outline_rounded, onTap: () => Navigator.pop(c, 1)),
          const SizedBox(height: 10),
          SoftButton(label: tr('حذف الختمة'), icon: Sf.delete_outline_rounded, soft: true, onTap: () => Navigator.pop(c, 2)),
        ]),
      ),
    ),
  );
  if (v == 1) {
    st.activateKhatma(i);
    Notify.syncKhatma();
  } else if (v == 2 && context.mounted) {
    if (await _sure(context, tr('تُحذف هذه الختمة. هل تحذفها؟'))) st.removeOtherKhatma(i);
  }
}

/// One khatma in the list: its name, whether it is the active one, how far it went, whether he is
/// behind, when it was made, and the wird to read now from where to where. It reads the store as
/// it stands, so for another khatma it is built inside [UserStore.peekKhatma].
class _KhatmaTile extends StatelessWidget {
  final bool active;
  final VoidCallback onTap;
  late final String name = UserStore.I.khatmaName;
  late final int n = UserStore.I.khatmaDays, done = UserStore.I.khatmaDone.length, next = UserStore.I.khatmaNext, late_ = UserStore.I.khatmaLate;
  late final int made = UserStore.I.khatmaMade, from = next == 0 ? 0 : UserStore.I.khatmaFrom(next), to = next == 0 ? 0 : UserStore.I.khatmaTo(next);
  late final bool paused = UserStore.I.khatmaPaused, open = UserStore.I.khatmaOpen;
  late final int start = UserStore.I.khatmaStart;
  _KhatmaTile({required this.active, required this.onTap}) {
    // read now, while the store holds this khatma
    name; n; done; next; late_; made; from; to; paused; open; start;
  }

  @override
  Widget build(BuildContext context) {
    final q = QuranData.I;
    final brown = brownOf(context);
    final soft = softInk(context);
    final cs = Theme.of(context).colorScheme;
    final d = DateTime.fromMillisecondsSinceEpoch(made);
    Widget side(int page, bool first) {
      final ids = q.pageAyahs[page.clamp(1, 604)];
      final a = q.ayahs[ids.isEmpty ? 0 : (first ? ids.first : ids.last)];
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(surahName(a.s), style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700, height: 1.5)),
        Text('الآية ${ar(a.a)}', style: TextStyle(fontSize: 12.5, color: soft)),
      ]);
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SoftCard(
        radius: 26,
        onTap: onTap,
        padding: const EdgeInsets.fromLTRB(18, 16, 14, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, runSpacing: 4, children: [
                Text(name.isEmpty ? tr('الختمة') : name, style: const TextStyle(fontSize: 18.5, fontWeight: FontWeight.w800, height: 1.5)),
                if (active)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(color: brown.withValues(alpha: 0.13), borderRadius: BorderRadius.circular(20)),
                    child: Text(tr('مفعّلة'), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: brown)),
                  ),
                if (paused)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(color: cs.onSurface.withValues(alpha: 0.07), borderRadius: BorderRadius.circular(20)),
                    child: Text(tr('متوقفة'), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: soft)),
                  ),
              ]),
            ),
            FwdIcon(color: soft),
          ]),
          const SizedBox(height: 4),
          Text(next == 0 ? tr('أتممت الختمة، تقبّل الله منك') : 'أتممت ${ar(done)} من ${ar(n)} وردًا  •  ${ar(n == 0 ? 0 : (done * 100 / n).round())}%',
              style: TextStyle(fontSize: 13.5, color: soft, height: 1.6)),
          if (late_ > 0) Text(_lateText(late_), style: const TextStyle(color: _red, fontWeight: FontWeight.w700, fontSize: 13.5, height: 1.6)),
          Text(
              '${open ? tr('بلا مدة محددة') : 'في ${ar(n)} ${n >= 3 && n <= 10 ? 'أيام' : 'يومًا'}'}  •  ${start > DateTime.now().millisecondsSinceEpoch ? () {
                  // made for days to come (Ramadan): its first day is what matters
                  final b = DateTime.fromMillisecondsSinceEpoch(start);
                  return 'تبدأ ${ar(b.day)} ${_months[b.month - 1]} ${ar(b.year)}';
                }() : 'أُنشئت ${ar(d.day)} ${_months[d.month - 1]} ${ar(d.year)}'}',
              style: TextStyle(fontSize: 12.5, color: soft, height: 1.6)),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(value: n == 0 ? 0 : done / n, minHeight: 6, backgroundColor: cs.onSurface.withValues(alpha: 0.08), color: brown),
          ),
          if (next > 0) ...[
            const Divider(height: 26),
            Text('الورد رقم ${ar(next)}', style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Row(children: [
              side(from, true),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Icon(uiRtl ? Sf.arrow_back_rounded : Sf.arrow_forward_rounded, color: soft, size: 20),
              ),
              side(to, false),
              const Spacer(),
              Text('ص ${ar(from)} - ${ar(to)}', style: TextStyle(fontSize: 12.5, color: soft, fontWeight: FontWeight.w600)),
            ]),
          ],
        ]),
      ),
    );
  }
}

/// The active khatma in full: its ring, the wird to read now, and every wird of its days.
class KhatmaDetailScreen extends StatelessWidget {
  const KhatmaDetailScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('الختمة'))),
      body: ListenableBuilder(
        listenable: UserStore.I,
        builder: (context, _) {
          final st = UserStore.I;
          final brown = brownOf(context);
          final soft = softInk(context);
          final cs = Theme.of(context).colorScheme;
          if (!st.hasKhatma) {
            return ListView(padding: const EdgeInsets.fromLTRB(18, 30, 18, 40), children: [
              Center(child: ProgressRing(value: 0, size: 132, stroke: 11, child: Icon(Sf.menu_book_rounded, color: brown, size: 40))),
              const SizedBox(height: 18),
              Text(tr('لا ختمة الآن'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text(tr('اختر مدة، ويقسم التطبيق المصحف إلى ورد لكل يوم، ويذكّرك به.'),
                  textAlign: TextAlign.center, style: TextStyle(color: soft, height: 1.7)),
              const SizedBox(height: 22),
              SoftButton(label: tr('أضف ختمة جديدة'), icon: Sf.add_rounded, onTap: () => showNewKhatma(context)),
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

          return ListView(padding: EdgeInsets.fromLTRB(18, 8, 18, barRoom(context) + 20), children: [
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
                Text('أتممت ${ar(done)} من ${ar(n)} وردًا • ${ar(next == 0 ? st.pagesPerDay : st.khatmaTo(next) - st.khatmaFrom(next) + 1)} صفحة في هذا الورد',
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
                      icon: Icon(st.khatmaPaused ? Sf.play_circle_outline_rounded : Sf.pause_circle_outline_rounded, size: 20),
                      label: Text(st.khatmaPaused ? tr('الختمة متوقفة • أكملها') : tr('إيقاف مؤقت')),
                    ),
                  ),
                const Divider(height: 22),
                if (st.khatmaFinished) ...[
                  const Icon(Sf.verified_rounded, color: _green, size: 40),
                  const SizedBox(height: 8),
                  Text(tr('أتممت الختمة، تقبّل الله منك'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, height: 1.6)),
                  const SizedBox(height: 14),
                  SoftButton(label: tr('ختمة جديدة'), icon: Sf.add_rounded, onTap: () => showNewKhatma(context)),
                ] else ...[
                  Text('الورد رقم ${ar(next)}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 10),
                  Row(children: [
                    end(tr('من'), first(next)),
                    Icon(Sf.arrow_back_rounded, color: soft, size: 20),
                    end(tr('إلى'), last(next)),
                  ]),
                  const SizedBox(height: 16),
                  SoftButton(label: done == 0 ? tr('ابدأ القراءة') : tr('استئناف'), icon: Sf.play_arrow_rounded, onTap: () => open(next)),
                  const SizedBox(height: 10),
                  SoftButton(
                      label: tr('أتممتُ هذا الوِرد'),
                      icon: Sf.check_rounded,
                      soft: true,
                      onTap: () {
                        st.toggleKhatmaDay(next);
                        Notify.syncKhatma();
                      }),
                  const SizedBox(height: 10),
                  SoftButton(label: tr('أضف الصفحات التي قرأتها'), icon: Sf.playlist_add_check_rounded, soft: true, onTap: () => _readTo(context)),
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
                    final isLate = !isDone && !st.khatmaPaused && !st.khatmaOpen && d < today;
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
                                  ? Sf.check_circle_rounded
                                  : isLate
                                      ? Sf.error_rounded
                                      : isNow
                                          ? Sf.menu_book_rounded
                                          : Sf.radio_button_unchecked_rounded,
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
                            if (!st.khatmaOpen)
                              Text('${_weekdays[date.weekday - 1]}، ${ar(date.day)} ${_months[date.month - 1]}', style: TextStyle(fontSize: 12, color: soft))
                            else
                              Text('ص ${ar(st.khatmaFrom(d))} - ${ar(st.khatmaTo(d))}', style: TextStyle(fontSize: 12, color: soft)),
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
                  icon: const Icon(Sf.restart_alt_rounded),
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
                      if (context.mounted) Navigator.pop(context);
                    }
                  },
                  icon: const Icon(Sf.delete_outline_rounded),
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
    builder: (c) => GlassDialog(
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
    builder: (ctx) => GlassDialog(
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

/// The last page of the surah before [s], so that a wird ending there ends with a whole surah.
int _endBefore(int s) {
  final q = QuranData.I;
  final p = q.surahPage(s);
  final ids = q.pageAyahs[p];
  final top = ids.isNotEmpty && q.ayahs[ids.first].s == s && q.ayahs[ids.first].a == 1;
  return (top ? p - 1 : p).clamp(1, 604);
}

/// The khatma of the Companions in seven days: «فمي بشوق».
List<int> sahabaPlan() => [for (final s in const [5, 10, 17, 26, 37, 50]) _endBefore(s), 604];

/// [days] wirds as even as may be, each ending with the end of a surah; a surah too long for
/// one day (البقرة in a long khatma) is cut by pages.
List<int> surahPlan(int days) {
  final ends = <int>{for (var s = 2; s <= 114; s++) _endBefore(s)}.toList()..sort();
  final out = <int>[];
  var last = 0;
  for (var k = 1; k < days; k++) {
    final target = 604 * k / days;
    final top = 604 - (days - k);
    int? best;
    for (final e in ends) {
      if (e <= last || e > top) continue;
      if (best == null || (e - target).abs() < (best - target).abs()) best = e;
    }
    final per = 604 / days;
    var cut = best ?? target.round();
    // the nearest end of a surah is too far: cut by pages instead
    if ((cut - target).abs() > per * 0.75) cut = target.round();
    cut = cut.clamp(last + 1, top);
    out.add(cut);
    last = cut;
  }
  out.add(604);
  return out;
}

/// A juz a wird, for the khatma with no set days.
List<int> juzPlan() {
  final q = QuranData.I;
  final out = <int>[];
  for (var p = 2; p <= 604; p++) {
    if (q.juzOfPage(p) != q.juzOfPage(p - 1)) out.add(p - 1);
  }
  out.add(604);
  return out;
}

/// What he chose for the length of the khatma.
class _Plan {
  /// 0 even pages over [days], 1 whole surahs, 2 the Companions' seven, 3 no set days.
  final int kind, days;
  const _Plan(this.kind, this.days);
  String get title => switch (kind) {
        3 => 'بلا عدد محدد من الأيام',
        2 => '7 أيام: ختمة الصحابة',
        1 => '${ar(days)} ${days <= 10 ? 'أيام' : 'يومًا'}: بسور كاملة',
        _ => '${ar(days)} ${days <= 10 && days >= 3 ? 'أيام' : 'يومًا'}: خطة مخصصة',
      };
  List<int> get plan => switch (kind) { 3 => juzPlan(), 2 => sahabaPlan(), 1 => surahPlan(days), _ => const [] };
  int get count => kind == 3 ? 30 : days;
}

/// The sheet that starts a khatma: its name, its length, when to remind, whether it goes round
/// again, and whether it becomes the active one.
typedef _Ram = ({DateTime from, DateTime last, int every, bool whole});
Future<void> showNewKhatma(BuildContext context, {_Ram? ramadan}) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      builder: (_) => _NewKhatma(ram: ramadan),
    );

class _NewKhatma extends StatefulWidget {
  final _Ram? ram;
  const _NewKhatma({this.ram});
  @override
  State<_NewKhatma> createState() => _NewKhatmaState();
}

class _NewKhatmaState extends State<_NewKhatma> {
  late final TextEditingController _name = TextEditingController(
      text: 'الختمة - ${hijriText(DateTime.now(), AppSettings.I.numOf('hijriShift', 0)).split(' ').skip(1).join(' ')}');
  _Plan? plan;
  bool _miss = false;

  /// -1 no reminder, -2 a time he sets, 0 2 3 4 5 after that prayer.
  int remKind = -1;
  TimeOfDay time = const TimeOfDay(hour: 16, minute: 0);
  bool loop = false, makeActive = true;

  @override
  void initState() {
    super.initState();
    final r = widget.ram;
    if (r == null) return;
    _name.text = tr('ختمة رمضان');
    plan = r.every == 7 ? const _Plan(2, 7) : _Plan(1, r.every);
    loop = !r.whole;
    // what he reads now stays the one the app follows until Ramadan comes
    makeActive = !r.from.isAfter(RamadanCard.peek ?? DateTime.now());
  }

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
    final brown = brownOf(context);
    final st = UserStore.I;
    final hasOld = st.hasKhatma && !st.khatmaFinished;
    Widget head(String t) => Padding(
          padding: const EdgeInsets.fromLTRB(6, 18, 6, 8),
          child: Text(t, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: soft)),
        );
    Widget box(Widget child, {Color? color}) => Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(color: color ?? cs.surface, borderRadius: BorderRadius.circular(22)),
          child: child,
        );
    Widget toggle(String title, String note, bool v, ValueChanged<bool> f) => box(Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
              Text(note, style: TextStyle(fontSize: 12.5, color: soft, height: 1.6)),
            ]),
          ),
          Switch(value: v, onChanged: f),
        ]));
    const prayers = {0: 'بعد الفجر', 2: 'بعد الظهر', 3: 'بعد العصر', 4: 'بعد المغرب', 5: 'بعد العشاء'};
    final p = plan;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(18, 14, 18, 24), children: [
        Row(children: [
          Expanded(child: Text(tr('أضف ختمة جديدة'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800))),
          TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('إلغاء'))),
        ]),
        if (!AppSettings.I.hintSeen('khatma_name'))
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: HintCard(
                id: 'khatma_name',
                icon: Sf.edit_rounded,
                text: tr('يمكنك تغيير اسم الختمة: اضغط على الاسم واكتب ما تشاء، مثل «ختمة رمضان».'),
                onClose: () => setState(() {})),
          ),
        head(tr('اسم الختمة')),
        box(TextField(controller: _name, decoration: const InputDecoration(border: InputBorder.none, isDense: true))),
        head(tr('مدة الختمة')),
        Pulse(
          low: 0.98,
          child: InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: () async {
              final v = await showModalBottomSheet<_Plan>(
                context: context,
                isScrollControlled: true,
                useSafeArea: true,
                backgroundColor: Theme.of(context).scaffoldBackgroundColor,
                builder: (_) => _PlanPicker(now: plan),
              );
              if (v != null) setState(() => (plan = v, _miss = false));
            },
            child: box(
              Row(children: [
                Expanded(
                  child: Text(p == null ? tr('اختر مدة الختمة') : p.title,
                      style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: p == null ? (_miss ? _red : soft) : null)),
                ),
                Icon(Sf.expand_more_rounded, color: _miss && p == null ? _red : soft),
              ]),
              color: _miss && p == null ? Color.alphaBlend(_red.withValues(alpha: 0.10), cs.surface) : null,
            ),
          ),
        ),
        if (p != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
            child: Text(
                p.kind == 3
                    ? tr('ثلاثون وردًا، كل ورد جزء. تقرأ على مهلك، ولا يُحسب عليك تأخر.')
                    : 'الورد اليومي: ${ar((604 / p.days).ceil())} صفحة تقريبًا${p.kind == 1 || p.kind == 2 ? ' • ينتهي كل ورد بنهاية سورة' : ''}',
                style: TextStyle(fontSize: 12.5, color: soft, height: 1.6)),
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
          if (remKind >= 0)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(tr('يذكّرك بعد أذان هذه الصلاة بنحو 20 دقيقة.'), style: TextStyle(fontSize: 12.5, color: soft)),
            ),
        ])),
        const SizedBox(height: 14),
        toggle(tr('ختمة مستمرة'), tr('عند إتمامها تبدأ من جديد بالخطة نفسها من اليوم الأول.'), loop, (v) => setState(() => loop = v)),
        if (hasOld) ...[
          const SizedBox(height: 12),
          toggle(
              tr('اجعلها الختمة المفعّلة'),
              makeActive
                  ? 'تبقى «${st.khatmaName.isEmpty ? tr('الختمة') : st.khatmaName}» محفوظة في قائمة ختماتك، وتعود إليها متى شئت.'
                  : tr('تُضاف إلى قائمة ختماتك، وتبقى ختمتك الحالية هي المفعّلة.'),
              makeActive,
              (v) => setState(() => makeActive = v)),
        ],
        const SizedBox(height: 20),
        SoftButton(
          label: tr('إنشاء'),
          icon: Sf.check_rounded,
          onTap: () async {
            final pl = plan;
            if (pl == null) {
              setState(() => _miss = true);
              return;
            }
            final rem = _rem;
            if (rem >= 0) await Notify.ask();
            UserStore.I.startKhatma(pl.count,
                name: _name.text.trim(),
                loop: loop,
                rem: rem,
                plan: pl.plan,
                open: pl.kind == 3,
                activate: makeActive || !hasOld,
                start: widget.ram?.from.millisecondsSinceEpoch ?? 0,
                until: widget.ram == null ? 0 : DateTime(widget.ram!.last.year, widget.ram!.last.month, widget.ram!.last.day + 1).millisecondsSinceEpoch);
            Notify.syncKhatma();
            if (context.mounted) {
              Navigator.pop(context);
              toast(context, tr('أُضيفت الختمة'));
            }
          },
        ),
      ]),
    );
  }
}

/// «ختمات خاصة»: no set days, the khatma of the Companions, whole surahs a day, or a plan of his own
/// by a number of days or by two dates.
class _PlanPicker extends StatefulWidget {
  final _Plan? now;
  const _PlanPicker({this.now});
  @override
  State<_PlanPicker> createState() => _PlanPickerState();
}

class _PlanPickerState extends State<_PlanPicker> {
  bool byDates = false;
  late final TextEditingController _days = TextEditingController(text: '${widget.now?.kind == 0 ? widget.now!.days : 30}');
  DateTime from = DateTime.now(), to = DateTime.now().add(const Duration(days: 29));

  @override
  void dispose() {
    _days.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final soft = softInk(context);
    final cs = Theme.of(context).colorScheme;
    final brown = brownOf(context);
    final now = widget.now;
    Widget row(IconData icon, String title, String note, _Plan v) {
      final on = now != null && now.kind == v.kind && now.days == v.days;
      return InkWell(
        onTap: () => Navigator.pop(context, v),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Row(children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: brown.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
              child: Icon(icon, color: brown, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, height: 1.5)),
                Text(note, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: soft, height: 1.5)),
              ]),
            ),
            Icon(on ? Sf.radio_button_checked_rounded : Sf.radio_button_unchecked_rounded, color: on ? brown : soft.withValues(alpha: 0.7)),
          ]),
        ),
      );
    }

    Widget card(List<Widget> rows) => Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: cs.surface, borderRadius: BorderRadius.circular(24)),
          child: Column(children: [
            for (var i = 0; i < rows.length; i++) ...[
              if (i > 0) Divider(height: 1, indent: 66, color: cs.outlineVariant.withValues(alpha: 0.4)),
              rows[i],
            ],
          ]),
        );
    Widget head(String t) => Padding(
          padding: const EdgeInsets.fromLTRB(8, 20, 8, 10),
          child: Text(t, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        );
    String date(DateTime d) => '${ar(d.day)} ${_months[d.month - 1]} ${ar(d.year)}';
    final span = DateTime(to.year, to.month, to.day).difference(DateTime(from.year, from.month, from.day)).inDays + 1;
    Widget seg(String t, bool v) => Expanded(
          child: GestureDetector(
            onTap: () => setState(() => byDates = v),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(vertical: 9),
              decoration: BoxDecoration(
                color: byDates == v ? cs.surface : Colors.transparent,
                borderRadius: BorderRadius.circular(20),
                boxShadow: byDates == v ? const [BoxShadow(color: Color(0x14000000), blurRadius: 6, offset: Offset(0, 2))] : null,
              ),
              child: Text(t, textAlign: TextAlign.center, style: TextStyle(fontWeight: byDates == v ? FontWeight.w800 : FontWeight.w600)),
            ),
          ),
        );
    Widget pick(String label, DateTime d, ValueChanged<DateTime> f, {DateTime? first}) => InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () async {
            final v = await showDatePicker(
                context: context, initialDate: d, firstDate: first ?? DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 730)));
            if (v != null) f(v);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(children: [
              Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600))),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                decoration: BoxDecoration(color: cs.onSurface.withValues(alpha: 0.07), borderRadius: BorderRadius.circular(20)),
                child: Text(date(d), style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
            ]),
          ),
        );
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(18, 14, 18, 24), children: [
        Row(children: [
          Expanded(child: Text(tr('مدة الختمة'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800))),
          TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('إلغاء'))),
        ]),
        const SizedBox(height: 8),
        card([row(Sf.all_inclusive_rounded, tr('بلا عدد محدد من الأيام'), tr('اقرأ على مهلك، وتابع الختمة من حيث توقفت.'), const _Plan(3, 30))]),
        head(tr('ختمات خاصة')),
        card([
          row(Sf.auto_stories_rounded, tr('7 أيام: ختمة الصحابة'), tr('على عمل الصحابة رضي الله عنهم: «فمي بشوق».'), const _Plan(2, 7)),
          for (final d in const [3, 5, 10, 14, 15, 21, 29])
            row(Sf.menu_book_rounded, '${ar(d)} ${d <= 10 ? 'أيام' : 'يومًا'}: ختمة بسور كاملة', tr('ينتهي ورد كل يوم بنهاية سورة ما أمكن.'), _Plan(1, d)),
        ]),
        head(tr('خطة مخصصة')),
        Container(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
          decoration: BoxDecoration(color: cs.surface, borderRadius: BorderRadius.circular(24)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(color: cs.onSurface.withValues(alpha: 0.07), borderRadius: BorderRadius.circular(22)),
              child: Row(children: [seg(tr('عدد الأيام'), false), seg(tr('التواريخ'), true)]),
            ),
            const SizedBox(height: 12),
            if (!byDates) ...[
              Text(tr('اكتب عدد الأيام، ويحسب التطبيق مقدار القراءة كل يوم.'), style: TextStyle(fontSize: 12.5, color: soft, height: 1.6)),
              const SizedBox(height: 10),
              Row(children: [
                SizedBox(
                  width: 110,
                  child: TextField(
                    controller: _days,
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                    decoration: InputDecoration(
                      isDense: true,
                      filled: true,
                      fillColor: cs.onSurface.withValues(alpha: 0.06),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 12),
                Text(tr('يومًا'), style: TextStyle(color: soft, fontWeight: FontWeight.w600)),
              ]),
            ] else ...[
              pick(tr('من يوم'), from, (v) => setState(() {
                    from = v;
                    if (!to.isAfter(from)) to = from.add(const Duration(days: 29));
                  })),
              pick(tr('إلى يوم'), to, (v) => setState(() => to = v), first: from),
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('المدة: ${ar(span)} يومًا', style: TextStyle(fontSize: 12.5, color: soft)),
              ),
            ],
            const SizedBox(height: 14),
            SoftButton(
              label: tr('اختيار الخطة المخصصة'),
              height: 50,
              onTap: () {
                final d = byDates ? span : (int.tryParse(_days.text.trim()) ?? 0);
                if (d < 1 || d > 604) {
                  toast(context, tr('اكتب عددًا من 1 إلى 604'));
                  return;
                }
                Navigator.pop(context, _Plan(0, d));
              },
            ),
          ]),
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
      appBar: GlassAppBar(title: Text(tr('الختمات المكتملة'))),
      body: h.isEmpty
          ? Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(Sf.check_circle_outline_rounded, size: 60, color: soft.withValues(alpha: 0.6)),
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
                      leading: const Icon(Sf.verified_rounded, color: _green),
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
              round(Sf.format_list_bulleted_rounded, tr('كل الختمات والأوراد'), () {
                Navigator.pop(ctx);
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => const KhatmaScreen()));
              }),
              const Spacer(),
              round(Sf.close_rounded, tr('إغلاق'), () => Navigator.pop(ctx)),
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
                  icon: Sf.add_rounded,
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
                  Icon(uiRtl ? Sf.arrow_back_rounded : Sf.arrow_forward_rounded, color: soft, size: 22),
                  side(tr('إلى'), to, false),
                ]),
              ),
              const SizedBox(height: 14),
              SoftButton(
                  label: at == from ? 'ابدأ من ص ${ar(from)}' : 'استئناف من ص ${ar(at)}',
                  icon: Sf.play_arrow_rounded,
                  onTap: () {
                    Navigator.pop(ctx);
                    final ids = q.pageAyahs[at];
                    onGo(at, at == from && ids.isNotEmpty ? ids.first : null);
                  }),
              const SizedBox(height: 10),
              SoftButton(
                  label: tr('أتممتُ هذا الوِرد'),
                  icon: Sf.check_rounded,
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
