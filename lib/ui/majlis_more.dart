import 'package:flutter/material.dart' hide Icon, showModalBottomSheet, MaterialPageRoute;
import 'page_route.dart';
import 'glass_sheet.dart';
import 'package:share_plus/share_plus.dart';

import '../services/majlis_store.dart';
import '../services/settings.dart';
import 'common.dart';
import 'majlis.dart';
import 'majlis_cert.dart';
import 'majlis_plus.dart';

int _now() => DateTime.now().millisecondsSinceEpoch;
const _red = Color(0xFFC62828);

/// The circle's other tools, gathered in one tidy card under the session.
class HalaqaTools extends StatelessWidget {
  final Halaqa h;
  const HalaqaTools({super.key, required this.h});

  @override
  Widget build(BuildContext context) {
    final st = MajlisStore.I;
    final teacher = st.isTeacher(h);
    void go(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));
    final waiting = h.books.where((b) => b['state'] == null).length;
    final me = st.meIn(h);
    return GroupCard(title: 'أدوات المحفظة', children: [
      if (!teacher && me != null)
        GroupTile(
            icon: Sf.style_outlined,
            color: kEmerald,
            title: tr('بطاقاتي اليومية'),
            subtitle: '${tr('أيام متتالية')}: ${ar(me.streak)}${h.kids ? ' • ${tr('نجومي')}: ${ar(me.stars)}' : ''}',
            onTap: () => go(CardsScreen(h: h, number: me.number, name: me.name))),
      GroupTile(icon: Sf.military_tech_outlined, color: kGoldDeep, title: tr('لوحة الشرف'), subtitle: tr('أكثر الطلاب التزامًا هذا الأسبوع'), onTap: () => go(HonourScreen(h: h))),
      GroupTile(
          icon: Sf.play_lesson_outlined,
          color: kEmerald,
          title: tr('الدروس'),
          subtitle: h.lessons.isEmpty ? tr('قرآن وتجويد وتعليم') : '${h.lessons.last['title']}',
          onTap: () => go(LessonsScreen(h: h))),
      GroupTile(
          icon: Sf.workspace_premium_outlined,
          color: kGoldDeep,
          title: tr('الشهادات'),
          subtitle: teacher ? '${ar(h.certs.length)} ${tr('شهادة صادرة')}' : tr('شهاداتي، والتحقق من شهادة'),
          onTap: () => go(CertsScreen(h: h))),
      GroupTile(
          icon: Sf.account_tree_outlined,
          color: kEmerald,
          title: h.women ? tr('سند المعلّمة وإجازتها') : tr('سند الشيخ وإجازته'),
          subtitle: h.sanad.isEmpty ? tr('لم يُكتب بعد') : h.sanad.split('\n').first,
          onTap: () => go(SanadScreen(h: h))),
      GroupTile(
          icon: Sf.emoji_events_outlined,
          color: kGoldDeep,
          title: tr('المسابقات'),
          subtitle: h.comps.isEmpty ? tr('لا مسابقة الآن') : '${h.comps.last['title']}',
          onTap: () => go(CompsScreen(h: h))),
      GroupTile(
          icon: Sf.event_available_outlined,
          color: kEmerald,
          title: tr('موعد خاص مع الشيخ'),
          subtitle: teacher ? (waiting > 0 ? '${ar(waiting)} ${tr('طلب ينتظر')}' : tr('لا طلبات')) : tr('احجز وقتًا للتسميع وحدك'),
          onTap: () => go(BookingsScreen(h: h))),
      if (teacher)
        GroupTile(
            icon: Sf.draw_outlined,
            color: kEmerald,
            title: tr('توقيع الشيخ'),
            subtitle: h.sig.isEmpty ? tr('لم يوقّع بعد') : tr('محفوظ، ويظهر على الشهادات'),
            onTap: () => go(SignatureScreen(h: h))),
    ]);
  }
}

/// What the sheikh set for me, shown to the student on the circle's first page.
class MyWirdCard extends StatelessWidget {
  final Halaqa h;
  final Member m;
  const MyWirdCard({super.key, required this.h, required this.m});
  @override
  Widget build(BuildContext context) {
    if (m.wird.isEmpty && m.plan.isEmpty) return const SizedBox.shrink();
    return GroupCard(title: 'وِردي وخطتي من الشيخ', children: [
      if (m.wird.isNotEmpty)
        ListTile(
          leading: Icon(m.wirdDone ? Sf.check_circle_rounded : Sf.bookmark_outline_rounded, color: m.wirdDone ? kEmerald : kGoldDeep),
          title: Text(m.wird, style: const TextStyle(height: 1.6)),
          subtitle: Text(m.wirdDone ? tr('أقرّ الشيخ أنك أتممته') : tr('سمّعه في الحلقة، أو سجّله بصوتك وأرسله للشيخ من المنتدى (زر القفل)'), style: const TextStyle(fontSize: 12)),
        ),
      for (final p in m.plan)
        ListTile(
          dense: true,
          leading: Icon(p['done'] == true ? Sf.check_box_rounded : Sf.check_box_outline_blank_rounded, color: p['done'] == true ? kEmerald : null),
          title: Text('${p['x']}'),
        ),
    ]);
  }
}

/// For the sheikh, inside a student's page: his wird, his plan, his certificates, and the report for his family.
class StudentTools extends StatefulWidget {
  final Halaqa h;
  final Member m;
  const StudentTools({super.key, required this.h, required this.m});
  @override
  State<StudentTools> createState() => _StudentToolsState();
}

class _StudentToolsState extends State<StudentTools> {
  Halaqa get h => widget.h;
  Member get m => widget.m;

  void up(VoidCallback f) {
    f();
    MajlisStore.I.save();
    setState(() {});
  }

  String _report() {
    const levels = ['لم يُقيَّم', 'ضعيف', 'متوسط', 'جيد', 'متقن'];
    final done = m.plan.where((p) => p['done'] == true).length;
    final certs = h.certs.where((c) => c['n'] == m.number).length;
    return [
      'تقرير الشهر • ${h.name}',
      'الطالب: ${m.name} (${m.number})',
      '${h.women ? 'المعلّمة' : 'الشيخ'}: ${h.sheikh}',
      '',
      'الحضور: ${ar(m.days.length)} يومًا، منها ${ar(m.week)} في آخر سبعة أيام',
      'دقائق الحلقات: ${ar(m.minutes)}',
      if (m.grade >= 0) 'الدرجة: ${ar(m.grade)} من ${ar(100)}',
      'الإتقان: ${levels[m.mastery.clamp(0, 4)]} • التجويد: ${levels[m.tajweed.clamp(0, 4)]}',
      if (m.memorized.isNotEmpty) 'الحفظ: ${m.memorized}',
      if (m.wird.isNotEmpty) 'الوِرد الحالي: ${m.wird}${m.wirdDone ? ' (أتمّه)' : ''}',
      if (m.plan.isNotEmpty) 'خطة الحفظ: ${ar(done)} من ${ar(m.plan.length)}',
      if (certs > 0) 'الشهادات: ${ar(certs)}',
      '',
      'مقرأة الحفاظ • تبيان القرآن',
    ].join('\n');
  }

  @override
  Widget build(BuildContext context) {
    void go(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w)).then((_) {
          if (mounted) setState(() {});
        });
    return Column(children: [
      GroupCard(title: 'الوِرد وخطة الحفظ', children: [
        GroupTile(
            icon: Sf.bookmark_outline_rounded,
            color: kGoldDeep,
            title: tr('وِرده الحالي'),
            subtitle: m.wird.isEmpty ? tr('لم يُحدَّد') : m.wird,
            onTap: () async {
              final v = await askText(context, 'ما يحفظه الآن', initial: m.wird, hint: tr('مثال: من صفحة 105 إلى 107'), lines: 3);
              if (v != null) {
                up(() {
                  m.wird = v;
                  m.wirdDone = false;
                });
              }
            }),
        if (m.wird.isNotEmpty)
          SwitchListTile(value: m.wirdDone, title: Text(tr('أتمّ وِرده (يقرّه الشيخ وحده)')), onChanged: (v) => up(() => m.wirdDone = v)),
        for (final p in m.plan)
          CheckboxListTile(
            dense: true,
            value: p['done'] == true,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text('${p['x']}'),
            secondary: IconButton(icon: const Icon(Sf.close_rounded, size: 18), onPressed: () => up(() => m.plan.remove(p))),
            onChanged: (v) => up(() => p['done'] = v == true),
          ),
        ListTile(
            leading: const Icon(Sf.add_rounded, color: kEmerald),
            title: Text(tr('أضف خطوة إلى خطة الحفظ')),
            onTap: () async {
              final v = await askText(context, 'خطوة في الخطة', hint: tr('مثال: جزء عمّ في شهر'));
              if (v != null && v.isNotEmpty) up(() => m.plan.add({'x': v, 'done': false}));
            }),
      ]),
      GroupCard(title: 'الشهادات والتقارير', children: [
        GroupTile(icon: Sf.workspace_premium_outlined, color: kGoldDeep, title: tr('إصدار شهادة له'), subtitle: tr('باسم الشيخ وتوقيعه، ولها رقم ورمز للتحقق'), onTap: () => go(IssueCertScreen(h: h, m: m))),
        GroupTile(icon: Sf.badge_outlined, color: kEmerald, title: tr('صفحته كما يراها الناس'), subtitle: tr('تُفتح بعد مسح رمز الشهادة'), onTap: () => go(StudentProfileScreen(h: h, m: m))),
        GroupTile(icon: Sf.family_restroom_rounded, color: kGoldDeep, title: tr('تقرير الشهر لوليّ الأمر'), subtitle: tr('الحضور والدرجات والحفظ في رسالة تُرسل'), onTap: () => Share.share(_report())),
      ]),
    ]);
  }
}

class CertsScreen extends StatelessWidget {
  final Halaqa h;
  const CertsScreen({super.key, required this.h});
  @override
  Widget build(BuildContext context) {
    final st = MajlisStore.I;
    final teacher = st.isTeacher(h);
    final list = teacher ? h.certs : h.certs.where((c) => c['n'] == st.myNumber).toList();
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('الشهادات')), actions: [
        BarIcon(tooltip: tr('تحقق من شهادة'), icon: const Icon(Sf.qr_code_scanner_rounded), onPressed: () => verifyCert(context)),
      ]),
      body: ListView(padding: barPad(context, const EdgeInsets.only(top: 8, bottom: 40)), children: [
        if (teacher)
          Padding(
              padding: const EdgeInsets.fromLTRB(22, 6, 22, 6),
              child: Text(tr('لإصدار شهادة افتح صفحة الطالب من «الأعضاء» ثم «إصدار شهادة له».'), style: const TextStyle(fontSize: 12.5, height: 1.6))),
        if (list.isEmpty) Padding(padding: const EdgeInsets.all(30), child: Text(tr('لا شهادات بعد.'), textAlign: TextAlign.center)),
        for (final c in list.reversed)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Material(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(18),
              child: ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                leading: const Icon(Sf.workspace_premium_rounded, color: kGoldDeep, size: 30),
                title: Text('${c['title']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('${c['name']} • ${c['no']} • ${dateText((c['t'] as num).toInt())}', style: const TextStyle(fontSize: 12)),
                trailing: const FwdIcon(),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CertScreen(h: h, c: c))),
              ),
            ),
          ),
      ]),
    );
  }
}

/// The sheikh's chain and his ijazah. Its photo shows only if he added one.
class SanadScreen extends StatefulWidget {
  final Halaqa h;
  const SanadScreen({super.key, required this.h});
  @override
  State<SanadScreen> createState() => _SanadScreenState();
}

class _SanadScreenState extends State<SanadScreen> {
  @override
  Widget build(BuildContext context) {
    final h = widget.h;
    final teacher = MajlisStore.I.isTeacher(h);
    return Scaffold(
      appBar: GlassAppBar(title: Text(h.women ? tr('سند المعلّمة وإجازتها') : tr('سند الشيخ وإجازته'))),
      body: ListView(padding: barPad(context, const EdgeInsets.only(bottom: 40)), children: [
        GroupCard(children: [
          GroupTile(icon: Sf.person_rounded, color: kEmeraldDark, title: h.sheikh, subtitle: h.name, trailing: const SizedBox.shrink()),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Text(h.sanad.isEmpty ? tr('لم يُكتب السند بعد.') : h.sanad, style: const TextStyle(height: 1.9, fontSize: 15.5)),
          ),
        ]),
        if (teacher)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Column(children: [
              FilledButton.icon(
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                  onPressed: () async {
                    final v = await askText(context, 'السند والإجازة', initial: h.sanad, lines: 8, hint: tr('قرأ على الشيخ فلان، وهو على فلان…'));
                    if (v == null) return;
                    h.sanad = v;
                    MajlisStore.I.save();
                    setState(() {});
                  },
                  icon: const Icon(Sf.edit_outlined),
                  label: Text(tr('اكتب السند'))),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                  onPressed: () => showSoon(context, title: tr('صورة الإجازة')),
                  icon: const Icon(Sf.add_photo_alternate_outlined),
                  label: Text(tr('أضف صورة الإجازة'))),
            ]),
          ),
      ]),
    );
  }
}

/// Weekly memorizing competitions: the sheikh gives the points, and everyone sees who leads.
class CompsScreen extends StatefulWidget {
  final Halaqa h;
  const CompsScreen({super.key, required this.h});
  @override
  State<CompsScreen> createState() => _CompsScreenState();
}

class _CompsScreenState extends State<CompsScreen> {
  Halaqa get h => widget.h;
  void up(VoidCallback f) {
    f();
    MajlisStore.I.save();
    setState(() {});
  }

  void _open(Map<String, dynamic> c) {
    final teacher = MajlisStore.I.isTeacher(h);
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setS) {
        final pts = Map<String, dynamic>.from(c['pts'] as Map? ?? {});
        int of(Member m) => (pts[m.number] as num?)?.toInt() ?? 0;
        final rank = [...h.members]..sort((a, b) => of(b) - of(a));
        void give(Member m, int d) {
          pts[m.number] = (of(m) + d).clamp(0, 100000);
          c['pts'] = pts;
          MajlisStore.I.save();
          setS(() {});
        }

        return SafeArea(
          child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(16, 0, 16, 20), children: [
            Text('${c['title']}', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
            if ('${c['prize'] ?? ''}'.isNotEmpty) Text('${tr('الجائزة')}: ${c['prize']}', textAlign: TextAlign.center, style: const TextStyle(color: kGoldDeep)),
            const SizedBox(height: 8),
            for (var i = 0; i < rank.length; i++)
              ListTile(
                leading: CircleAvatar(
                    radius: 17,
                    backgroundColor: i == 0 ? kGold : (i < 3 ? kGold.withValues(alpha: 0.3) : kEmerald.withValues(alpha: 0.1)),
                    child: Text(ar(i + 1), style: TextStyle(fontWeight: FontWeight.w700, color: i == 0 ? Colors.black : null))),
                title: Text(rank[i].name),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (teacher && c['open'] != false) IconButton(icon: const Icon(Sf.remove_circle_outline_rounded), onPressed: () => give(rank[i], -1)),
                  Text('${ar(of(rank[i]))} ${tr('نقطة')}', style: const TextStyle(fontWeight: FontWeight.w700)),
                  if (teacher && c['open'] != false) IconButton(icon: const Icon(Sf.add_circle_rounded, color: kEmerald), onPressed: () => give(rank[i], 1)),
                ]),
              ),
            if (teacher)
              TextButton(
                  onPressed: () {
                    c['open'] = c['open'] == false;
                    MajlisStore.I.save();
                    setS(() {});
                    setState(() {});
                  },
                  child: Text(c['open'] == false ? tr('إعادة فتح المسابقة') : tr('إنهاء المسابقة وإعلان النتيجة'))),
          ]),
        );
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final teacher = MajlisStore.I.isTeacher(h);
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('المسابقات'))),
      floatingActionButton: teacher
          ? FloatingActionButton.extended(
              backgroundColor: kEmerald,
              foregroundColor: Colors.white,
              onPressed: () async {
                final t = await askText(context, 'مسابقة جديدة', hint: tr('مثال: مسابقة حفظ سورة الملك'), ok: 'التالي');
                if (t == null || t.isEmpty || !mounted) return;
                final p = await askText(context, 'الجائزة (اختياري)');
                up(() => h.comps.add({'id': 'k${_now()}', 'title': t, 'prize': p ?? '', 't': _now(), 'open': true, 'pts': <String, dynamic>{}}));
                MajlisStore.I.send(h, 'a', '${tr('مسابقة جديدة')}: $t');
              },
              icon: const Icon(Sf.add_rounded),
              label: Text(tr('مسابقة جديدة')))
          : null,
      body: ListView(padding: barPad(context, const EdgeInsets.fromLTRB(16, 10, 16, 100)), children: [
        if (h.comps.isEmpty) Padding(padding: const EdgeInsets.all(30), child: Text(tr('لا مسابقة الآن.'), textAlign: TextAlign.center)),
        for (final c in h.comps.reversed)
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: ListTile(
              leading: const Icon(Sf.emoji_events_rounded, color: kGoldDeep),
              title: Row(children: [
                Flexible(child: Text('${c['title']}', overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700))),
                Tag(c['open'] == false ? 'انتهت' : 'جارية', c['open'] == false ? _red : kEmerald),
              ]),
              subtitle: Text(dateText((c['t'] as num).toInt()), style: const TextStyle(fontSize: 12)),
              trailing: teacher
                  ? IconButton(
                      icon: const Icon(Sf.delete_outline_rounded),
                      onPressed: () async {
                        if (await askSure(context, 'حذف المسابقة؟')) up(() => h.comps.remove(c));
                      })
                  : const FwdIcon(),
              onTap: () => _open(c),
            ),
          ),
      ]),
    );
  }
}

/// A student asks for a quarter of an hour alone with the sheikh; the sheikh accepts or declines.
class BookingsScreen extends StatefulWidget {
  final Halaqa h;
  const BookingsScreen({super.key, required this.h});
  @override
  State<BookingsScreen> createState() => _BookingsScreenState();
}

class _BookingsScreenState extends State<BookingsScreen> {
  Halaqa get h => widget.h;
  void up(VoidCallback f) {
    f();
    MajlisStore.I.save();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final st = MajlisStore.I;
    final teacher = st.isTeacher(h);
    final list = teacher ? h.books : h.books.where((b) => b['n'] == st.myNumber).toList();
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('موعد خاص مع الشيخ'))),
      floatingActionButton: teacher
          ? null
          : FloatingActionButton.extended(
              backgroundColor: kEmerald,
              foregroundColor: Colors.white,
              onPressed: () async {
                final t = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 20, minute: 0));
                if (t == null || !mounted) return;
                final d = await askText(context, 'اليوم وما تريد تسميعه', hint: tr('مثال: السبت، سورة يس'), ok: 'اطلب');
                if (d == null || !mounted) return;
                up(() => h.books.add({'n': st.myNumber, 'm': st.displayName(h), 'when': '${d.isEmpty ? '' : '$d • '}${t.format(context)}', 't': _now()}));
                toast(context, 'وصل طلبك إلى الشيخ');
              },
              icon: const Icon(Sf.add_rounded),
              label: Text(tr('اطلب موعدًا'))),
      body: ListView(padding: barPad(context, const EdgeInsets.fromLTRB(16, 10, 16, 100)), children: [
        Padding(
            padding: const EdgeInsets.fromLTRB(6, 0, 6, 8),
            child: Text(tr('ربع ساعة للتسميع على الشيخ وحدك، في وقت يوافق عليه.'), style: const TextStyle(fontSize: 12.5))),
        if (list.isEmpty) Padding(padding: const EdgeInsets.all(30), child: Text(tr('لا طلبات.'), textAlign: TextAlign.center)),
        for (final b in list.reversed)
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: ListTile(
              leading: const Icon(Sf.event_available_rounded, color: kGoldDeep),
              title: Row(children: [
                Flexible(child: Text('${b['when']}', overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600))),
                if (b['state'] == 'ok') const Tag('مقبول', kEmerald),
                if (b['state'] == 'no') const Tag('اعتُذر عنه', _red),
                if (b['state'] == null) const Tag('ينتظر', kGoldDeep),
              ]),
              subtitle: Text('${b['m']} • ${agoText((b['t'] as num).toInt())}', style: const TextStyle(fontSize: 12)),
              trailing: teacher && b['state'] == null
                  ? Row(mainAxisSize: MainAxisSize.min, children: [
                      IconButton(icon: const Icon(Sf.close_rounded, color: _red), onPressed: () => up(() => b['state'] = 'no')),
                      IconButton(
                          icon: const Icon(Sf.check_circle_rounded, color: kEmerald),
                          onPressed: () {
                            up(() => b['state'] = 'ok');
                            st.send(h, 't', '${tr('قُبل موعدك الخاص')}: ${b['when']}', to: '${b['n']}');
                          }),
                    ])
                  : null,
            ),
          ),
      ]),
    );
  }
}
