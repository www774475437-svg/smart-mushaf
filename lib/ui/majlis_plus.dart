import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/quran.dart';
import '../services/majlis_store.dart';
import '../services/notify.dart';
import '../services/settings.dart';
import 'common.dart';
import 'majlis.dart';
import 'majlis_room.dart';

int _now() => DateTime.now().millisecondsSinceEpoch;
const _red = Color(0xFFC62828);
const _amber = Color(0xFFE0A526);

/// Sets the phone's reminders ten minutes before each circle I belong to.
void syncMajlisReminders() {
  final st = MajlisStore.I;
  Notify.syncMajlis([
    for (final h in st.list)
      if (st.roleIn(h) != Role.guest)
        for (final c in h.clock) ((c['h'] as num).toInt(), (c['m'] as num).toInt(), h.name),
  ]);
}

/// The rules of the circles: read once and accepted before the first entry.
Future<bool> ensureRules(BuildContext context) async {
  final st = MajlisStore.I;
  if (st.rulesOk) return true;
  const rules = [
    'المجلس للقرآن: تسميعًا ومراجعةً وتعليمًا، ولا يُتحدَّث فيه بغير ذلك.',
    'الاحترام واجب مع الشيخ والمشرف وسائر الأعضاء.',
    'لا تُتبادل الأرقام ولا الحسابات الخاصة، ولا يُطلب التواصل خارج التطبيق.',
    'الرجال في فرع الرجال والنساء في فرع النساء.',
    'اتصالات المراجعة والحلقات قد تُسجَّل ليراجعها الشيخ.',
    'من خالف أُوقف أو أُخرج من المحفظة.',
  ];
  final ok = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    isDismissible: false,
    builder: (ctx) => SafeArea(
      child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(20, 0, 20, 20), children: [
        Text(tr('قواعد المجلس'), textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 19)),
        const SizedBox(height: 8),
        for (var i = 0; i < rules.length; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              CircleAvatar(radius: 12, backgroundColor: kEmerald.withValues(alpha: 0.12), child: Text(ar(i + 1), style: const TextStyle(fontSize: 12, color: kEmerald, fontWeight: FontWeight.w700))),
              const SizedBox(width: 10),
              Expanded(child: Text(tr(rules[i]), style: const TextStyle(height: 1.7))),
            ]),
          ),
        const SizedBox(height: 12),
        FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50), backgroundColor: kEmerald),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('أوافق'))),
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('رجوع'))),
      ]),
    ),
  );
  if (ok == true) st.acceptRules();
  return ok == true;
}

Color juzColor(int v) => switch (v) { 1 => _red, 2 => _amber, 3 => kEmerald, _ => Colors.transparent };

/// The thirty juz as squares: green mastered, yellow fair, red weak. The sheikh taps to change one.
class JuzMap extends StatelessWidget {
  final Member m;
  final VoidCallback? onChanged;
  const JuzMap({super.key, required this.m, this.onChanged});
  @override
  Widget build(BuildContext context) {
    final map = m.map;
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(children: [
        GridView.count(
          crossAxisCount: 10,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 5,
          crossAxisSpacing: 5,
          children: [
            for (var i = 0; i < 30; i++)
              GestureDetector(
                onTap: onChanged == null
                    ? null
                    : () {
                        map[i] = (map[i] + 1) % 4;
                        onChanged!();
                      },
                child: Container(
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                      color: map[i] == 0 ? cs.onSurface.withValues(alpha: 0.06) : juzColor(map[i]), borderRadius: BorderRadius.circular(7)),
                  child: Text(ar(i + 1), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: map[i] == 0 ? null : Colors.white)),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (final e in const [(3, 'متقن'), (2, 'متوسط'), (1, 'ضعيف')]) ...[
            Container(width: 11, height: 11, decoration: BoxDecoration(color: juzColor(e.$1), borderRadius: BorderRadius.circular(3))),
            const SizedBox(width: 4),
            Text(tr(e.$2), style: const TextStyle(fontSize: 11.5)),
            const SizedBox(width: 12),
          ],
          if (onChanged != null) Text(tr('اضغط الجزء لتغيّره'), style: const TextStyle(fontSize: 11.5, color: kGoldDeep)),
        ]),
      ]),
    );
  }
}

/// For the sheikh: who has not come for three days, with a way to write to each.
class AbsentCard extends StatelessWidget {
  final Halaqa h;
  const AbsentCard({super.key, required this.h});
  @override
  Widget build(BuildContext context) {
    final st = MajlisStore.I;
    final gone = h.members.where((m) => m.absent >= 3 && !m.frozen).toList()..sort((a, b) => b.absent - a.absent);
    if (gone.isEmpty) return const SizedBox.shrink();
    return GroupCard(title: 'غابوا ثلاثة أيام أو أكثر', children: [
      for (final m in gone.take(8))
        ListTile(
          leading: const Icon(Icons.notification_important_outlined, color: _red),
          title: Text(m.name),
          subtitle: Text('${tr('غائب منذ')} ${ar(m.absent)} ${tr('يوم')}', style: const TextStyle(fontSize: 12.5)),
          trailing: TextButton(
              onPressed: () async {
                if (!st.mayPm(h)) {
                  toast(context, 'لا يمكن: المراسلة الخاصة مقفلة، اكتب له في المنتدى');
                  return;
                }
                final v = await askText(context, '${tr('رسالة خاصة إلى')} ${m.name}', initial: tr('افتقدناك في الحلقة، عسى المانع خيرًا.'), lines: 3, ok: 'إرسال');
                if (v == null || v.isEmpty || !context.mounted) return;
                st.send(h, 't', v, to: m.number);
                toast(context, 'أُرسلت إليه رسالة خاصة');
              },
              child: Text(tr('راسله'))),
        ),
    ]);
  }
}

/// The week's most committed students.
class HonourScreen extends StatelessWidget {
  final Halaqa h;
  const HonourScreen({super.key, required this.h});
  @override
  Widget build(BuildContext context) {
    final list = [...h.members]..sort((a, b) => b.week != a.week ? b.week - a.week : (b.streak != a.streak ? b.streak - a.streak : b.minutes - a.minutes));
    return Scaffold(
      appBar: AppBar(title: Text(tr('لوحة الشرف'))),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: [
        Text(tr('أكثر الطلاب التزامًا هذا الأسبوع'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 13)),
        const SizedBox(height: 10),
        if (list.isEmpty) Padding(padding: const EdgeInsets.all(30), child: Text(tr('لا أعضاء بعد.'), textAlign: TextAlign.center)),
        for (var i = 0; i < list.length; i++)
          Card(
            elevation: 0,
            color: i == 0 ? kGold.withValues(alpha: 0.2) : null,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: ListTile(
              leading: CircleAvatar(
                  backgroundColor: i < 3 ? kGold : kEmerald.withValues(alpha: 0.1),
                  child: i < 3 ? Icon(Icons.emoji_events_rounded, color: i == 0 ? Colors.black : Colors.white, size: 20) : Text(ar(i + 1), style: const TextStyle(fontWeight: FontWeight.w700))),
              title: Text(list[i].name, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('${tr('حضر')} ${ar(list[i].week)}/٧ • ${tr('متتالية')} ${ar(list[i].streak)} ${tr('يوم')} • ${ar(list[i].minutes)} ${tr('دقيقة')}',
                  style: const TextStyle(fontSize: 12.5)),
            ),
          ),
      ]),
    );
  }
}

Map<String, List<int>>? _alike;

/// Ayahs that open with the same three words as another ayah.
List<int> _lookAlikes(List<int> pool) {
  final q = QuranData.I;
  final m = _alike ??= () {
    final x = <String, List<int>>{};
    for (var g = 0; g < q.ayahs.length; g++) {
      final w = q.cleanWords(g);
      if (w.length < 5) continue;
      (x[w.take(3).join(' ')] ??= []).add(g);
    }
    x.removeWhere((_, v) => v.length < 2);
    return x;
  }();
  final set = pool.toSet();
  return [for (final v in m.values) for (final g in v) if (set.contains(g)) g];
}

/// The sheikh's test: the app picks ayahs from what the student memorized, he recites each from
/// its opening, and the sheikh marks him right or wrong. The grade goes to the student's page.
class TestScreen extends StatefulWidget {
  final Halaqa h;
  final Member m;
  final bool alike;
  const TestScreen({super.key, required this.h, required this.m, this.alike = false});
  @override
  State<TestScreen> createState() => _TestScreenState();
}

class _TestScreenState extends State<TestScreen> {
  late final List<int> picks;
  final Map<int, bool> res = {};
  int i = 0;
  bool show = false;

  @override
  void initState() {
    super.initState();
    final q = QuranData.I;
    final map = widget.m.map;
    final juz = <int>{for (var j = 0; j < 30; j++) if (map[j] > 0) j + 1};
    var pool = <int>[for (final a in q.ayahs) if (juz.isEmpty || juz.contains(a.juz)) a.g];
    if (widget.alike) {
      final l = _lookAlikes(pool);
      if (l.length >= 5) pool = l;
    }
    pool.shuffle(math.Random());
    picks = pool.take(10).toList();
  }

  void _mark(bool ok) {
    res[picks[i]] = ok;
    if (i < picks.length - 1) {
      setState(() {
        i++;
        show = false;
      });
      return;
    }
    final right = res.values.where((v) => v).length;
    final grade = (right * 100 / picks.length).round();
    widget.m.tests.add({'t': _now(), 'kind': widget.alike ? 'alike' : 'test', 'n': picks.length, 'ok': right, 'grade': grade});
    MajlisStore.I.save();
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.fact_check_rounded, color: kEmerald, size: 40),
        title: Text('${tr('النتيجة')}: ${ar(grade)} ${tr('من')} ${ar(100)}'),
        content: Text('${tr('أصاب')} ${ar(right)} ${tr('من')} ${ar(picks.length)}. ${tr('حُفظت في صفحة الطالب.')}', textAlign: TextAlign.center),
        actions: [
          TextButton(
              onPressed: () {
                widget.m.grade = grade;
                MajlisStore.I.save();
                Navigator.pop(ctx);
                Navigator.pop(context);
              },
              child: Text(tr('اجعلها درجته'))),
          FilledButton(
              onPressed: () {
                Navigator.pop(ctx);
                Navigator.pop(context);
              },
              child: Text(tr('تم'))),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final q = QuranData.I;
    if (picks.isEmpty) return Scaffold(appBar: AppBar(), body: Center(child: Text(tr('لا آيات للاختبار.'))));
    final ay = q.ayahs[picks[i]];
    final words = ay.text.split(' ');
    final head = words.take(3).join(' ');
    return Scaffold(
      appBar: AppBar(title: Text('${widget.alike ? tr('اختبار المتشابهات') : tr('اختبار')} • ${widget.m.name}')),
      body: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(children: [
          LinearProgressIndicator(value: (i + 1) / picks.length, minHeight: 6, borderRadius: BorderRadius.circular(6)),
          const SizedBox(height: 8),
          Text('${ar(i + 1)} ${tr('من')} ${ar(picks.length)} • ${ay.ref} • ${tr('الجزء')} ${ar(ay.juz)}', style: const TextStyle(fontSize: 12.5, color: kGoldDeep)),
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(tr('يقرأ الطالب من قوله تعالى'), style: const TextStyle(fontSize: 13)),
                  const SizedBox(height: 14),
                  Text(show ? ay.text : '$head …',
                      textAlign: TextAlign.center, textDirection: TextDirection.rtl, style: TextStyle(fontFamily: quranFont(), fontSize: show ? 24 : 30, height: 2)),
                  const SizedBox(height: 10),
                  TextButton(onPressed: () => setState(() => show = !show), child: Text(show ? tr('أخفِ الآية') : tr('أظهر الآية للشيخ'))),
                ]),
              ),
            ),
          ),
          Row(children: [
            Expanded(
              child: FilledButton.icon(
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54), backgroundColor: _red),
                  onPressed: () => _mark(false),
                  icon: const Icon(Icons.close_rounded),
                  label: Text(tr('أخطأ'))),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54), backgroundColor: kEmerald),
                  onPressed: () => _mark(true),
                  icon: const Icon(Icons.check_rounded),
                  label: Text(tr('أصاب'))),
            ),
          ]),
        ]),
      ),
    );
  }
}

/// After a student recites: the sheikh's verdict from his ready phrases (which he may change),
/// a word of his own, and whether the mistakes are shown to everyone to learn from.
Future<Map<String, dynamic>?> askVerdict(BuildContext context, Halaqa h, String name, int mistakes) {
  String verdict = '';
  bool public = false;
  final note = TextEditingController();
  return showModalBottomSheet<Map<String, dynamic>>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(builder: (ctx, setS) {
      return SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(18, 0, 18, 16 + MediaQuery.of(ctx).viewInsets.bottom),
          child: ListView(shrinkWrap: true, children: [
            Text('${tr('بطاقة')} $name', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
            Text('${ar(mistakes)} ${tr('موضع خطأ')}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 12.5, color: kGoldDeep)),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final p in h.phrases)
                GestureDetector(
                  onLongPress: () async {
                    if (await askSure(ctx, 'حذف العبارة؟', body: p)) {
                      h.phrases.remove(p);
                      MajlisStore.I.save();
                      setS(() {});
                    }
                  },
                  child: ChoiceChip(label: Text(p), selected: verdict == p, onSelected: (_) => setS(() => verdict = verdict == p ? '' : p)),
                ),
              ActionChip(
                  avatar: const Icon(Icons.add_rounded, size: 18),
                  label: Text(tr('عبارة جديدة')),
                  onPressed: () async {
                    final v = await askText(ctx, 'عبارة تُحفظ لك', hint: tr('مثال: ما شاء الله، زادك الله حرصًا'));
                    if (v == null || v.isEmpty) return;
                    h.phrases.add(v);
                    MajlisStore.I.save();
                    setS(() => verdict = v);
                  }),
            ]),
            Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(tr('اضغط مطوّلًا على عبارة لحذفها'), style: const TextStyle(fontSize: 11.5))),
            const SizedBox(height: 8),
            TextField(controller: note, minLines: 1, maxLines: 3, decoration: InputDecoration(labelText: tr('كلمة من الشيخ (اختياري)'))),
            const SizedBox(height: 6),
            SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: public,
                title: Text(tr('أظهر الأخطاء للجميع ليتعلّموا')),
                subtitle: Text(public ? tr('تُنشر في المنتدى بلا اسم الطالب') : tr('تصل إلى الطالب وحده'), style: const TextStyle(fontSize: 12.5)),
                onChanged: (v) => setS(() => public = v)),
            FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50), backgroundColor: kEmerald),
                onPressed: () => Navigator.pop(ctx, {'verdict': verdict, 'note': note.text.trim(), 'public': public}),
                icon: const Icon(Icons.send_rounded),
                label: Text(tr('أرسل البطاقة'))),
          ]),
        ),
      );
    }),
  );
}

/// The follow-up notebook: every day's card, with what was recited, the mistakes and the sheikh's word.
class CardsScreen extends StatelessWidget {
  final Halaqa h;
  final String number;
  final String name;
  const CardsScreen({super.key, required this.h, required this.number, required this.name});
  @override
  Widget build(BuildContext context) {
    final list = h.reports.where((r) => r['to'] == number).toList();
    return Scaffold(
      appBar: AppBar(title: Text('${tr('بطاقات')} $name')),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 10, 16, 40), children: [
        if (list.isEmpty) Padding(padding: const EdgeInsets.all(30), child: Text(tr('لا بطاقات بعد. تُكتب البطاقة بعد كل تسميع على الشيخ.'), textAlign: TextAlign.center)),
        for (final r in list.reversed)
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () => showReport(context, r),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    const Icon(Icons.assignment_turned_in_rounded, color: kEmerald, size: 20),
                    const SizedBox(width: 8),
                    Expanded(child: Text('${tr('صفحة')} ${ar((r['page'] as num).toInt())}', style: const TextStyle(fontWeight: FontWeight.w700))),
                    Text(dateText((r['t'] as num).toInt()), style: const TextStyle(fontSize: 12)),
                  ]),
                  const SizedBox(height: 6),
                  Text((r['items'] as List).isEmpty ? tr('بلا أخطاء') : '${ar((r['items'] as List).length)} ${tr('موضع خطأ')}: ${(r['items'] as List).map((e) => (e as Map)['w']).join(' ، ')}',
                      maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, color: (r['items'] as List).isEmpty ? kEmerald : Colors.red.shade700)),
                  if ('${r['verdict'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('${r['verdict']}', style: const TextStyle(color: kGoldDeep, fontWeight: FontWeight.w700))),
                  if ('${r['note'] ?? ''}'.isNotEmpty) Text('${r['note']}', style: const TextStyle(height: 1.6)),
                ]),
              ),
            ),
          ),
      ]),
    );
  }
}

/// Old pages come back before they are forgotten: a week, two weeks, then a month after reciting them.
class ReviewDueCard extends StatelessWidget {
  final Halaqa h;
  final String number;
  const ReviewDueCard({super.key, required this.h, required this.number});
  @override
  Widget build(BuildContext context) {
    final last = <int, int>{};
    for (final r in h.reports) {
      if (r['to'] == number) last[(r['page'] as num).toInt()] = (r['t'] as num).toInt();
    }
    final due = <int>[];
    last.forEach((page, t) {
      final d = ((_now() - t) / 86400000).floor();
      if (d == 7 || d == 8 || d == 14 || d == 15 || (d >= 30 && d % 30 < 2)) due.add(page);
    });
    if (due.isEmpty) return const SizedBox.shrink();
    due.sort();
    return GroupCard(title: 'مراجعة اليوم', children: [
      ListTile(
        leading: const Icon(Icons.history_rounded, color: kGoldDeep),
        title: Text('${tr('راجع')} ${tr(due.length == 1 ? 'صفحة' : 'الصفحات')} ${due.map(ar).join('، ')}'),
        subtitle: Text(tr('سمّعتَها من قبل، وحان وقت مراجعتها حتى لا تُنسى'), style: const TextStyle(fontSize: 12.5)),
      ),
    ]);
  }
}

/// The sheikh's lessons (Quran, tajweed, teaching), each with its title. A recorded lesson stays
/// a month, and whoever downloads it keeps it on his phone.
class LessonsScreen extends StatefulWidget {
  final Halaqa? h;
  const LessonsScreen({super.key, this.h});
  @override
  State<LessonsScreen> createState() => _LessonsScreenState();
}

class _LessonsScreenState extends State<LessonsScreen> {
  MajlisStore get st => MajlisStore.I;

  Future<void> _add(Halaqa h, {bool public = false}) async {
    var kind = 'قرآن';
    final title = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(public ? tr('درس عام لجميع المحافظ') : tr('درس جديد')),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            Pills<String>(values: const ['قرآن', 'تجويد', 'تعليم'], selected: kind, label: tr, onChanged: (v) => setD(() => kind = v)),
            const SizedBox(height: 10),
            TextField(controller: title, autofocus: true, decoration: InputDecoration(labelText: tr('عنوان الدرس'), hintText: tr('مثال: أحكام النون الساكنة'))),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('إلغاء'))),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('إضافة'))),
          ],
        ),
      ),
    );
    if (ok != true || title.text.trim().isEmpty) return;
    h.lessons.add({'id': 'l${_now()}', 'title': title.text.trim(), 'kind': kind, 't': _now(), 'pub': public, 'by': h.sheikh});
    if (public) h.publicOnce = false;
    st.send(h, 'a', '${tr(public ? 'درس عام' : 'درس جديد')}: ${title.text.trim()}');
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final h = widget.h;
    final isDev = st.dev && st.viewAs == Role.dev;
    final teacher = h != null && st.isTeacher(h);
    final rows = <(Halaqa, Map<String, dynamic>)>[
      for (final x in st.list)
        for (final l in x.lessons)
          if (h == null ? l['pub'] == true : (x == h || l['pub'] == true)) (x, l)
    ]..sort((a, b) => ((b.$2['t'] as num) - (a.$2['t'] as num)).toInt());
    return Scaffold(
      appBar: AppBar(title: Text(h == null ? tr('الدروس العامة') : tr('الدروس'))),
      floatingActionButton: teacher
          ? FloatingActionButton.extended(
              backgroundColor: kEmerald, foregroundColor: Colors.white, onPressed: () => _add(h!), icon: const Icon(Icons.add_rounded), label: Text(tr('درس جديد')))
          : null,
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 100), children: [
        Padding(
            padding: const EdgeInsets.fromLTRB(6, 0, 6, 8),
            child: Text(tr('تسجيل الدرس يبقى شهرًا ثم يُحذف، ومن حمّله بقي في جواله.'), style: const TextStyle(fontSize: 12.5))),
        if (h != null && teacher && h.publicOnce)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48), backgroundColor: kGold, foregroundColor: Colors.black),
                onPressed: () => _add(h!, public: true),
                icon: const Icon(Icons.campaign_rounded),
                label: Text(tr('أذِن لك المطوّر بدرس عام واحد • ابدأه'))),
          ),
        if (rows.isEmpty) Padding(padding: const EdgeInsets.all(30), child: Text(tr('لا دروس بعد.'), textAlign: TextAlign.center)),
        for (final e in rows)
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: ListTile(
              leading: const Icon(Icons.play_lesson_outlined, color: kGoldDeep),
              title: Row(children: [
                Flexible(child: Text('${e.$2['title']}', overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700))),
                Tag('${e.$2['kind']}', kEmerald),
                if (e.$2['pub'] == true) const Tag('عام', kGoldDeep),
              ]),
              subtitle: Text('${e.$2['by'] ?? e.$1.sheikh} • ${e.$1.name} • ${dateText((e.$2['t'] as num).toInt())}', style: const TextStyle(fontSize: 12)),
              trailing: PopupMenuButton<String>(
                onSelected: (v) {
                  if (v == 'play') showSoon(context, title: tr('تسجيل الدرس'));
                  if (v == 'pub') e.$2['pub'] = e.$2['pub'] != true;
                  if (v == 'del') e.$1.lessons.remove(e.$2);
                  if (v != 'play') {
                    st.save();
                    setState(() {});
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem(value: 'play', child: Text(tr('استمع أو حمّل'))),
                  if (isDev) PopupMenuItem(value: 'pub', child: Text(e.$2['pub'] == true ? tr('إلغاء نشره للجميع') : tr('انشره لجميع المشتركين'))),
                  if (isDev || (teacher && e.$1 == h)) PopupMenuItem(value: 'del', child: Text(tr('حذف'))),
                ],
              ),
            ),
          ),
      ]),
    );
  }
}

/// A review call between two students: recorded, for reciting only, and no longer than the sheikh allowed.
void showReviewCall(BuildContext context, Halaqa h, Member m) {
  showModalBottomSheet(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('${tr('مراجعة مع')} ${m.name}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
          const SizedBox(height: 10),
          for (final (IconData i, String t) in [
            (Icons.fiber_manual_record_rounded, 'هذا الاتصال مسجَّل، ويسمعه الشيخ خلال يوم ثم يُحذف'),
            (Icons.menu_book_rounded, 'للتسميع والمراجعة فقط، ولا حديث في غير ذلك'),
            (Icons.timer_outlined, 'المدة التي حدّدها الشيخ: ${ar(h.reviewMins)} دقيقة ثم ينتهي الاتصال'),
          ])
            ListTile(dense: true, leading: Icon(i, color: i == Icons.fiber_manual_record_rounded ? _red : kGoldDeep), title: Text(tr(t), style: const TextStyle(height: 1.6))),
          const SizedBox(height: 8),
          FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50), backgroundColor: kEmerald),
              onPressed: () {
                Navigator.pop(ctx);
                showSoon(context, title: tr('اتصال المراجعة'));
              },
              icon: const Icon(Icons.call_rounded),
              label: Text(tr('ابدأ الاتصال'))),
        ]),
      ),
    ),
  );
}
