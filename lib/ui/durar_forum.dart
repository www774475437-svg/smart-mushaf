import 'dart:math' as math;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart' hide Icon, showModalBottomSheet, MaterialPageRoute;
import 'page_route.dart';
import 'glass_sheet.dart';
import 'package:flutter/services.dart';

import '../services/cloud.dart';
import '../services/durar_store.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/readers.dart' show DevGuests;
import '../services/settings.dart';
import '../services/use_time.dart';
import 'durar_account.dart';
import 'durar_more.dart';
import 'ask.dart';
import 'browse_kit.dart';
import 'dev_link.dart';
import 'promo_dev.dart';
import 'readers_dev.dart';
import 'common.dart';

String _ago(int ms) {
  final d = DateTime.now().millisecondsSinceEpoch - ms;
  if (d < 60000) return 'الآن';
  if (d < 3600000) return 'قبل ${d ~/ 60000} د';
  if (d < 86400000) return 'قبل ${d ~/ 3600000} س';
  return 'قبل ${d ~/ 86400000} يومًا';
}

/// A small heading over a group of rows.
Widget _head(BuildContext c, String t) => Padding(
      padding: const EdgeInsets.fromLTRB(6, 18, 6, 8),
      child: Text(tr(t), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
    );

/// One row that leads further in: a round mark, a title and a line under it.
Widget _row(BuildContext c, IconData i, String t, String sub, VoidCallback onTap) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SoftCard(
        padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
        onTap: onTap,
        child: Row(children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: brownOf(c).withValues(alpha: 0.12), shape: BoxShape.circle),
            child: Icon(i, color: brownOf(c), size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr(t), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              if (sub.isNotEmpty) Text(tr(sub), style: TextStyle(fontSize: 12.5, height: 1.5, color: softInk(c))),
            ]),
          ),
          FwdIcon(color: softInk(c)),
        ]),
      ),
    );

Future<String?> _ask(BuildContext context, String title, {String initial = '', String hint = '', int lines = 1}) {
  final c = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (x) => GlassDialog(
      title: Text(tr(title)),
      content: TextField(controller: c, autofocus: true, minLines: lines, maxLines: lines < 2 ? 1 : 14, decoration: InputDecoration(hintText: tr(hint))),
      actions: [
        TextButton(onPressed: () => Navigator.pop(x), child: Text(tr('إلغاء'))),
        FilledButton(onPressed: () => Navigator.pop(x, c.text), child: Text(tr('حفظ'))),
      ],
    ),
  );
}

void showForumRules(BuildContext context) => showDialog<void>(
      context: context,
      builder: (x) => GlassDialog(
        title: Text(tr('قواعد المنتدى')),
        content: SingleChildScrollView(child: Text(Cloud.I.forumRules, style: const TextStyle(height: 1.9))),
        actions: [FilledButton(onPressed: () => Navigator.pop(x), child: Text(tr('حسنًا')))],
      ),
    );

/// The bar every chat page writes with: the field, and the round sending button.
class _Composer extends StatefulWidget {
  final String hint;
  final Future<String?> Function(String text) onSend;
  final Widget? above;
  const _Composer({required this.hint, required this.onSend, this.above});
  @override
  State<_Composer> createState() => _ComposerState();
}

class _ComposerState extends State<_Composer> {
  @override
  void initState() {
    super.initState();
    keepBarAway(context);
  }

  final c = TextEditingController();
  bool busy = false;
  static const quick = ['وعليكم السلام ورحمة الله وبركاته', 'جزاك الله خيرًا', 'وصلت رسالتك، وسأنظر فيها بإذن الله.', 'تمّ بحمد الله.'];

  Future<void> _go() async {
    if (busy) return;
    setState(() => busy = true);
    final err = await widget.onSend(c.text);
    if (!mounted) return;
    setState(() => busy = false);
    if (err == null) {
      c.clear();
    } else {
      toast(context, err);
    }
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(border: Border(top: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.5)))),
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
      child: SafeArea(
        top: false,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (widget.above != null) widget.above!,
          if (Cloud.I.isMod)
            InkWell(
              onTap: () => showModalBottomSheet<void>(
                context: context,
                showDragHandle: true,
                builder: (x) => ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
                  Text(tr('ردود جاهزة'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                  for (final q in quick)
                    ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(q),
                        onTap: () {
                          c.text = q;
                          Navigator.pop(x);
                        }),
                ]),
              ),
              child: Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(Sf.keyboard_arrow_up_rounded, size: 18, color: softInk(context)),
                  Text(tr('ردود جاهزة'), style: TextStyle(fontSize: 12, color: softInk(context))),
                ]),
              ),
            ),
          Row(children: [
            Expanded(
              child: TextField(
                controller: c,
                minLines: 1,
                maxLines: 5,
                decoration: InputDecoration(
                  hintText: tr(widget.hint),
                  filled: true,
                  fillColor: cs.surface,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(26), borderSide: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.6))),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(26), borderSide: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.6))),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Material(
              color: brownOf(context),
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: _go,
                child: SizedBox(
                    width: 48,
                    height: 48,
                    child: busy
                        ? const Padding(padding: EdgeInsets.all(14), child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Icon(Sf.send_rounded, color: Colors.white, size: 22)),
              ),
            ),
          ]),
        ]),
      ),
    );
  }
}

/// «المنتدى»: one page where the readers talk, kept by the developer and his moderators.
class ForumScreen extends StatefulWidget {
  const ForumScreen({super.key});
  @override
  State<ForumScreen> createState() => _ForumScreenState();
}

class _ForumScreenState extends State<ForumScreen> {
  final c = Cloud.I;
  String re = '', reBy = '';

  @override
  void initState() {
    super.initState();
    c.init();
  }

  Future<void> _menu(String id, Map<String, dynamic> m) async {
    final mine = m['uid'] == c.uid;
    final v = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (x) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(leading: const Icon(Sf.reply_rounded), title: Text(tr('ردّ')), onTap: () => Navigator.pop(x, 're')),
          ListTile(leading: const Icon(Sf.copy_rounded), title: Text(tr('نسخ')), onTap: () => Navigator.pop(x, 'copy')),
          if (!mine) ListTile(leading: const Icon(Sf.flag_outlined), title: Text(tr('بلاغ')), onTap: () => Navigator.pop(x, 'rep')),
          if (!mine) ListTile(leading: const Icon(Sf.visibility_off_outlined), title: Text('${tr('احجب')} ${m['by'] ?? ''}'), onTap: () => Navigator.pop(x, 'blk')),
          if (!mine && c.isDev) ListTile(leading: const Icon(Sf.mail_outline_rounded), title: Text(tr('راسله')), onTap: () => Navigator.pop(x, 'dm')),
          if (mine || c.can('del')) ListTile(leading: const Icon(Sf.delete_outline_rounded), title: Text(tr('حذف الرسالة')), onTap: () => Navigator.pop(x, 'del')),
          if (!mine && c.can('ban'))
            ListTile(
                leading: const Icon(Sf.block_rounded),
                title: Text(tr(c.bans.containsKey(m['uid']) ? 'ارفع إيقافه' : 'أوقفه عن الكتابة')),
                onTap: () => Navigator.pop(x, 'ban')),
          if (!mine && c.isDev)
            ListTile(
                leading: const Icon(Sf.shield_outlined),
                title: Text(tr(c.mods.containsKey(m['uid']) ? 'صلاحيات إشرافه' : 'اجعله مشرفًا')),
                onTap: () => Navigator.pop(x, 'mod')),
        ]),
      ),
    );
    if (!mounted || v == null) return;
    final who = '${m['uid']}', name = '${m['by']}', text = '${m['text']}';
    switch (v) {
      case 're':
        setState(() {
          re = text;
          reBy = name;
        });
      case 'copy':
        Clipboard.setData(ClipboardData(text: text));
        toast(context, 'نُسخت');
      case 'rep':
        await c.report(id, text, name, who);
        if (mounted) toast(context, c.signedIn ? 'وصل بلاغك إلى المشرفين' : 'ادخل بحسابك ليصل بلاغك إلى المشرفين');
      case 'blk':
        await blockReader(context, who, name);
        if (mounted) setState(() {});
      case 'dm':
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => DmScreen(who: who, name: name)));
      case 'del':
        c.forumDelete(id);
      case 'ban':
        if (c.bans.containsKey(who)) {
          c.ban(who, name, '', false);
        } else {
          final why = await _ask(context, 'سبب الإيقاف', hint: 'يُحفظ في السجل');
          if (why != null) c.ban(who, name, why, true);
        }
      case 'mod':
        editModPerms(context, who, name);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final cs = Theme.of(context).colorScheme;
        final brown = brownOf(context), soft = softInk(context);
        final open = c.forumWho == 0;
        return Scaffold(
          appBar: GlassAppBar(
            centerTitle: false,
            title: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(tr('المنتدى')),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(color: (open ? kEmerald : const Color(0xFFB3352E)).withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
                child: Text(tr(open ? 'مفتوح' : 'مغلق'), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: open ? kEmerald : const Color(0xFFB3352E))),
              ),
            ]),
            actions: [
              BarIcon(tooltip: tr('قواعد المنتدى'), icon: const Icon(Sf.gavel_rounded), onPressed: () => showForumRules(context)),
              if (c.isMod)
                BarIcon(
                    tooltip: tr('إشراف المنتدى'),
                    icon: const Icon(Sf.admin_panel_settings_outlined),
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ForumAdminScreen()))),
            ],
          ),
          body: (c.forumHidden && !c.isMod)
              ? Center(child: Padding(padding: const EdgeInsets.all(30), child: Text(tr('المنتدى مغلق الآن. يعود قريبًا بإذن الله.'), textAlign: TextAlign.center)))
              : Column(children: [
                  const QowCard(),
                  if (c.forumPinned.isNotEmpty)
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.fromLTRB(12, 6, 12, 0),
                      padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
                      decoration: BoxDecoration(color: brown.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(12)),
                      child: Row(children: [
                        Icon(Sf.push_pin_outlined, size: 17, color: brown),
                        const SizedBox(width: 8),
                        Expanded(child: Text(c.forumPinned, style: const TextStyle(fontWeight: FontWeight.w700, height: 1.6))),
                      ]),
                    ),
                  Expanded(
                    child: StreamBuilder(
                      stream: c.ready ? c.forumStream() : null,
                      builder: (context, sn) {
                        final docs = [
                          for (final x in sn.data?.docs ?? const [])
                            if (x.data()['uid'] == c.uid || !DurarStore.I.isBlocked('${x.data()['uid'] ?? ''}', '${x.data()['by'] ?? ''}')) x,
                        ];
                        if (docs.isEmpty) {
                          return Center(
                              child: Padding(
                                  padding: const EdgeInsets.all(30),
                                  child: Text(tr(sn.connectionState == ConnectionState.waiting ? '…' : 'لا رسائل بعد. كن أول من يكتب.'), textAlign: TextAlign.center, style: TextStyle(color: soft))));
                        }
                        return ListView.builder(
                          reverse: true,
                          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                          itemCount: docs.length,
                          itemBuilder: (context, i) {
                            final m = docs[i].data();
                            final mine = m['uid'] == c.uid;
                            return Align(
                              alignment: mine ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
                              child: GestureDetector(
                                onLongPress: () => _menu(docs[i].id, m),
                                child: Container(
                                  constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.84),
                                  margin: const EdgeInsets.only(bottom: 10),
                                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
                                  decoration: BoxDecoration(
                                    color: mine ? brown.withValues(alpha: 0.13) : cs.surface,
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.45)),
                                  ),
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Row(mainAxisSize: MainAxisSize.min, children: [
                                      Text('${m['by']}', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: brown)),
                                      if (m['mod'] == true) ...[const SizedBox(width: 5), Icon(Sf.verified_user_rounded, size: 14, color: brown)],
                                    ]),
                                    if ('${m['re'] ?? ''}'.isNotEmpty)
                                      Container(
                                        margin: const EdgeInsets.only(top: 5, bottom: 3),
                                        padding: const EdgeInsetsDirectional.only(start: 8),
                                        decoration: BoxDecoration(border: BorderDirectional(start: BorderSide(color: brown, width: 3))),
                                        child: Text('${m['reBy'] ?? ''}: ${m['re']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: soft)),
                                      ),
                                    Text('${m['text']}', style: const TextStyle(fontSize: 15.5, height: 1.75)),
                                    const SizedBox(height: 2),
                                    Row(mainAxisSize: MainAxisSize.min, children: [
                                      Text(tr(_ago((m['at'] as num?)?.toInt() ?? 0)), style: TextStyle(fontSize: 11, color: soft)),
                                      const SizedBox(width: 14),
                                      InkWell(
                                        onTap: () => setState(() {
                                          re = '${m['text']}';
                                          reBy = '${m['by']}';
                                        }),
                                        child: Text(tr('ردّ'), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: brown)),
                                      ),
                                    ]),
                                  ]),
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                  if (!c.signedIn)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
                      child: SoftButton(
                          label: tr(c.busy ? 'لحظة…' : 'ادخل بحسابك لتكتب'),
                          icon: Sf.login_rounded,
                          onTap: c.busy ? null : () => durarSignIn(context)),
                    )
                  else if (!c.canWriteForum)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 22),
                      child: Text(tr(c.banned ? 'حسابك موقوف عن الكتابة. راسل المطوّر إن كان لك اعتراض.' : 'الكتابة مغلقة الآن، والقراءة مفتوحة.'), textAlign: TextAlign.center, style: TextStyle(color: soft)),
                    )
                  else
                    _Composer(
                      hint: 'اكتب رسالتك',
                      above: re.isEmpty
                          ? null
                          : Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Row(children: [
                                Icon(Sf.reply_rounded, size: 17, color: brown),
                                const SizedBox(width: 6),
                                Expanded(child: Text('$reBy: $re', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: soft))),
                                InkWell(onTap: () => setState(() => re = reBy = ''), child: Icon(Sf.close_rounded, size: 18, color: soft)),
                              ]),
                            ),
                      onSend: (t) async {
                        final err = await c.forumSend(t, re: re, reBy: reBy);
                        if (err == null && mounted) setState(() => re = reBy = '');
                        return err;
                      },
                    ),
                ]),
        );
      },
    );
  }
}

/// What a moderator may do: each permission given or held back, or the role taken away.
Future<void> editModPerms(BuildContext context, String who, String name) async {
  final c = Cloud.I;
  final sel = <String>{...((c.mods[who]?['perms'] as List?)?.cast<String>() ?? kModPerms.keys)};
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (x) => StatefulBuilder(
      builder: (x, set) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('${tr('صلاحيات')} $name', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            for (final e in kModPerms.entries)
              SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(tr(e.value)),
                  value: sel.contains(e.key),
                  onChanged: (v) => set(() => v ? sel.add(e.key) : sel.remove(e.key))),
            const SizedBox(height: 8),
            SoftButton(
                label: tr('حفظ'),
                icon: Sf.check_rounded,
                onTap: () {
                  c.setMod(who, name, sel.toList());
                  Navigator.pop(x);
                }),
            if (c.mods.containsKey(who)) ...[
              const SizedBox(height: 10),
              SoftButton(
                  label: tr('أزِل إشرافه'),
                  icon: Sf.remove_moderator_outlined,
                  soft: true,
                  onTap: () {
                    c.setMod(who, name, null);
                    Navigator.pop(x);
                  }),
            ],
          ]),
        ),
      ),
    ),
  );
}

/// «إشراف المنتدى»: what waits for a look, then the developer's own controls.
class ForumAdminScreen extends StatelessWidget {
  const ForumAdminScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final c = Cloud.I;
    void go(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));
    Widget chips(List<(int, String)> v, int sel, void Function(int) f) => Wrap(spacing: 8, runSpacing: 8, children: [
          for (final e in v)
            ChoiceChip(label: Text(tr(e.$2)), selected: e.$1 == sel, onSelected: (_) => f(e.$1)),
        ]);
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) => Scaffold(
        appBar: GlassAppBar(title: Text(tr('إشراف المنتدى'))),
        body: ListView(padding: barPad(context, const EdgeInsets.fromLTRB(16, 0, 16, 40)), children: [
          _head(context, 'المراجعة'),
          if (c.can('rep')) _row(context, Sf.flag_outlined, 'البلاغات', 'رسائل بلّغ عنها الأعضاء', () => go(const ReportsScreen())),
          if (c.can('ban')) _row(context, Sf.gpp_bad_outlined, 'الموقوفون', '${c.bans.length}', () => go(const BansScreen())),
          if (c.can('face')) _row(context, Sf.account_circle_outlined, 'مراجعة الصور', 'صور الحسابات التي تنتظر القبول', () => go(const FaceReviewScreen())),
          if (c.isDev) ...[
            _head(context, 'المحتوى'),
            _row(context, Sf.push_pin_outlined, 'الرسالة المثبّتة', c.forumPinned.isEmpty ? 'لا شيء' : c.forumPinned, () async {
              final v = await _ask(context, 'الرسالة المثبّتة', initial: c.forumPinned, hint: 'اتركها فارغة لإزالتها', lines: 3);
              if (v != null) c.setConfig({'pinned': v.trim()});
            }),
            _row(context, Sf.gavel_rounded, 'قواعد المنتدى', 'عدّلها متى شئت', () async {
              final v = await _ask(context, 'قواعد المنتدى', initial: c.forumRules, lines: 10);
              if (v != null && v.trim().isNotEmpty) c.setConfig({'rules': v.trim()});
            }),
            _head(context, 'التحكم (للمطوّر وحده)'),
            SoftCard(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
              child: Column(children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 6, 8, 4),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(tr('من يستطيع الإرسال'), style: const TextStyle(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 10),
                    chips(const [(0, 'الجميع'), (1, 'المشرفون فقط'), (2, 'أنا وحدي (مغلق)')], c.forumWho, (v) => c.setConfig({'who': v})),
                  ]),
                ),
                SwitchListTile(
                    dense: true,
                    title: Text(tr('إخفاء المنتدى عن الجميع')),
                    subtitle: Text(tr('لا يراه إلا أنت والمشرفون')),
                    value: c.forumHidden,
                    onChanged: (v) => c.setConfig({'hidden': v})),
              ]),
            ),
            const SizedBox(height: 12),
            SoftCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr('الفاصل بين رسالتين للعضو'), style: const TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                chips(const [(0, 'بلا فاصل'), (30, '30 ثانية'), (60, 'دقيقة'), (120, 'دقيقتان'), (300, '5 دقائق'), (600, '10 دقائق')], c.forumGap, (v) => c.setConfig({'gap': v})),
                const SizedBox(height: 16),
                Text(tr('الحدّ اليومي لكل عضو'), style: const TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                chips(const [(0, 'بلا حدّ'), (3, '3'), (5, '5'), (10, '10'), (20, '20'), (50, '50')], c.forumDaily, (v) => c.setConfig({'daily': v})),
              ]),
            ),
          ],
        ]),
      ),
    );
  }
}

class ReportsScreen extends StatelessWidget {
  const ReportsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final c = Cloud.I;
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('البلاغات'))),
      body: StreamBuilder(
        stream: c.reportsStream(),
        builder: (context, sn) {
          // a request for more challenges is not a report: it has its own page
          final docs = [for (final d in sn.data?.docs ?? const []) if (d.data()['type'] != 'chreq') d];
          if (docs.isEmpty) return Center(child: Text(tr('لا بلاغات.'), style: TextStyle(color: softInk(context))));
          return ListView(padding: const EdgeInsets.fromLTRB(16, 10, 16, 40), children: [
            for (final d in docs)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: SoftCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${d.data()['by']}', style: TextStyle(fontWeight: FontWeight.w800, color: brownOf(context))),
                    Text('${d.data()['text']}', style: const TextStyle(height: 1.7)),
                    Text('${tr('بلّغ')}: ${d.data()['fromName'] ?? ''} • ${tr(_ago((d.data()['at'] as num?)?.toInt() ?? 0))}', style: TextStyle(fontSize: 12, color: softInk(context))),
                    const SizedBox(height: 8),
                    Row(children: [
                      if (c.can('del'))
                        TextButton(
                            onPressed: () {
                              c.forumDelete('${d.data()['msg']}');
                              c.dropReport(d.id);
                            },
                            child: Text(tr('احذف الرسالة'))),
                      if (c.can('ban'))
                        TextButton(
                            onPressed: () {
                              c.ban('${d.data()['of']}', '${d.data()['by']}', 'بلاغ', true);
                              c.dropReport(d.id);
                            },
                            child: Text(tr('أوقفه'))),
                      const Spacer(),
                      TextButton(onPressed: () => c.dropReport(d.id), child: Text(tr('تجاهل'))),
                    ]),
                  ]),
                ),
              ),
          ]);
        },
      ),
    );
  }
}

class BansScreen extends StatelessWidget {
  const BansScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final c = Cloud.I;
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('الموقوفون'))),
      body: ListenableBuilder(
        listenable: c,
        builder: (context, _) => c.bans.isEmpty
            ? Center(child: Text(tr('لا أحد في هذه القائمة.'), style: TextStyle(color: softInk(context))))
            : ListView(padding: const EdgeInsets.fromLTRB(16, 10, 16, 40), children: [
                for (final e in c.bans.entries)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: SoftCard(
                      child: Row(children: [
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('${e.value['name']}', style: const TextStyle(fontWeight: FontWeight.w800)),
                            Text('${tr('السبب')}: ${e.value['why'] ?? ''} • ${tr('أوقفه')} ${e.value['by'] ?? ''}', style: TextStyle(fontSize: 12.5, color: softInk(context))),
                          ]),
                        ),
                        TextButton(onPressed: () => c.ban(e.key, '', '', false), child: Text(tr('ارفع الإيقاف'))),
                      ]),
                    ),
                  ),
              ]),
      ),
    );
  }
}

class ModsScreen extends StatelessWidget {
  const ModsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final c = Cloud.I;
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('المشرفون'))),
      body: ListenableBuilder(
        listenable: c,
        builder: (context, _) => ListView(padding: const EdgeInsets.fromLTRB(16, 10, 16, 40), children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 0, 6, 12),
            child: Text(tr('لإضافة مشرف: اضغط مطوّلًا على رسالته في المنتدى ثم «اجعله مشرفًا»، وحدّد صلاحياته.'), style: TextStyle(height: 1.8, color: softInk(context))),
          ),
          for (final e in c.mods.entries)
            _row(context, Sf.shield_outlined, '${e.value['name']}', [for (final p in (e.value['perms'] as List? ?? const [])) kModPerms[p] ?? ''].join(' • '),
                () => editModPerms(context, e.key, '${e.value['name']}')),
          if (c.mods.isEmpty) Center(child: Padding(padding: const EdgeInsets.all(30), child: Text(tr('لا مشرفين بعد.'), style: TextStyle(color: softInk(context))))),
        ]),
      ),
    );
  }
}

/// A reader's talk with the developer.
class DmScreen extends StatelessWidget {
  final String who, name;

  /// From «المساعدة»: «اقتراح» or «مشكلة», written before each message so the developer sees which it is.
  final String? kind;
  const DmScreen({super.key, required this.who, required this.name, this.kind});
  @override
  Widget build(BuildContext context) {
    final c = Cloud.I;
    final asDev = who != c.uid;
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: GlassAppBar(title: Text(asDev ? name : tr(kind == 'مشكلة' ? 'إبلاغ عن مشكلة' : (kind == 'اقتراح' ? 'تقديم اقتراح' : 'راسل المطوّر')))),
      body: Column(children: [
        Expanded(
          child: StreamBuilder(
            stream: c.dmStream(who),
            builder: (context, sn) {
              // a registration in the contest is no message: it stands in its own part of the developer's inbox
              final docs = [for (final d in sn.data?.docs ?? const []) if (!'${d.data()['text'] ?? ''}'.startsWith(_regHead)) d];
              if (docs.isEmpty) {
                return Center(child: Padding(padding: const EdgeInsets.all(30), child: Text(tr('اكتب اقتراحك أو ملاحظتك، وتصل إلى المطوّر.'), textAlign: TextAlign.center, style: TextStyle(color: softInk(context)))));
              }
              return ListView.builder(
                reverse: true,
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                itemCount: docs.length,
                itemBuilder: (context, i) {
                  final m = docs[i].data();
                  final mine = (m['dev'] == true) == asDev;
                  return Align(
                    alignment: mine ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
                    child: Container(
                      constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.82),
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
                      decoration: BoxDecoration(
                        color: mine ? brownOf(context) : cs.surface,
                        borderRadius: BorderRadius.circular(18),
                        border: mine ? null : Border.all(color: cs.outlineVariant.withValues(alpha: 0.5)),
                      ),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${m['text']}', style: TextStyle(fontSize: 15.5, height: 1.75, color: mine ? Colors.white : null)),
                        Text(tr(_ago((m['at'] as num?)?.toInt() ?? 0)), style: TextStyle(fontSize: 11, color: mine ? Colors.white70 : softInk(context))),
                      ]),
                    ),
                  );
                },
              );
            },
          ),
        ),
        _Composer(
            hint: asDev ? 'اكتب رسالتك له' : (kind == 'مشكلة' ? 'صف المشكلة وأين وقعت' : (kind == 'اقتراح' ? 'اكتب اقتراحك' : 'اكتب رسالتك')),
            onSend: (t) => c.dmSend(who, kind == null ? t : '«$kind» $t', name: name)),
      ]),
    );
  }
}

/// The developer's inbox, in three parts: what readers wrote to him, those who registered in the contest
/// (each with his land, his mark and when), and the winners who sent the way to reach them.
class InboxScreen extends StatefulWidget {
  const InboxScreen({super.key});
  @override
  State<InboxScreen> createState() => _InboxScreenState();
}

const _regHead = 'تسجيل في مسابقة العمرة', _winHead = 'فائز في مسابقة العمرة';

class _InboxScreenState extends State<InboxScreen> {
  int _tab = 0;
  final _c = Cloud.I;

  @override
  void initState() {
    super.initState();
    DevGuests.I.load().then((_) {
      if (mounted) setState(() {});
    });
  }

  late final _inbox = _c.inboxStream();
  late final _people = FirebaseFirestore.instance.collection('umrah').orderBy('at', descending: true).limit(200).snapshots();

  // in the first days a registration came as a message: such a talk is not among the messages unless
  // something else was written in it
  final _other = <String, Future<String?>>{};
  Future<String?> _said(String who) => _other.putIfAbsent(who, () async {
        try {
          for (final d in (await _c.dmStream(who).first).docs) {
            final t = '${d.data()['text'] ?? ''}';
            if (d.data()['dev'] != true && !t.startsWith(_regHead) && !t.startsWith(_winHead)) return t;
          }
        } catch (_) {}
        return null;
      });

  Widget _talk(BuildContext context, String id, Map<String, dynamic> m, {String? last}) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: SoftCard(
          padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => DmScreen(who: id, name: '${m['name'] ?? 'قارئ'}'))),
          child: Row(children: [
            DurarAvatarLite('${m['name'] ?? 'ق'}'),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${m['name'] ?? 'قارئ'}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                Text(last ?? '${m['last'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: softInk(context))),
              ]),
            ),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(tr(_ago((m['at'] as num?)?.toInt() ?? 0)), style: TextStyle(fontSize: 11.5, color: softInk(context))),
              if (m['wait'] == true && last == null)
                Container(
                  margin: const EdgeInsets.only(top: 4),
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                  decoration: BoxDecoration(color: brownOf(context).withValues(alpha: 0.14), borderRadius: BorderRadius.circular(12)),
                  child: Text(tr('ينتظر ردّك'), style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: brownOf(context))),
                ),
            ]),
          ]),
        ),
      );

  Widget _none(String t) => Padding(padding: const EdgeInsets.only(top: 80), child: Center(child: Text(tr(t), style: TextStyle(color: softInk(context)))));

  Widget _registered() => StreamBuilder(
        stream: _people,
        builder: (context, sn) {
          final docs = sn.data?.docs ?? const [];
          if (docs.isEmpty) return _none(sn.hasData ? 'لم يسجّل أحد بعد.' : 'جارٍ التحميل…');
          final n = DateTime.now();
          final day0 = DateTime(n.year, n.month, n.day).millisecondsSinceEpoch;
          final today = docs.where((d) => ((d.data()['at'] as num?)?.toInt() ?? 0) >= day0).length;
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 0, 6, 10),
              child: Text('${ar(docs.length)} ${tr('مسجّل')} • ${tr('اليوم')} ${ar(today)}', style: TextStyle(color: softInk(context))),
            ),
            SoftCard(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(children: [
                for (final (i, d) in docs.indexed) ...[
                  if (i > 0) Divider(height: 1, indent: 70, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.08)),
                  InkWell(
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => DmScreen(who: d.id, name: '${d.data()['n'] ?? 'قارئ'}'))),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 9, 14, 9),
                      child: Row(children: [
                        DurarAvatarLite('${d.data()['n'] ?? 'ق'}'),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('${d.data()['n'] ?? ''}',
                                maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: DevGuests.I.has(d.id) ? kGuestGreen : null)),
                            Text(['${d.data()['c'] ?? ''}'.trim(), '${d.data()['r'] ?? ''}'.toUpperCase()].where((x) => x.isNotEmpty).join(' • '), style: TextStyle(fontSize: 12.5, color: softInk(context))),
                          ]),
                        ),
                        Text(tr(_ago((d.data()['at'] as num?)?.toInt() ?? 0)), style: TextStyle(fontSize: 11.5, color: softInk(context))),
                      ]),
                    ),
                  ),
                ],
              ]),
            ),
          ]);
        },
      );

  Widget _talks({required bool winners}) => StreamBuilder(
        stream: _inbox,
        builder: (context, sn) {
          final all = sn.data?.docs ?? const [];
          bool head(Map<String, dynamic> m, String h) => '${m['last'] ?? ''}'.startsWith(h);
          final docs = [for (final d in all) if (winners == head(d.data(), _winHead)) d];
          if (docs.isEmpty) return _none(winners ? 'لم يرسل فائز وسيلة التواصل معه بعد.' : 'لا رسائل بعد.');
          final plain = [for (final d in docs) if (winners || !head(d.data(), _regHead)) d];
          final wait = plain.where((d) => d.data()['wait'] == true).length;
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (plain.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 0, 6, 10),
                child: Text('${plain.length} ${tr('محادثة')} • $wait ${tr('تنتظر ردّك')}', style: TextStyle(color: softInk(context))),
              ),
            for (final d in plain) _talk(context, d.id, d.data()),
            if (!winners)
              for (final d in docs)
                if (head(d.data(), _regHead))
                  FutureBuilder<String?>(future: _said(d.id), builder: (context, x) => x.data == null ? const SizedBox.shrink() : _talk(context, d.id, d.data(), last: x.data)),
          ]);
        },
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: GlassAppBar(title: Text(tr('الرسائل'))),
        body: ListView(padding: const EdgeInsets.fromLTRB(16, 6, 16, 40), children: [
          Seg<int>(values: const [0, 1, 2], selected: _tab, label: (i) => const ['الرسائل', 'المسجّلون', 'الفائزون'][i], onChanged: (i) => setState(() => _tab = i)),
          const SizedBox(height: 14),
          if (_tab == 1) _registered() else _talks(winners: _tab == 2),
        ]),
      );
}

class DurarAvatarLite extends StatelessWidget {
  final String name;
  const DurarAvatarLite(this.name, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        width: 44,
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: brownOf(context).withValues(alpha: 0.13), shape: BoxShape.circle),
        child: Text(name.trim().isEmpty ? 'ق' : name.trim().characters.first, style: TextStyle(fontFamily: 'Ruqaa', fontSize: 20, fontWeight: FontWeight.w700, color: brownOf(context))),
      );
}

/// «خانة المطوّر»: opened by fifteen touches on the version, and only for the developer's account.
class DevBoxScreen extends StatelessWidget {
  const DevBoxScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final c = Cloud.I;
    void go(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) => Scaffold(
        appBar: GlassAppBar(title: Text(tr('خانة المطوّر'))),
        body: !c.isDev
            ? Center(child: Text(tr('هذه الخانة لحساب المطوّر وحده.')))
            : ListView(padding: const EdgeInsets.fromLTRB(0, 8, 0, 40), children: [
                const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: _DevNumbers()),
                GroupCard(title: tr('الاستعمال'), children: [
                  GroupTile(
                      icon: Sf.groups_rounded,
                      color: const Color(0xFF82602E),
                      title: tr('القرّاء'),
                      subtitle: tr('كل من يستعمل التطبيق، سجّل أو لم يسجّل: أيامه ودقائق قراءته واستماعه'),
                      onTap: () => go(const ReadersScreen())),
                  GroupTile(
                      icon: Sf.touch_app_rounded,
                      color: const Color(0xFF2F6C8A),
                      title: tr('رابط المطوّر'),
                      subtitle: tr('رابطك أنت خارج المسابقة: كم ضُغط، وفي أي ساعة'),
                      onTap: () => go(const DevLinkScreen())),
                ]),
                // what waits for him first
                GroupCard(title: tr('ما ينتظرك'), children: [
                  GroupTile(
                      icon: Sf.mark_email_unread_outlined,
                      color: const Color(0xFF2F6C8A),
                      title: tr('الرسائل'),
                      subtitle: tr('رسائل القرّاء، والمسجّلون في المسابقة، والفائزون'),
                      onTap: () => go(const InboxScreen())),
                  GroupTile(
                      icon: Sf.flag_outlined,
                      color: const Color(0xFFC0453A),
                      title: tr('البلاغات'),
                      subtitle: tr('الرسائل والدرر المبلّغ عنها'),
                      onTap: () => go(const ReportsScreen())),
                ]),
                // what everyone sees on «تصفح»: the assistant, and his own card at its head
                const AskDevCard(),
                GroupCard(title: tr('أعلى «تصفح»'), children: [
                  GroupTile(
                      icon: Sf.campaign_outlined,
                      color: const Color(0xFF1E6B52),
                      title: tr('بطاقة الإعلان'),
                      subtitle: tr('إعلانات العمرة وغيرها: عنوان وسطر وزر ورابط، تظهرها وتخفيها'),
                      onTap: () => go(const PromoDevScreen())),
                  GroupTile(
                      icon: Sf.flag_outlined,
                      color: const Color(0xFF8A5E24),
                      title: tr('بلاغات أسماء المسابقة'),
                      subtitle: tr('كل اسم وكم بلّغوا عنه، تحذفه أو تبقيه'),
                      onTap: () => go(const UmrahFlagsScreen())),
                  GroupTile(
                      icon: Sf.error_outline_rounded,
                      color: const Color(0xFFB3261E),
                      title: tr('أعطال التطبيق'),
                      subtitle: tr('ما الذي تعطّل عند القرّاء، وأين، وعلى أي هاتف، وكم مرة'),
                      onTap: () => go(const ErrsScreen())),
                ]),
                GroupCard(title: tr('الإشراف'), children: [
                  GroupTile(
                      icon: Sf.admin_panel_settings_outlined,
                      color: const Color(0xFF6B4FA0),
                      title: tr('المشرفون'),
                      subtitle: '${ar(c.mods.length)} • ${tr('أضفهم وحدّد صلاحياتهم')}',
                      onTap: () => go(const ModsScreen())),
                  GroupTile(
                      icon: Sf.gpp_bad_outlined,
                      color: const Color(0xFFA8433A),
                      title: tr('المخالفون'),
                      subtitle: '${tr('الموقوفون')}: ${ar(c.bans.length)}',
                      onTap: () => go(const BansScreen())),
                  GroupTile(
                      icon: Sf.forum_outlined,
                      color: const Color(0xFF8A5E24),
                      title: tr('إشراف المنتدى'),
                      subtitle: tr('من يكتب، والفاصل، والحدّ اليومي، والقواعد'),
                      onTap: () => go(const ForumAdminScreen())),
                ]),
                GroupCard(title: tr('درر'), children: [
                  GroupTile(
                      icon: Sf.campaign_outlined,
                      color: const Color(0xFFB07A2A),
                      title: tr('إعلان للجميع'),
                      subtitle: c.notice.isEmpty ? tr('سطر فوق «درر»، تفتحه وتغلقه') : c.notice,
                      onTap: () async {
                        final v = await _ask(context, 'إعلان للجميع', initial: c.notice, hint: 'اتركه فارغًا لإغلاقه', lines: 3);
                        if (v != null) c.announce(v);
                      }),
                  GroupTile(
                      icon: Sf.auto_stories_outlined,
                      color: const Color(0xFF2E7D5B),
                      title: tr('درر والتحديات'),
                      subtitle: tr('التثبيت، سؤال الأسبوع، طلبات التحديات والحدود، السجلات'),
                      onTap: () => go(const DevToolsScreen())),
                  GroupTile(
                      icon: Sf.edit_note_rounded,
                      color: const Color(0xFF2E7D5B),
                      title: tr('نشر الأعضاء الدرر'),
                      subtitle: tr('إذا أوقفته لا ينشر أحد درّة'),
                      trailing: Switch(value: c.publishOn, onChanged: (v) => c.setConfig({'publish': v})),
                      onTap: () => c.setConfig({'publish': !c.publishOn})),
                  GroupTile(
                      icon: Sf.forum_outlined,
                      color: const Color(0xFF2F6C8A),
                      title: tr('المنتدى ظاهر للجميع'),
                      trailing: Switch(value: !c.forumHidden, onChanged: (v) => c.setConfig({'hidden': !v})),
                      onTap: () => c.setConfig({'hidden': !c.forumHidden})),
                ]),
                GroupCard(title: tr('المتاجر والخادم'), children: [
                  GroupTile(
                      icon: Sf.local_fire_department_outlined,
                      color: const Color(0xFFE8772E),
                      title: tr('استهلاك Firebase'),
                      subtitle: tr('القراءات والكتابات اليوم'),
                      onTap: () => launchUrl(Uri.parse('https://console.firebase.google.com/project/tibyan-quran/usage'), mode: LaunchMode.externalApplication)),
                  GroupTile(
                      icon: Sf.shop_outlined,
                      color: const Color(0xFF34A853),
                      title: 'Google Play',
                      subtitle: tr('التنزيلات والتقييمات'),
                      onTap: () => launchUrl(Uri.parse('https://play.google.com/console/u/0/developers/8984346814956444322/app/4973412212288570001/app-dashboard'),
                          mode: LaunchMode.externalApplication)),
                  GroupTile(
                      icon: Sf.apple,
                      color: const Color(0xFF1C1C1E),
                      title: 'App Store Connect',
                      subtitle: tr('التنزيلات و TestFlight'),
                      onTap: () => launchUrl(Uri.parse('https://appstoreconnect.apple.com/apps'), mode: LaunchMode.externalApplication)),
                ]),
                GroupCard(title: tr('أدوات'), children: [
                  GroupTile(
                      icon: Sf.inventory_2_outlined,
                      color: const Color(0xFF8E8E93),
                      title: tr('انقل الدرر القديمة إلى الحِزم'),
                      subtitle: tr('مرة واحدة: لتُقرأ كل مئة درّة بقراءة واحدة'),
                      onTap: () async {
                        toast(context, 'جارٍ النقل…');
                        final m = await c.migratePacks();
                        if (context.mounted) toast(context, m);
                      }),
                  GroupTile(
                      icon: Sf.visibility_off_outlined,
                      color: const Color(0xFF8E8E93),
                      title: tr('أخفِ الخانة من الإعدادات'),
                      subtitle: tr('تعود بخمس عشرة ضغطة على رقم الإصدار'),
                      onTap: () {
                        AppSettings.I.setNum('devBox', 0);
                        Navigator.of(context).maybePop();
                      }),
                ]),
              ]),
      ),
    );
  }
}

/// The developer's numbers, as tiles: who signed up and when, who was active, how long they read and
/// listened, the quotes and the forum, and what waits for him; then the last fourteen days as bars.
class _DevNumbers extends StatefulWidget {
  const _DevNumbers();
  @override
  State<_DevNumbers> createState() => _DevNumbersState();
}

class _DevNumbersState extends State<_DevNumbers> {
  Map<String, int> n = {};
  List<Map<String, int>> days = [];
  bool busy = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => busy = true);
    final r = await Future.wait([Cloud.I.devCounts(), Cloud.I.devDays(14)]);
    if (!mounted) return;
    setState(() {
      n = r[0] as Map<String, int>;
      days = r[1] as List<Map<String, int>>;
      busy = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    final soft = softInk(context);
    final today = days.isEmpty ? const <String, int>{} : days.last;
    final yest = days.length < 2 ? const <String, int>{} : days[days.length - 2];
    String h(int m) => m < 60 ? '${ar(m)} د' : '${ar(m ~/ 60)} س ${m % 60 == 0 ? '' : '${ar(m % 60)} د'}'.trim();
    String v(String k) => busy && !n.containsKey(k) ? '…' : ar(n[k] ?? 0);
    const green = Color(0xFF2E7D5B), red = Color(0xFFC0453A), blue = Color(0xFF2F6C8A), gold = Color(0xFFA5803A);

    Widget tile(IconData i, String num, String label, {Color? tone, String? sub}) {
      final c = tone ?? (dark ? Colors.white : const Color(0xFF1C1810));
      return Container(
        padding: const EdgeInsets.fromLTRB(8, 14, 8, 12),
        decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(22)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(i, size: 24, color: tone ?? soft),
          const SizedBox(height: 6),
          FittedBox(fit: BoxFit.scaleDown, child: Text(num, style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: c, height: 1.2))),
          const SizedBox(height: 2),
          Text(tr(label), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: soft, fontWeight: FontWeight.w600)),
          if (sub != null) Text(sub, maxLines: 1, style: TextStyle(fontSize: 11, color: soft.withValues(alpha: 0.8))),
        ]),
      );
    }

    Widget grid(List<Widget> l, {int cols = 3}) => LayoutBuilder(builder: (context, box) {
          final w = (box.maxWidth - 10 * (cols - 1)) / cols;
          return Wrap(spacing: 10, runSpacing: 10, children: [for (final t in l) SizedBox(width: w, child: t)]);
        });

    Widget head(String t) => Padding(
          padding: const EdgeInsets.fromLTRB(6, 18, 6, 10),
          child: Text(tr(t), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: brownOf(context))),
        );

    // the last fourteen days, as bars of who was active, with the day's number over the highest
    final maxAct = days.fold<int>(1, (a, d) => math.max(a, d['act'] ?? 0));
    final chart = Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
      decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(22)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(tr('النشطون في 14 يومًا'), style: const TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 12),
        SizedBox(
          height: 120,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (var i = 0; i < days.length; i++)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2.5),
                  child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                    Text(ar(days[i]['act'] ?? 0), style: TextStyle(fontSize: 9.5, color: soft)),
                    const SizedBox(height: 2),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 400),
                      height: 4 + 86 * (days[i]['act'] ?? 0) / maxAct,
                      decoration: BoxDecoration(
                        color: i == days.length - 1 ? brownOf(context) : brownOf(context).withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                  ]),
                ),
              ),
          ]),
        ),
        const SizedBox(height: 6),
        Row(children: [
          Text(tr('قبل 13 يومًا'), style: TextStyle(fontSize: 11, color: soft)),
          const Spacer(),
          Text(tr('اليوم'), style: TextStyle(fontSize: 11, color: soft)),
        ]),
      ]),
    );

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(child: head('الإحصائيات')),
        IconButton(onPressed: busy ? null : _load, icon: Icon(Sf.refresh_rounded, color: soft)),
      ]),
      grid([
        tile(Sf.groups_rounded, v('users'), 'المسجَّلون'),
        tile(Sf.person_add_alt_1_rounded, v('uDay'), 'جدد اليوم', tone: green),
        tile(Sf.event_rounded, v('uWeek'), 'هذا الأسبوع', tone: blue),
        tile(Sf.calendar_month_rounded, v('uMonth'), 'هذا الشهر'),
        tile(Sf.local_fire_department_outlined, days.isEmpty ? '…' : ar(today['act'] ?? 0), 'نشطون اليوم', tone: gold, sub: 'أمس ${ar(yest['act'] ?? 0)}'),
        tile(Sf.workspace_premium_rounded, days.isEmpty ? '…' : ar(today['c'] ?? 0), 'أتقنوا اليوم', tone: green, sub: 'أمس ${ar(yest['c'] ?? 0)}'),
      ]),
      head('القراءة والاستماع'),
      grid([
        tile(Sf.menu_book_rounded, h(today['rd'] ?? 0), 'قراءة اليوم', sub: 'أمس ${h(yest['rd'] ?? 0)}'),
        tile(Sf.headphones_rounded, h(today['ls'] ?? 0), 'استماع اليوم', sub: 'أمس ${h(yest['ls'] ?? 0)}'),
        tile(Sf.record_voice_over_rounded, ar(today['ts'] ?? 0), 'تسميع اليوم', sub: 'أمس ${ar(yest['ts'] ?? 0)}'),
      ]),
      const SizedBox(height: 10),
      chart,
      head('درر والمنتدى'),
      grid([
        tile(Sf.format_quote_rounded, v('durar'), 'الدرر', sub: 'اليوم ${v('dDay')}'),
        tile(Sf.forum_outlined, v('forum'), 'رسائل المنتدى', sub: 'اليوم ${v('fDay')}'),
        tile(Sf.mark_email_unread_outlined, v('inbox'), 'رسائل تنتظر', tone: (n['inbox'] ?? 0) > 0 ? red : null),
        tile(Sf.flag_rounded, v('reports'), 'البلاغات', tone: (n['reports'] ?? 0) > 0 ? red : null),
        tile(Sf.gpp_bad_outlined, ar(Cloud.I.bans.length), 'الموقوفون', tone: Cloud.I.bans.isNotEmpty ? red : null),
        tile(Sf.admin_panel_settings_outlined, ar(Cloud.I.mods.length), 'المشرفون'),
      ]),
      Padding(
        padding: const EdgeInsets.fromLTRB(6, 10, 6, 14),
        child: Text(tr('النشاط ممن دخل بحسابه، ويُرسَل عدّ اليوم مرة واحدة فيكتمل غدًا. والأعداد يحسبها الخادم نفسه فلا تكلّف إلا قراءات قليلة.'),
            style: TextStyle(fontSize: 11.5, color: soft, height: 1.6)),
      ),
    ]);
  }
}


/// At the top of the settings, once the developer opened his box (his account, then fifteen touches on
/// the version): today's numbers at a glance, and the way to everything else.
class DevSummaryCard extends StatefulWidget {
  const DevSummaryCard({super.key});
  @override
  State<DevSummaryCard> createState() => _DevSummaryCardState();
}

class _DevSummaryCardState extends State<DevSummaryCard> {
  Map<String, int> n = {}, day = {};
  bool busy = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => busy = true);
    final r = await Future.wait([Cloud.I.devCounts(), Cloud.I.devDay(arenaDay())]);
    if (!mounted) return;
    setState(() {
      n = r[0];
      day = r[1];
      busy = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    final brown = brownOf(context);
    final soft = softInk(context);
    void go(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w)).then((_) {
          if (mounted) setState(() {});
        });
    Widget num(String v, String label, {Color? tone}) => Expanded(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 4),
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(color: brown.withValues(alpha: dark ? 0.16 : 0.08), borderRadius: BorderRadius.circular(18)),
            child: Column(children: [
              FittedBox(child: Text(busy ? '…' : v, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: tone))),
              Text(tr(label), maxLines: 1, style: TextStyle(fontSize: 12, color: soft, fontWeight: FontWeight.w700)),
            ]),
          ),
        );
    final waiting = (n['inbox'] ?? 0) + (n['reports'] ?? 0);
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: brown.withValues(alpha: 0.35)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const SizedBox(width: 6),
          Icon(Sf.verified_user_rounded, color: brown, size: 22),
          const SizedBox(width: 8),
          Expanded(child: Text(tr('خانة المطوّر'), style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: brown))),
          TextButton(onPressed: busy ? null : _load, child: Text(tr('حدّث الأرقام'), style: TextStyle(color: soft, fontWeight: FontWeight.w700))),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          num(ar(day['act'] ?? 0), 'نشطون اليوم'),
          num(ar(n['uDay'] ?? 0), 'جدد اليوم', tone: const Color(0xFF2E7D5B)),
          num(ar(n['users'] ?? 0), 'المسجَّلون'),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          num(ar(n['dDay'] ?? 0), 'درر اليوم'),
          num(ar(n['fDay'] ?? 0), 'المنتدى اليوم'),
          num(ar(waiting), 'ينتظرك', tone: waiting > 0 ? const Color(0xFFC0453A) : null),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            flex: 3,
            child: FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFB3453A),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20))),
              onPressed: () => go(const DevBoxScreen()),
              child: Text(tr('الإحصائيات وكل أدواتك'), textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800)),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor: soft.withValues(alpha: 0.14),
                  foregroundColor: dark ? Colors.white : Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20))),
              onPressed: () => launchUrl(Uri.parse('https://console.firebase.google.com/project/tibyan-quran/usage'), mode: LaunchMode.externalApplication),
              child: Text(tr('استهلاك Firebase'), style: const TextStyle(fontWeight: FontWeight.w800)),
            ),
          ),
        ]),
        const SizedBox(height: 4),
        Row(children: [
          for (final t in [
            (Sf.mark_email_unread_outlined, 'الرسائل', () => go(const InboxScreen())),
            (Sf.flag_outlined, 'البلاغات', () => go(const ReportsScreen())),
            (Sf.admin_panel_settings_outlined, 'المشرفون', () => go(const ModsScreen())),
            (Sf.campaign_outlined, 'إعلان', () async {
              final v = await _ask(context, 'إعلان للجميع', initial: Cloud.I.notice, hint: 'اتركه فارغًا لإغلاقه', lines: 3);
              if (v != null) Cloud.I.announce(v);
            }),
          ])
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: t.$3,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Column(children: [
                    Icon(t.$1, color: brown, size: 22),
                    const SizedBox(height: 4),
                    Text(tr(t.$2), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: soft)),
                  ]),
                ),
              ),
            ),
        ]),
      ]),
    );
  }
}
