
import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart' hide Icon, showModalBottomSheet, MaterialPageRoute;
import 'page_route.dart';
import 'glass_sheet.dart';

import '../services/majlis_cloud.dart';
import '../services/majlis_store.dart';
import '../services/settings.dart';
import '../services/cloud.dart';
import 'browse_kit.dart' show BellMark, BigHead, HeadedList, barRoom, brownOf, softInk, SoftCard, TintSquare;
import 'notices.dart';
import 'common.dart';
import 'durar_account.dart' show SignInPane;
import 'majlis_intro.dart';
import 'majlis_cert.dart';
import 'majlis_pay.dart';
import 'majlis_plus.dart';
import 'majlis_room.dart';
import 'majlis_sheikhs.dart';

/// A small coloured word beside a name: who he is in the circle.
class RoleBadge extends StatelessWidget {
  final String role;
  final bool women;
  const RoleBadge(this.role, {super.key, this.women = false});
  @override
  Widget build(BuildContext context) {
    final (String t, Color c, IconData i) = switch (role) {
      'dev' => ('المطوّر', kEmerald, Sf.verified_rounded),
      'sheikh' => (women ? 'المعلّمة' : 'الشيخ', kGoldDeep, Sf.workspace_premium_rounded),
      'mod' => (women ? 'المشرفة' : 'المشرف', const Color(0xFF1565C0), Sf.shield_rounded),
      _ => ('', Colors.transparent, Sf.circle),
    };
    if (t.isEmpty) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsetsDirectional.only(start: 6),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(color: c.withValues(alpha: 0.13), borderRadius: BorderRadius.circular(8)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(i, size: 12, color: c),
        const SizedBox(width: 3),
        Text(tr(t), style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: c)),
      ]),
    );
  }
}

class Tag extends StatelessWidget {
  final String text;
  final Color color;
  const Tag(this.text, this.color, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsetsDirectional.only(start: 6),
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.13), borderRadius: BorderRadius.circular(8)),
        child: Text(tr(text), style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: color)),
      );
}

Future<String?> askText(BuildContext context, String title,
    {String hint = '', String initial = '', TextInputType? type, int lines = 1, String ok = 'حفظ'}) {
  final c = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (ctx) => GlassDialog(
      title: Text(tr(title)),
      content: TextField(
          controller: c, autofocus: true, keyboardType: type, maxLines: lines, minLines: 1, decoration: InputDecoration(hintText: hint)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('إلغاء'))),
        FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: Text(tr(ok))),
      ],
    ),
  );
}

Future<bool> askSure(BuildContext context, String title, {String? body, String ok = 'نعم'}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => GlassDialog(
      title: Text(tr(title)),
      content: body == null ? null : Text(tr(body)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('إلغاء'))),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr(ok))),
      ],
    ),
  );
  return r == true;
}

String agoText(int t) {
  final m = ((DateTime.now().millisecondsSinceEpoch - t) / 60000).floor();
  if (m < 1) return 'الآن';
  if (m < 60) return 'منذ ${ar(m)} د';
  if (m < 1440) return 'منذ ${ar(m ~/ 60)} س';
  return 'منذ ${ar(m ~/ 1440)} يوم';
}

String dateText(int t) {
  final d = DateTime.fromMillisecondsSinceEpoch(t);
  return '${ar(d.year)}/${ar(d.month)}/${ar(d.day)}';
}

class MajlisScreen extends StatefulWidget {
  /// One of the pages of «سمّع», beside its three sisters (asked 2027-01-02): the big name and the same top buttons
  /// in the same place ([acts]: the section's own), no way out at the top, and the small bar with the way back to the
  /// mushaf once the page is drawn down, as on «أخطائي». Its own three ways (the public lessons, checking a
  /// certificate, his account) stand inside the page, under its head.
  final bool inSamme;
  final List<(IconData, String, VoidCallback)>? acts;
  const MajlisScreen({super.key, this.inSamme = false, this.acts});
  @override
  State<MajlisScreen> createState() => _MajlisScreenState();
}

class _MajlisScreenState extends State<MajlisScreen> {
  int branch = 0;
  MajlisStore get st => MajlisStore.I;

  // how many of these are open as a page over the sections (the one that stands among the sections themselves, kept
  // there out of sight, is not counted: it is no opened page)
  static int _shown = 0;
  Route<dynamic>? _route;

  @override
  void initState() {
    super.initState();
    st.load().then((_) => syncMajlisReminders());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_route != null) return;
    final r = ModalRoute.of(context);
    if (r == null || r.isFirst) return;
    _route = r;
    majlisRoute = r;
    _shown++;
    scheduleMicrotask(() => majlisOpen.value = _shown > 0);
  }

  @override
  void dispose() {
    if (_route != null) {
      _shown--;
      if (identical(majlisRoute, _route)) majlisRoute = null;
      scheduleMicrotask(() => majlisOpen.value = _shown > 0);
    }
    super.dispose();
  }

  void _go(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));

  Future<void> _create() async {
    final name = TextEditingController();
    final sheikh = TextEditingController();
    var b = branch;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => GlassDialog(
          title: Text(tr('إنشاء محفظة')),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: name, decoration: InputDecoration(labelText: tr('اسم المحفظة (مثل: محفظة النور)'))),
              TextField(controller: sheikh, decoration: InputDecoration(labelText: tr('اسم الشيخ أو المعلّمة'))),
              const SizedBox(height: 14),
              Pills<int>(
                  values: const [0, 1],
                  selected: b,
                  label: (v) => v == 0 ? tr('فرع الرجال') : tr('فرع النساء'),
                  onChanged: (v) => setD(() => b = v)),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('إلغاء'))),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('إنشاء'))),
          ],
        ),
      ),
    );
    if (ok == true && name.text.trim().isNotEmpty) {
      st.add(Halaqa.make(name.text.trim(), sheikh.text.trim().isEmpty ? (b == 0 ? 'الشيخ' : 'المعلّمة') : sheikh.text.trim(), b));
      setState(() => branch = b);
    }
  }

  Future<void> _open(Halaqa h) async {
    if (st.roleIn(h) == Role.guest) {
      showJoin(context, h);
      return;
    }
    if (!await ensureRules(context) || !mounted) return;
    _go(HalaqaScreen(h: h));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([st, Cloud.I]),
      builder: (context, _) {
        final items = st.list.where((m) => m.branch == branch).toList();
        // «المقرأة» is entered with an account: until he signs in its page shows behind, dimmed and out
        // of reach, and the pane of signing in stands over it. Only the bar under it takes him elsewhere
        // (asked only once the accounts have started, so one who is signed in never sees it flash by)
        final gate = Cloud.I.ready && !Cloud.I.signedIn && !st.dev;
        if (widget.inSamme) return _inSamme(context, items, gate);
        if (!AppSettings.I.majIntro) {
          return Scaffold(
            appBar: GlassAppBar(title: Text(tr('مقرأة الحفاظ'))),
            body: MajlisIntro(onDone: () => setState(() => AppSettings.I.majIntro = true)),
          );
        }
        return Scaffold(
          // the short name of the tab itself: with the bell there are four marks beside it, and the long one was cut
          appBar: GlassAppBar(title: Text(tr('المقرأة')), actions: [
            BarIcon(tooltip: tr('الإشعارات'), icon: const BellMark(), onPressed: () => openNotices(context)),
            BarIcon(tooltip: tr('الدروس العامة'), icon: const Icon(Sf.play_lesson_outlined), onPressed: () => _go(const LessonsScreen())),
            BarIcon(tooltip: tr('تحقق من شهادة'), icon: const Icon(Sf.qr_code_scanner_rounded), onPressed: () => verifyCert(context)),
            BarIcon(tooltip: tr('حسابي'), icon: const Icon(Sf.person_outline_rounded), onPressed: () => _go(const MyMajlisScreen())),
          ]),
          floatingActionButton: st.dev && st.viewAs == Role.dev
              // the page runs under the floating bar, so its button stands over the bar by the bar's height
              ? Padding(
                  padding: EdgeInsets.only(bottom: math.max(0.0, MediaQuery.paddingOf(context).bottom - MediaQuery.viewPaddingOf(context).bottom)),
                  child: FloatingActionButton.extended(
                      onPressed: _create,
                      backgroundColor: kEmerald,
                      foregroundColor: Colors.white,
                      icon: const Icon(Sf.add_rounded),
                      label: Text(tr('إنشاء محفظة'))),
                )
              : null,
          body: Stack(children: [
           ListView(
            padding: barPad(context, const EdgeInsets.only(bottom: 110)),
            children: [
              Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 0), child: _head()),
              if (st.dev) _devBox(),
              const SizedBox(height: 14),
              Center(
                child: Pills<int>(
                    values: const [0, 1],
                    selected: branch,
                    label: (v) => v == 0 ? tr('فرع الرجال') : tr('فرع النساء'),
                    onChanged: (v) => setState(() => branch = v)),
              ),
              // the sheikhs between the phones: each his page, followers, posts, stars and seats
              Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: SheikhsSection(branch: branch)),
              // the circles kept on this phone (the developer's trials, and those already in one)
              if (st.dev || st.member) ...[
                const SizedBox(height: 12),
                if (items.isEmpty)
                  Padding(padding: const EdgeInsets.all(30), child: Text(tr('لا توجد محافظ في هذا الفرع بعد.'), textAlign: TextAlign.center)),
                for (final m in items) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 10), child: _card(m)),
              ],
            ],
           ),
           if (gate) ...[
             Positioned.fill(
               child: AbsorbPointer(
                 child: ClipRect(
                   child: Frost(
                     sigma: 3,
                     veil: true,
                     child: ColoredBox(color: Colors.black.withValues(alpha: isDark(context) ? 0.45 : 0.26)),
                   ),
                 ),
               ),
             ),
             Positioned(
               left: 0,
               right: 0,
               bottom: MediaQuery.paddingOf(context).bottom + 6,
               child: GlassSheet(
                 child: Padding(
                   padding: const EdgeInsets.fromLTRB(18, 20, 18, 16),
                   child: SignInPane(line: tr('سجّل دخولك لتدخل المقرأة: تتابع الشيوخ، وتحجز مقعدك، وتصلك ملاحظاتهم.')),
                 ),
               ),
             ),
           ],
          ]),
        );
      },
    );
  }

  /// The ways that stand at the top of the page where it is opened alone, here inside it: three of one measure.
  Widget _ways() {
    final dark = isDark(context);
    Widget one(IconData icon, Color c, String t, VoidCallback go) => Expanded(
          child: Semantics(
            button: true,
            label: tr(t),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: go,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      color: c.withValues(alpha: dark ? 0.24 : 0.12),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: c.withValues(alpha: dark ? 0.34 : 0.18)),
                    ),
                    alignment: Alignment.center,
                    child: Icon(icon, size: 26, color: dark ? Color.lerp(c, Colors.white, 0.35)! : c),
                  ),
                  const SizedBox(height: 7),
                  Text(tr(t), maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, height: 1.35)),
                ]),
              ),
            ),
          ),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        one(Sf.play_lesson_outlined, const Color(0xFF3478F6), 'الدروس العامة', () => _go(const LessonsScreen())),
        one(Sf.qr_code_scanner_rounded, const Color(0xFF2E9E5B), 'تحقق من شهادة', () => verifyCert(context)),
        one(Sf.person_outline_rounded, const Color(0xFF8A5E24), 'حسابي', () => _go(const MyMajlisScreen())),
      ]),
    );
  }

  /// The page among the pages of «سمّع».
  Widget _inSamme(BuildContext context, List<Halaqa> items, bool gate) {
    final acts = widget.acts ?? const <(IconData, String, VoidCallback)>[];
    if (!AppSettings.I.majIntro) {
      return Column(children: [
        SizedBox(height: 66, child: BigHead('المقرأة', actions: acts)),
        Expanded(child: MajlisIntro(onDone: () => setState(() => AppSettings.I.majIntro = true))),
      ]);
    }
    final make = st.dev && st.viewAs == Role.dev;
    return Stack(children: [
      HeadedList(
        padding: EdgeInsets.only(bottom: barRoom(context) + (make ? 70 : 0)),
        head: BigHead('المقرأة', actions: acts),
        children: [
          Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 0), child: _head()),
          _ways(),
          if (st.dev) _devBox(),
          const SizedBox(height: 14),
          Center(
            child: Pills<int>(
                values: const [0, 1],
                selected: branch,
                label: (v) => v == 0 ? tr('فرع الرجال') : tr('فرع النساء'),
                onChanged: (v) => setState(() => branch = v)),
          ),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: SheikhsSection(branch: branch)),
          if (st.dev || st.member) ...[
            const SizedBox(height: 12),
            if (items.isEmpty)
              Padding(padding: const EdgeInsets.all(30), child: Text(tr('لا توجد محافظ في هذا الفرع بعد.'), textAlign: TextAlign.center)),
            for (final m in items) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 10), child: _card(m)),
          ],
        ],
      ),
      if (make && !gate)
        PositionedDirectional(
          end: 16,
          bottom: MediaQuery.paddingOf(context).bottom + 14,
          child: FloatingActionButton.extended(
              heroTag: 'majlisMakeInSamme',
              onPressed: _create,
              backgroundColor: kEmerald,
              foregroundColor: Colors.white,
              icon: const Icon(Sf.add_rounded),
              label: Text(tr('إنشاء محفظة'))),
        ),
      if (gate) ...[
        Positioned.fill(
          child: AbsorbPointer(
            child: ClipRect(
              child: Frost(
                sigma: 3,
                veil: true,
                child: ColoredBox(color: Colors.black.withValues(alpha: isDark(context) ? 0.45 : 0.26)),
              ),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: MediaQuery.paddingOf(context).bottom + 6,
          child: GlassSheet(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 20, 18, 16),
              child: SignInPane(line: tr('سجّل دخولك لتدخل المقرأة: تتابع الشيوخ، وتحجز مقعدك، وتصلك ملاحظاتهم.')),
            ),
          ),
        ),
      ],
    ]);
  }

  /// The head of the page, light and in the app's own colour: what «المقرأة» is in a line, his number,
  /// and its way in four steps, each with its mark and colour.
  Widget _head() {
    final brown = brownOf(context);
    final soft = softInk(context);
    Widget step(IconData icon, Color tone, String t) => Expanded(
          child: Column(children: [
            TintSquare(icon, tone, size: 42),
            const SizedBox(height: 7),
            Text(t, textAlign: TextAlign.center, maxLines: 2, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, height: 1.45)),
          ]),
        );
    return SoftCard(
      tint: brown,
      radius: 26,
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr('سمِّع على شيخ متقن'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, height: 1.5)),
              Text(tr('حلقات صوتية في مواعيدها، ولكل طالب مقعده عند شيخه'), style: TextStyle(fontSize: 12.5, color: soft, height: 1.6)),
            ]),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
            decoration: BoxDecoration(color: brown.withValues(alpha: isDark(context) ? 0.22 : 0.12), borderRadius: BorderRadius.circular(20)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (st.dev) Padding(padding: const EdgeInsetsDirectional.only(end: 5), child: Icon(Sf.verified_rounded, color: brown, size: 15)),
              Text('${tr('رقمك')}: ${st.myNumber}', style: TextStyle(color: brown, fontWeight: FontWeight.w800, fontSize: 12.5)),
            ]),
          ),
        ]),
        const SizedBox(height: 16),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          step(Sf.person_search_rounded, const Color(0xFF3478F6), tr('اختر شيخك')),
          step(Sf.event_available_rounded, const Color(0xFFE08A1E), tr('احضر في الموعد')),
          step(Sf.mic_rounded, const Color(0xFFD0483F), tr('سمِّع عليه')),
          step(Sf.fact_check_rounded, const Color(0xFF2E9E5B), tr('تصلك ملاحظاته')),
        ]),
      ]),
    );
  }

  /// The developer's corner: the dashboard, and trying the circles as any role.
  Widget _devBox() {
    return GroupCard(title: 'خانة المطوّر', children: [
      GroupTile(
          icon: Sf.query_stats_rounded,
          color: kEmerald,
          title: tr('لوحة المطوّر'),
          subtitle: tr('المشتركون والقنوات والدخل والإحصاءات'),
          onTap: () => _go(const DevDashboard())),
      SwitchListTile(
          value: st.remoteOn,
          title: Text(tr('إظهار «المقرأة» للجميع'), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15.5)),
          subtitle: Text(tr('يظهر في التطبيق عند كل الناس، وإذا أخفيته بقي ظاهرًا لك وللمشتركين'), style: const TextStyle(fontSize: 12.5)),
          onChanged: (v) {
            st.setShownForAll(v);
            MajlisCloud.I.setShown(v);
          }),
      SwitchListTile(
          value: st.pmLocked,
          title: Text(tr('قفل الخاص على جميع الشيوخ'), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15.5)),
          subtitle: Text(tr('لا يراسل شيخٌ طلابه إلا في المنتدى • ولكل شيخ مفتاحه في إعدادات محفظته'), style: const TextStyle(fontSize: 12.5)),
          onChanged: st.setPmLocked),
      // the switches every phone obeys: subscribing open or closed, and the seats of all
      const MajlisDevSwitches(),
      GroupTile(
          icon: Sf.lock_outline_rounded,
          color: kGoldDeep,
          title: tr('إغلاق خانة المطوّر'),
          subtitle: tr('تُفتح من جديد بالضغط على رقم الإصدار 15 مرة ثم المفتاح'),
          onTap: () async {
            if (await askSure(context, 'إغلاق خانة المطوّر؟')) st.lock();
          }),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(tr('جرّب المقرأة بصفة'), style: const TextStyle(fontSize: 12.5)),
          const SizedBox(height: 8),
          Pills<Role>(
              values: Role.values,
              selected: st.viewAs,
              label: (r) => tr(roleName(r, woman: branch == 1)),
              onChanged: st.setView),
        ]),
      ),
    ]);
  }

  Widget _card(Halaqa m) {
    final cs = Theme.of(context).colorScheme;
    final staff = st.isStaff(m);
    return Material(
      color: cs.surface,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => _open(m),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(color: kEmerald.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(16)),
              child: Icon(m.branch == 0 ? Sf.mosque_rounded : Sf.local_library_rounded, color: kEmerald, size: 28),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Flexible(child: Text(m.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16.5))),
                  if (m.live) const Tag('قد بدأ', Color(0xFFC62828)),
                  if (staff && m.openFlags > 0) Tag('${ar(m.openFlags)} بلاغ', const Color(0xFFC62828)),
                  if (staff && m.newCount > 0) Tag('${ar(m.newCount)} جديد', kEmerald),
                ]),
                Text(m.sheikh, style: const TextStyle(fontSize: 13)),
                const SizedBox(height: 4),
                Text('${ar(m.members.length)} ${tr('من')} ${ar(m.capacity)} • ${m.times.isEmpty ? tr('لم يُحدَّد موعد') : m.times.first}',
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: kGoldDeep)),
              ]),
            ),
            Column(children: [
              Text('\$${m.price.toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              Text(tr('شهريًّا'), style: const TextStyle(fontSize: 11)),
            ]),
          ]),
        ),
      ),
    );
  }
}

/// What a visitor sees when he taps a circle: he signs in, subscribes, and (women) is verified.
void showJoin(BuildContext context, Halaqa h) {
  Widget step(int n, IconData i, String t, String s) => ListTile(
        contentPadding: EdgeInsets.zero,
        leading: CircleAvatar(
            radius: 17, backgroundColor: kEmerald.withValues(alpha: 0.12), child: Text(ar(n), style: const TextStyle(color: kEmerald, fontWeight: FontWeight.w700))),
        title: Text(tr(t), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
        subtitle: Text(tr(s), style: const TextStyle(fontSize: 12.5, height: 1.5)),
        trailing: Icon(i, color: kGoldDeep),
      );
  Widget sign(IconData i, String t) => OutlinedButton.icon(
      style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
      onPressed: () => showSoon(context, title: tr('الاشتراك في المقرأة')),
      icon: Icon(i),
      label: Text(tr(t)));
  showModalBottomSheet(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(20, 0, 20, 20), children: [
        Text(h.name, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 19)),
        Text('${h.sheikh} • ${h.women ? tr('فرع النساء') : tr('فرع الرجال')}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 13)),
        const SizedBox(height: 4),
        Text('${ar(h.members.length)} ${tr('من')} ${ar(h.capacity)} • ${h.times.isEmpty ? tr('لم يُحدَّد موعد') : h.times.first}',
            textAlign: TextAlign.center, style: const TextStyle(fontSize: 12.5, color: kGoldDeep)),
        const SizedBox(height: 8),
        step(1, Sf.login_rounded, 'سجّل الدخول', 'بحسابك في أبل أو جوجل، ويصير لك رقم خاص بك.'),
        if (MajlisCloud.I.showPay) step(2, Sf.workspace_premium_rounded, 'اشترك بـ ${MajlisCloud.I.priceText} شهريًّا', 'يتجدد الاشتراك كل شهر، وتلغيه متى شئت. ومن أراد دعم الشيخ اختار شهرًا أعلى ونال شارته.'),
        if (h.women) step(3, Sf.verified_user_rounded, 'التحقق', 'تتواصل معك المشرفة ثم تقبل دخولك إلى المحفظة.'),
        const SizedBox(height: 8),
        sign(Sf.apple, 'المتابعة بحساب أبل'),
        const SizedBox(height: 8),
        sign(Sf.g_mobiledata_rounded, 'المتابعة بحساب جوجل'),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: kGold.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(14)),
          child: Text(tr('الاشتراك يُفتح قريبًا بإذن الله.'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 12.5)),
        ),
      ]),
    ),
  );
}

/// My name in the circles, my number, and the people I blocked.
class MyMajlisScreen extends StatelessWidget {
  const MyMajlisScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final st = MajlisStore.I;
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('حسابي في المقرأة'))),
      body: ListenableBuilder(
        listenable: st,
        builder: (context, _) => ListView(children: [
          GroupCard(children: [
            GroupTile(
                icon: Sf.badge_outlined,
                color: kEmerald,
                title: tr('الاسم الظاهر'),
                subtitle: st.myName.isEmpty ? tr('لم يُكتب') : st.myName,
                onTap: () async {
                  final v = await askText(context, 'الاسم الظاهر', initial: st.myName);
                  if (v != null) st.setName(v);
                }),
            GroupTile(icon: Sf.tag_rounded, color: kGoldDeep, title: tr('رقمي'), subtitle: st.myNumber),
          ]),
          if (MajlisCloud.I.showPay) const MySubscriptionTile(),
          GroupCard(title: 'قائمة الحظر', children: [
            if (st.blocks.isEmpty)
              Padding(padding: const EdgeInsets.all(18), child: Text(tr('لم تحظر أحدًا.'), textAlign: TextAlign.center)),
            for (final b in st.blocks)
              ListTile(
                leading: const Icon(Sf.block_rounded, color: Color(0xFFC62828)),
                title: Text('${b['m']}'),
                subtitle: Text(dateText((b['t'] as num).toInt())),
                trailing: TextButton(onPressed: () => st.unblock('${b['n']}'), child: Text(tr('رفع الحظر'))),
              ),
          ]),
        ]),
      ),
    );
  }
}

/// For the developer alone: every subscriber in every circle, the money, and the numbers.
class DevDashboard extends StatefulWidget {
  const DevDashboard({super.key});
  @override
  State<DevDashboard> createState() => _DevDashboardState();
}

class _DevDashboardState extends State<DevDashboard> {
  String q = '';
  MajlisStore get st => MajlisStore.I;

  Widget _stat(String t, String v, IconData i) => Expanded(
        child: Container(
          margin: const EdgeInsets.all(4),
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
          decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(18)),
          child: Column(children: [
            Icon(i, color: kGoldDeep, size: 22),
            const SizedBox(height: 6),
            Text(v, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 19)),
            Text(tr(t), textAlign: TextAlign.center, style: const TextStyle(fontSize: 11.5)),
          ]),
        ),
      );

  Future<void> _addFree() async {
    Halaqa? h = st.list.isEmpty ? null : st.list.first;
    final name = TextEditingController();
    final number = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => GlassDialog(
          title: Text(tr('إدخال عضو مجانًا')),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (h != null)
                GlassPick<Halaqa>(wide: true, value: h!, items: [for (final x in st.list) (x, x.name)], onChanged: (v) => setD(() => h = v)),
              TextField(controller: number, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: tr('رقمه (سبعة أرقام)'))),
              TextField(controller: name, decoration: InputDecoration(labelText: tr('اسمه'))),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('إلغاء'))),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('إدخال'))),
          ],
        ),
      ),
    );
    final hh = h;
    if (ok != true || hh == null || !mounted) return;
    final n = number.text.trim();
    if (n.length != 7 || int.tryParse(n) == null) {
      toast(context, 'الرقم يجب أن يكون سبعة أرقام');
      return;
    }
    if (hh.member(n) != null) {
      toast(context, 'ليس جديدًا: هذا الرقم في المحفظة من قبل');
      return;
    }
    hh.members.add(Member.make(n, name.text.trim().isEmpty ? roleName(Role.student, woman: hh.women) : name.text.trim(), free: true));
    st.save();
    toast(context, 'أُدخل مجانًا');
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: st,
      builder: (context, _) {
        final all = <(Halaqa, Member)>[for (final h in st.list) for (final m in h.members) (h, m)];
        final paid = all.where((e) => e.$2.paid && !e.$2.free).length;
        final free = all.where((e) => e.$2.free).length;
        final regular = all.where((e) => e.$2.regular).length;
        final fresh = all.where((e) => e.$2.isNew).length;
        final money = st.list.fold<double>(0, (a, h) => a + h.paidCount * h.price);
        final live = st.list.where((h) => h.live).length;
        final flags = st.list.fold<int>(0, (a, h) => a + h.openFlags);
        final shown = q.isEmpty ? all : all.where((e) => e.$2.name.contains(q) || e.$2.number.contains(q)).toList();
        return Scaffold(
          appBar: GlassAppBar(title: Text(tr('لوحة المطوّر')), actions: [
            BarIcon(tooltip: tr('إدخال عضو مجانًا'), icon: const Icon(Sf.person_add_alt_1_rounded), onPressed: _addFree),
          ]),
          body: ListView(padding: barPad(context, const EdgeInsets.only(bottom: 40)), children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Column(children: [
                Row(children: [
                  _stat('المشتركون', ar(all.length), Sf.groups_rounded),
                  _stat('اشتراك مفعَّل', ar(paid), Sf.verified_rounded),
                  _stat('مجانًا', ar(free), Sf.card_giftcard_rounded),
                ]),
                Row(children: [
                  _stat('الدخل الشهري', '\$${money.toStringAsFixed(0)}', Sf.payments_rounded),
                  _stat('مداومون', ar(regular), Sf.local_fire_department_rounded),
                  _stat('جدد', ar(fresh), Sf.fiber_new_rounded),
                ]),
                Row(children: [
                  _stat('المحافظ', ar(st.list.length), Sf.mosque_rounded),
                  _stat('بثّ الآن', ar(live), Sf.podcasts_rounded),
                  _stat('بلاغات مفتوحة', ar(flags), Sf.flag_rounded),
                ]),
              ]),
            ),
            GroupCard(title: 'القنوات', children: [
              for (final h in st.list)
                ListTile(
                  leading: IconSquare(h.women ? Sf.local_library_rounded : Sf.mosque_rounded, kEmerald),
                  title: Text(h.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(
                      '${h.sheikh} • ${ar(h.members.length)} ${tr('مشترك')} • ${ar(h.paidCount)} ${tr('مدفوع')} • \$${(h.paidCount * h.price).toStringAsFixed(0)}',
                      style: const TextStyle(fontSize: 12.5)),
                  trailing: const FwdIcon(),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => HalaqaScreen(h: h))),
                ),
            ]),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 4),
              child: TextField(
                onChanged: (v) => setState(() => q = v.trim()),
                decoration: InputDecoration(
                  hintText: tr('ابحث باسم المشترك أو رقمه'),
                  prefixIcon: const Icon(Sf.search_rounded),
                  filled: true,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
                ),
              ),
            ),
            GroupCard(title: 'جميع المشتركين', children: [
              if (shown.isEmpty) Padding(padding: const EdgeInsets.all(18), child: Text(tr('لا نتائج.'), textAlign: TextAlign.center)),
              for (final e in shown)
                ListTile(
                  title: Row(children: [
                    Flexible(child: Text(e.$2.name, overflow: TextOverflow.ellipsis)),
                    if (e.$2.isNew) Tag(e.$1.women ? 'جديدة' : 'جديد', kEmerald),
                    if (e.$2.free) const Tag('مجانًا', kGoldDeep),
                    if (e.$2.regular) const Tag('مداوم', Color(0xFFE65100)),
                    if (e.$2.frozen) const Tag('مجمَّد', Color(0xFFC62828)),
                  ]),
                  subtitle: Text('${e.$2.number} • ${e.$1.name} • ${tr('اشترك')} ${dateText(e.$2.joined)} • ${ar(e.$2.week)}/7',
                      style: const TextStyle(fontSize: 12)),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => StudentScreen(h: e.$1, m: e.$2))),
                ),
            ]),
          ]),
        );
      },
    );
  }
}
