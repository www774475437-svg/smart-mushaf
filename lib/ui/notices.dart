import 'package:flutter/material.dart' hide Icon, MaterialPageRoute, showModalBottomSheet;
import 'package:flutter/services.dart';

import '../data/news.dart';
import '../services/cloud.dart';
import '../services/new_ver.dart';
import '../services/notices.dart';
import '../services/promo.dart';
import '../services/push.dart';
import '../services/settings.dart';
import 'ask_acts.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'durar_forum.dart' show DmScreen;
import 'durar_more.dart' show NotifScreen;
import 'glass_sheet.dart';
import 'page_route.dart';
import 'promo_strip.dart' show StripCards, kStripTo;

void openNotices(BuildContext context) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NoticesScreen()));

/// The bell of a section, in the middle between its search and its settings.
(IconData, String, VoidCallback) bellAct(BuildContext context) => (kBell, tr('الإشعارات'), () => openNotices(context));

/// The kinds of notices the developer may send, each with its mark.
const List<(String, String)> kNoticeKinds = [('ann', 'إعلان'), ('upd', 'تحديث جديد'), ('fix', 'إصلاح خطأ'), ('new', 'ميزة جديدة'), ('reciter', 'قارئ جديد'), ('umrah', 'المسابقة'), ('live', 'بث مباشر')];

(IconData, Color) _markOf(String kind) => switch (kind) {
      'ch' || 'res' => (Sf.sports_score_rounded, const Color(0xFF3478F6)),
      'dm' => (Sf.mark_email_unread_outlined, const Color(0xFF34A853)),
      'note' => (Sf.info_outline_rounded, const Color(0xFF3478F6)),
      'upd' => (Sf.arrow_downward_rounded, const Color(0xFF34C759)),
      'fix' => (Sf.verified_rounded, const Color(0xFF1E8A6E)),
      'khatma' => (Sf.menu_book_rounded, const Color(0xFF4B5C9B)),
      'win' || 'umrah' => (Sf.emoji_events_rounded, const Color(0xFFB8893A)),
      'reciter' => (Sf.record_voice_over_rounded, const Color(0xFF8A5E24)),
      'live' => (Sf.groups_rounded, const Color(0xFF7A4B9A)),
      'new' => (Sf.lightbulb_outline_rounded, const Color(0xFFE08A1E)),
      'ver' => (Sf.verified_rounded, const Color(0xFF8A5E24)),
      _ => (Sf.campaign_rounded, const Color(0xFFD2554B)),
    };

String _when(int ms) {
  final d = DateTime.now().millisecondsSinceEpoch - ms;
  if (d < 60000) return tr('الآن');
  if (d < 3600000) return '${ar(d ~/ 60000)} ${tr('د')}';
  if (d < 86400000) return '${ar(d ~/ 3600000)} ${tr('س')}';
  final t = DateTime.fromMillisecondsSinceEpoch(ms);
  return '${ar(t.day)}/${ar(t.month)}';
}

/// One notice as it stands on a phone's own screen: the mark, the bold line with the time at its end, and
/// what it says under it; the unseen one carries a small dot.
class NoticeCard extends StatelessWidget {
  final Notice n;
  final bool fresh;
  final VoidCallback? onTap;
  const NoticeCard(this.n, {super.key, this.fresh = false, this.onTap});
  @override
  Widget build(BuildContext context) {
    final soft = softInk(context);
    final (icon, tone) = _markOf(n.kind);
    return SoftCard(
      radius: 22,
      padding: const EdgeInsets.fromLTRB(13, 12, 14, 12),
      onTap: onTap,
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        TintSquare(icon, tone, size: 42, full: true),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: Text(n.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, height: 1.5))),
              const SizedBox(width: 8),
              Padding(padding: const EdgeInsets.only(top: 3), child: Text(_when(n.at), style: TextStyle(fontSize: 12, color: soft))),
              if (fresh)
                Container(margin: const EdgeInsetsDirectional.only(start: 6, top: 8), width: 8, height: 8, decoration: const BoxDecoration(color: Color(0xFFFF3B30), shape: BoxShape.circle)),
            ]),
            if (n.text.isNotEmpty) Text(n.text, maxLines: 4, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, height: 1.65, color: soft)),
          ]),
        ),
      ]),
    );
  }
}

/// «الإشعارات»: behind the bell of every section but the mushaf. The newest first, by their days, each with
/// its mark; a touch opens what it speaks of, a swipe takes it away.
class NoticesScreen extends StatefulWidget {
  const NoticesScreen({super.key});
  @override
  State<NoticesScreen> createState() => _NoticesScreenState();
}

class _NoticesScreenState extends State<NoticesScreen> with StripCards {
  final s = Notices.I;
  int _part = 0;

  /// What was unseen when he came in keeps its dot while the page is open.
  late final int _was = s.seen;

  @override
  void openTab(int i) => BarRoutes.I.toTab(i);

  @override
  void initState() {
    super.initState();
    PromoStore.I.watch();
    s.build();
    WidgetsBinding.instance.addPostFrameCallback((_) => s.look());
    s.start().then((_) => s.refresh(force: true)).then((_) => mounted ? s.look() : null);
  }

  /// Where a thing that was added is: one of the places «اسأل تبيان» opens, or what the strip's cards open.
  void _goTo(String to) => to.startsWith('go:') ? AskActs.open(context, to.substring(3)) : openTo(to);

  /// What a version added, each thing with the way to its place.
  void _version(String v) {
    final items = s.newsIn(v).reversed.toList();
    if (items.isEmpty) return;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 0, 6, 12),
              child: Text('${tr('الجديد في الإصدار')} $v', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            ),
            for (final n in items)
              Padding(
                padding: const EdgeInsets.only(bottom: 9),
                child: SoftCard(
                  radius: 20,
                  padding: const EdgeInsets.fromLTRB(13, 12, 12, 12),
                  onTap: n.to.isEmpty
                      ? null
                      : () {
                          Navigator.of(ctx).pop();
                          _goTo(n.to);
                        },
                  child: Row(children: [
                    const TintSquare(Sf.lightbulb_outline_rounded, Color(0xFFE08A1E), size: 40, full: true),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(tr(n.title), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, height: 1.5)),
                        Text(tr(n.text), style: TextStyle(fontSize: 13.5, height: 1.65, color: softInk(ctx))),
                      ]),
                    ),
                    if (n.to.isNotEmpty) ...[const SizedBox(width: 6), FwdIcon(size: 18, color: softInk(ctx))],
                  ]),
                ),
              ),
          ]),
        ),
      ),
    );
  }

  void _open(Notice n) {
    if (n.to.startsWith('ver:')) return _version(n.to.substring(4));
    if (n.to.startsWith('go:')) return _goTo(n.to);
    switch (n.to) {
      case '':
        break;
      case 'ch':
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NotifScreen()));
      case 'dm':
        final c = Cloud.I;
        if (c.part.isNotEmpty) Navigator.of(context).push(MaterialPageRoute(builder: (_) => DmScreen(who: c.part, name: '')));
      case 'store':
        NewVer.open();
      default:
        openTo(n.to);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: s,
        builder: (context, _) {
          final soft = softInk(context);
          final every = [for (final n in s.list) if (_part == 0 || n.part == _part) n];
          final all = [for (final n in every) if (!n.pinned) n];
          final t = DateTime.now();
          final d0 = DateTime(t.year, t.month, t.day).millisecondsSinceEpoch, d1 = DateTime(t.year, t.month, t.day - 1).millisecondsSinceEpoch;
          final days = [
            // the most important first, whatever its day
            ('مثبّت', [for (final n in every) if (n.pinned) n]),
            ('اليوم', [for (final n in all) if (n.at >= d0) n]),
            ('أمس', [for (final n in all) if (n.at >= d1 && n.at < d0) n]),
            ('قبل ذلك', [for (final n in all) if (n.at < d1) n]),
          ];
          return Scaffold(
            appBar: GlassAppBar(title: Text(tr('الإشعارات')), actions: [
              if (every.isNotEmpty) BarIcon(tooltip: tr('امسح الكل'), icon: const Icon(Sf.delete_outline_rounded), onPressed: () => _clear(every)),
              const SizedBox(width: 4),
            ]),
            body: ListView(padding: barPad(context, const EdgeInsets.fromLTRB(16, 8, 16, 30)), children: [
              Pills<int>(
                values: const [0, 1, 2, 3],
                selected: _part,
                label: (v) => tr(const ['الكل', 'التحديات', 'الرسائل', 'الإعلانات'][v]),
                onChanged: (v) => setState(() => _part = v),
              ),
              if (every.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 110),
                  child: Column(children: [
                    Icon(Sf.notifications_none_rounded, size: 46, color: soft.withValues(alpha: 0.5)),
                    const SizedBox(height: 12),
                    Text(tr('لا إشعارات الآن'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    Text(tr('هنا يصلك الجديد، وتحديات أصدقائك، والرد على رسائلك.'), textAlign: TextAlign.center, style: TextStyle(fontSize: 13.5, height: 1.7, color: soft)),
                  ]),
                ),
              for (final (name, l) in days)
                if (l.isNotEmpty) ...[
                  Padding(padding: const EdgeInsets.fromLTRB(6, 18, 6, 8), child: Text(tr(name), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
                  for (final n in l)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 9),
                      child: Dismissible(
                        key: ValueKey(n.id),
                        onDismissed: (_) {
                          HapticFeedback.selectionClick();
                          s.drop(n);
                        },
                        child: NoticeCard(n, fresh: n.at > _was, onTap: n.to.isEmpty ? null : () => _open(n)),
                      ),
                    ),
                ],
            ]),
          );
        },
      );

  Future<void> _clear(List<Notice> l) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (c) => GlassDialog(
        title: Text(tr('امسح الإشعارات؟')),
        content: Text(tr('تُمسح من هذه الصفحة، وتبقى تحدياتك ورسائلك في أماكنها.'), style: const TextStyle(height: 1.7)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('إلغاء'))),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(tr('امسح'))),
        ],
      ),
    );
    if (sure == true) s.clear(l);
  }
}

/// «الإشعارات» in the developer's box: he writes one, sees it as it will stand, and sends it to everyone;
/// under it what he sent, each of which he may take away.
class NoticeDevScreen extends StatefulWidget {
  const NoticeDevScreen({super.key});
  @override
  State<NoticeDevScreen> createState() => _NoticeDevScreenState();
}

class _NoticeDevScreenState extends State<NoticeDevScreen> {
  final _title = TextEditingController(), _text = TextEditingController(), _link = TextEditingController();
  String _kind = 'ann', _to = '';
  bool _busy = false, _pin = false;
  PromoStore get p => PromoStore.I;

  /// To the phone's own screen too (asked 2027-01-02: he sends the word of an update by his hand, when he wants), and
  /// to which phones. [_site]: whether the app's site can send now (null: not asked yet).
  bool _phone = true;
  String _who = 'all';
  bool? _site;

  @override
  void initState() {
    super.initState();
    p.watch();
    Push.ready().then((v) {
      if (mounted) setState(() => _site = v == true);
    });
  }

  /// The word of a new update, ready: he changes what he likes of it, then sends.
  void _update() => setState(() {
        _kind = 'upd';
        _to = 'store';
        _pin = false;
        _title.text = 'تحديث جديد لتبيان القرآن';
        _text.text = 'في المتجر إصدار أحدث. حدّث التطبيق لتصلك آخر الإضافات والإصلاحات.';
      });

  @override
  void dispose() {
    _title.dispose();
    _text.dispose();
    _link.dispose();
    super.dispose();
  }

  Notice get _now => Notice(
      id: 'n${DateTime.now().millisecondsSinceEpoch}', kind: _kind, title: _title.text.trim(), text: _text.text.trim(), to: _to == 'link' ? _link.text.trim() : _to, at: DateTime.now().millisecondsSinceEpoch, pin: _pin);

  Future<bool> _sure(String title, String text, String yes) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => GlassDialog(
          title: Text(tr(title)),
          content: Text(tr(text), style: const TextStyle(height: 1.7)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('إلغاء'))),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(tr(yes))),
          ],
        ),
      ) ==
      true;

  Future<void> _send() async {
    if (_title.text.trim().isEmpty) return toast(context, tr('اكتب عنوان الإشعار أولًا'));
    if (_to == 'link' && !_link.text.trim().startsWith('https://')) return toast(context, tr('الرابط يبدأ بـ https://'));
    final phone = _phone && _site == true;
    final whom = _who == 'ios' ? 'هواتف الآيفون' : (_who == 'android' ? 'هواتف أندرويد' : 'كل الهواتف');
    if (!await _sure(
            'إرسال الإشعار للجميع؟',
            phone ? '${tr('يظهر لكل القرّاء عند الجرس، ويصل إلى شاشة')} ${tr(whom)} ${tr('والتطبيق مغلق. ما وصل إلى الشاشة لا يُسترجع.')}' : 'يظهر لكل القرّاء عند الجرس. تستطيع حذفه بعد ذلك.',
            'أرسل') ||
        !mounted) {
      return;
    }
    setState(() => _busy = true);
    final n = _now;
    final ok = await p.saveNotes([n, ...p.notes]);
    // to the phones' screens after the bell has it, so one who presses the alert finds it there
    String? err;
    if (ok && phone) err = await Push.toAll(title: n.title, body: n.text, to: n.to, who: _who);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (ok) {
        _title.clear();
        _text.clear();
        _link.clear();
        _to = '';
      }
    });
    toast(
        context,
        !ok
            ? tr('تعذّر الإرسال، تأكد من الإنترنت')
            : (!phone ? tr('أُرسل، ويراه الجميع الآن') : (err == null ? tr('أُرسل إلى الجرس وإلى شاشات الهواتف') : '${tr('وصل الجرس، ولم يصل شاشات الهواتف')} ($err)')));
  }

  Future<void> _remove(Notice n) async {
    if (!await _sure('حذف الإشعار؟', 'يختفي عند كل القرّاء ولا يرجع.', 'احذف') || !mounted) return;
    final ok = await p.saveNotes([for (final x in p.notes) if (x.id != n.id) x]);
    if (mounted) toast(context, tr(ok ? 'حُذف الإشعار' : 'تعذّر الحذف، تأكد من الإنترنت'));
  }

  Widget _field(TextEditingController c, String label, {String hint = '', int lines = 1, int max = 60}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: c,
          minLines: lines,
          maxLines: lines,
          maxLength: max,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(labelText: tr(label), hintText: hint.isEmpty ? null : tr(hint), counterText: ''),
        ),
      );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: p,
        builder: (context, _) {
          final soft = softInk(context);
          Widget head(String t) => Padding(padding: const EdgeInsets.fromLTRB(2, 8, 2, 8), child: Text(tr(t), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: soft)));
          return Scaffold(
            appBar: GlassAppBar(title: Text(tr('الإشعارات'))),
            body: ListView(padding: barPad(context, const EdgeInsets.fromLTRB(16, 10, 16, 30)), children: [
              SoftCard(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  _line(true, 'داخل التطبيق، عند الجرس', 'يعمل الآن، ويصل كل من يفتح التطبيق'),
                  const SizedBox(height: 10),
                  _line(_site == true, 'على شاشة الهاتف والتطبيق مغلق', _site == true ? 'يعمل: يصل من سمح بالتنبيهات وعنده الإصدار 2027.1.21 فما بعده' : (_site == null ? 'جارٍ السؤال…' : 'ينتظر نشر كود الإرسال في موقع التطبيق')),
                ]),
              ),
              const SizedBox(height: 12),
              // the word of a new update, ready to send
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(onPressed: _update, icon: const Icon(Sf.arrow_downward_rounded, size: 18), label: Text(tr('اكتب لي إشعار «تحديث جديد»'), style: const TextStyle(fontWeight: FontWeight.w800))),
              ),
              head('نوعه'),
              Pills<String>(values: [for (final k in kNoticeKinds) k.$1], selected: _kind, label: (v) => tr(kNoticeKinds.firstWhere((k) => k.$1 == v).$2), onChanged: (v) => setState(() {
                    _kind = v;
                    // a fault mended goes to the top of itself; he may take it down
                    _pin = v == 'fix';
                  })),
              const SizedBox(height: 16),
              _field(_title, 'العنوان', hint: 'مثل: قارئ جديد في «استمع»', max: 60),
              _field(_text, 'السطر تحته', hint: 'سطر أو سطران', lines: 3, max: 180),
              head('عند الضغط يفتح'),
              Pills<String>(values: [for (final k in _tos) k.$1], selected: _to, label: (v) => tr(_tos.firstWhere((k) => k.$1 == v).$2), onChanged: (v) => setState(() => _to = v)),
              if (_to == 'link') Padding(padding: const EdgeInsets.only(top: 14), child: _field(_link, 'الرابط', hint: 'https://', max: 300)),
              const SizedBox(height: 12),
              SoftCard(
                padding: const EdgeInsets.fromLTRB(6, 2, 6, 2),
                child: SwitchListTile(
                    title: Text(tr('ثبّته في الأعلى'), style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: Text(tr('يبقى فوق غيره أسبوعين')), value: _pin, onChanged: (v) => setState(() => _pin = v)),
              ),
              if (_site == true) ...[
                const SizedBox(height: 10),
                SoftCard(
                  padding: const EdgeInsets.fromLTRB(6, 2, 6, 8),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    SwitchListTile(
                        title: Text(tr('وأرسله إلى شاشة الهاتف'), style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text(tr('يصل والتطبيق مغلق')),
                        value: _phone,
                        onChanged: (v) => setState(() => _phone = v)),
                    if (_phone)
                      Center(
                        child: Pills<String>(
                            values: const ['all', 'ios', 'android'],
                            selected: _who,
                            label: (v) => tr(v == 'ios' ? 'الآيفون' : (v == 'android' ? 'أندرويد' : 'الكل')),
                            onChanged: (v) => setState(() => _who = v)),
                      ),
                  ]),
                ),
              ],
              const SizedBox(height: 10),
              head('كما سيظهر'),
              NoticeCard(Notice(id: '', kind: _kind, title: _title.text.trim().isEmpty ? tr('العنوان') : _title.text.trim(), text: _text.text.trim(), at: DateTime.now().millisecondsSinceEpoch), fresh: true),
              const SizedBox(height: 16),
              SoftButton(label: tr(_busy ? 'جارٍ الإرسال…' : 'أرسل للجميع'), icon: Sf.notifications_active_rounded, onTap: _busy ? null : _send),
              if (p.notes.isNotEmpty) ...[
                Padding(padding: const EdgeInsets.fromLTRB(6, 24, 6, 8), child: Text(tr('ما أرسلته'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
                for (final n in p.notes)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 9),
                    child: Row(children: [
                      Expanded(child: NoticeCard(n)),
                      IconButton(tooltip: tr('احذف'), onPressed: () => _remove(n), icon: Icon(Sf.delete_outline_rounded, size: 21, color: soft)),
                    ]),
                  ),
              ],
            ]),
          );
        },
      );

  /// Where a press leads: the places of the strip's cards, and the app's page in the store (for an update).
  static const List<(String, String)> _tos = [...kStripTo, ('store', 'صفحة التطبيق في المتجر')];

  Widget _line(bool on, String t, String s) => Row(children: [
        Icon(on ? Sf.check_circle_rounded : Sf.schedule_rounded, size: 21, color: on ? Pills.green(context) : softInk(context)),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr(t), style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, height: 1.5)),
            Text(tr(s), style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.5)),
          ]),
        ),
      ]);
}
