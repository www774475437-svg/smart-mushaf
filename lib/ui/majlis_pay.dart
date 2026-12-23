import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart' hide Icon, showModalBottomSheet, MaterialPageRoute;
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/cloud.dart';
import '../services/majlis_cloud.dart';
import '../services/pay.dart';
import '../services/settings.dart';
import '../services/supporters.dart';
import 'browse_kit.dart' show softInk, barRoom;
import 'common.dart';
import 'majlis.dart' show dateText;
import 'majlis_sheikhs.dart' show enterInvite;
import 'durar_account.dart' show durarSignIn;
import 'glass_sheet.dart';
import 'page_route.dart';
import 'support_badge.dart';

String _price([int cents = 0]) => money(cents > 0 ? cents : MajlisCloud.I.priceCents);

/// What a student asked to book: alone with the sheikh at [slot], or a seat in his circle.
class BookAsk {
  final bool solo;
  final String slot;
  /// The one free trial: no card is asked for.
  final bool trial;
  const BookAsk({required this.solo, this.slot = '', this.trial = false});
}

/// «اشترك» at a sheikh: the two ways to pay, and what the month means.
/// With [book] it confirms a booking instead: the card is only kept, and the month is charged when the
/// sheikh starts with the student.
Future<void> showSubscribe(BuildContext context, Sheikh s, {BookAsk? book}) async {
  if (!Cloud.I.signedIn) {
    await durarSignIn(context);
    if (!Cloud.I.signedIn || !context.mounted) return;
  }
  final then = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    builder: (c) => _Subscribe(s, book: book),
  );
  // he chose to enter an invitation: its six boxes open from the page itself, once this sheet is gone
  if (then == 'invite' && context.mounted) await enterInvite(context, at: s);
}

class _Subscribe extends StatefulWidget {
  final Sheikh s;
  final BookAsk? book;
  const _Subscribe(this.s, {this.book});
  @override
  State<_Subscribe> createState() => _SubscribeState();
}

class _SubscribeState extends State<_Subscribe> with WidgetsBindingObserver {
  bool _busy = false, _away = false;

  /// The month he chose, in cents: the plain subscription, or one of the months of support.
  late int _amt = _base;

  /// A booking is being confirmed (the card is kept, nothing is charged now).
  bool get _hold => widget.book != null;

  /// The plain month: the circle's, or the month alone with the sheikh.
  int get _base => widget.book?.solo == true ? MajlisCloud.I.soloPrice : MajlisCloud.I.priceCents;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // back from Stripe's page: whether the payment went through
  @override
  void didChangeAppLifecycleState(AppLifecycleState st) {
    if (st == AppLifecycleState.resumed && _away) {
      _away = false;
      _check();
    }
  }

  Future<void> _check() async {
    setState(() => _busy = true);
    if (_hold) {
      // back from keeping the card: the booking is written now, and waits for the sheikh
      final h = await Pay.I.held();
      if (!mounted) return;
      if (h?['card'] != true) {
        setState(() => _busy = false);
        toast(context, tr('لم تُحفظ البطاقة بعد. أكمل صفحة البطاقة ثم عُد.'));
        return;
      }
      final b = widget.book!;
      final err = await MajlisCloud.I.book(widget.s, solo: b.solo, slot: b.slot, via: 'stripe', amt: _amt);
      if (!mounted) return;
      setState(() => _busy = false);
      if (err != null) {
        toast(context, tr(err));
        return;
      }
      Navigator.of(context).pop();
      toast(context, tr('تمّ الحجز. لا يُسحب منك شيء حتى يبدأ الشيخ معك.'));
      return;
    }
    final c = await Pay.I.refresh();
    if (!mounted) return;
    setState(() => _busy = false);
    if (c != null && c['active'] == true) {
      Navigator.of(context).pop();
      toast(context, tr('تمّ الاشتراك، وانضممتَ إلى الشيخ. تبدأ أيام شهرك من الآن.'));
    }
  }

  Future<void> _card() async {
    HapticFeedback.selectionClick();
    setState(() => _busy = true);
    final (url, err) = _hold
        ? await Pay.I.hold(sheikhId: widget.s.id, sheikhName: widget.s.name, name: Cloud.I.user?.displayName ?? '', kind: widget.book!.solo ? 's' : 'g', amount: _amt)
        : await Pay.I.checkout(sheikhId: widget.s.id, sheikhName: widget.s.name, name: Cloud.I.user?.displayName ?? '', amount: _amt);
    if (!mounted) return;
    setState(() => _busy = false);
    if (url == null) {
      toast(context, tr(err ?? 'تعذّر فتح صفحة الدفع'));
      return;
    }
    _away = true;
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    final ink = dark ? Colors.white : const Color(0xFF1F1B14);
    final soft = ink.withValues(alpha: 0.6);
    final mc = MajlisCloud.I;
    Widget way({required IconData icon, required String title, required String sub, required VoidCallback? onTap, Widget? trail}) => Material(
          color: ink.withValues(alpha: dark ? 0.08 : 0.04),
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              child: Row(children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(color: kGoldDeep.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(12)),
                  child: Icon(icon, color: kGoldDeep, size: 22),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(tr(title), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5, color: ink)),
                    const SizedBox(height: 2),
                    Text(tr(sub), style: TextStyle(fontSize: 12.5, color: soft, height: 1.5)),
                  ]),
                ),
                trail ?? FwdIcon(size: 18, color: soft),
              ]),
            ),
          ),
        );
    final base = _base;
    final all = [base, ...mc.tiers.where((t) => t > base).take(4)];
    if (!all.contains(_amt)) _amt = base;
    final level = _amt == base ? 0 : supportLevel(_amt);
    Widget tier(int c) {
      final on = _amt == c;
      final l = c == base ? 0 : supportLevel(c);
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _busy
            ? null
            : () {
                HapticFeedback.selectionClick();
                setState(() => _amt = c);
              },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 78,
          decoration: BoxDecoration(
            color: on ? kGoldDeep.withValues(alpha: dark ? 0.22 : 0.12) : ink.withValues(alpha: dark ? 0.08 : 0.04),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: on ? kGoldDeep : Colors.transparent, width: 1.6),
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            SizedBox(
              height: 22,
              child: l == 0 ? Icon(Sf.workspace_premium_rounded, size: 20, color: soft) : SupportSeal(level: l, size: 21),
            ),
            const SizedBox(height: 4),
            FittedBox(fit: BoxFit.scaleDown, child: Text(_price(c), style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: ink))),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(l == 0 ? tr('الأساسي') : tr(kSupportNames[l].substring(2)), style: TextStyle(fontSize: 11, color: soft, fontWeight: FontWeight.w600)),
            ),
          ]),
        ),
      );
    }

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
        SheetHeader(
            title: _hold ? tr('تأكيد الحجز') : tr('الاشتراك في المقرأة'),
            sub: _hold ? '${widget.s.name} • ${widget.book!.solo ? '${tr('فردي')} • ${widget.book!.slot}' : tr('جماعي')}' : widget.s.name),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('${_price(_amt)} ${tr('في الشهر')}', textAlign: TextAlign.center, style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: ink)),
            const SizedBox(height: 2),
            Text(level == 0 ? tr('الاشتراك الأساسي') : '${tr('دعم الشيخ')} • ${tr('الشارة')} ${tr(kSupportNames[level])}',
                textAlign: TextAlign.center, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: level == 0 ? soft : kGoldDeep)),
            const SizedBox(height: 12),
            // the plain month, and the months of support above it: each with the mark its giver carries
            Row(children: [
              for (final (i, c) in all.indexed) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(child: tier(c)),
              ],
            ]),
            const SizedBox(height: 12),
            Text(
                _hold
                    ? tr('لا يُسحب منك شيء الآن: تُحفظ بطاقتك فقط، ويبدأ السحب حين يبدأ الشيخ معك. ثم يتجدّد كل شهر، وتلغيه متى شئت.')
                    : tr('لا يبدأ شهرك إلا حين تنضمّ إلى الشيخ، فلا يضيع عليك يوم. ويتجدّد وحده كل شهر، وتلغيه متى شئت.'),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: soft, height: 1.7)),
            const SizedBox(height: 10),
            // where the money goes, said plainly before anything is paid
            Container(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 11),
              decoration: BoxDecoration(color: kGoldDeep.withValues(alpha: dark ? 0.16 : 0.09), borderRadius: BorderRadius.circular(16)),
              child: Text(
                  tr('اشتراكك يشغّل التطبيق: التخزين السحابي والخوادم ورسوم الدفع، ويدعم الشيخ الذي يفرّغ وقته لتعليمكم. وما زاد على الاشتراك الأساسي فهو دعم للشيخ، ولصاحبه شارة تظهر بجانب اسمه.'),
                  style: TextStyle(fontSize: 12.5, color: ink.withValues(alpha: 0.78), height: 1.75)),
            ),
            const SizedBox(height: 14),
            way(
              icon: CupertinoIcons.creditcard,
              title: 'البطاقة أو Apple Pay أو Google Pay',
              sub: _hold ? tr('تُحفظ في صفحة آمنة من Stripe ولا يُسحب منها الآن') : 'صفحة دفع آمنة من Stripe، تُفتح ثم تعود إلى التطبيق',
              onTap: _busy ? null : _card,
              trail: _busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.2)) : null,
            ),
            const SizedBox(height: 10),
            way(
              icon: CupertinoIcons.building_2_fill,
              title: 'الكريمي',
              sub: mc.kuraimi.isEmpty ? 'قريبًا بإذن الله' : 'تحويل إلى حسابنا ثم ترسل صورة الإيصال',
              onTap: mc.kuraimi.isEmpty
                  ? null
                  : () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => KuraimiScreen(widget.s, amount: _amt))),
              trail: mc.kuraimi.isEmpty
                  ? Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(color: kGold.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(99)),
                      child: Text(tr('قريبًا'), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: kGoldDeep)),
                    )
                  : null,
            ),
            const SizedBox(height: 10),
            // one who was given an invitation (free, or after a transfer) enters its six digits
            way(
              icon: Sf.link_rounded,
              title: tr('معي رمز دعوة'),
              sub: tr('ستة أرقام وصلتك من إدارة المقرأة، تفتح أيامك عند الشيخ'),
              onTap: _busy
                  ? null
                  : () => Navigator.of(context).pop('invite'),
            ),
            if (_away || _busy) ...[
              const SizedBox(height: 14),
              TextButton(onPressed: _busy ? null : _check, child: Text(_hold ? tr('حفظتُ البطاقة، أكمل حجزي') : tr('دفعتُ، تحقّق من اشتراكي'))),
            ],
          ]),
        ),
      ])),
    );
  }
}

/// Al-Kuraimi: the account to send to, then the photo of the receipt.
class KuraimiScreen extends StatefulWidget {
  final Sheikh s;

  /// The month he chose, in cents (0: the plain subscription).
  final int amount;
  const KuraimiScreen(this.s, {super.key, this.amount = 0});
  @override
  State<KuraimiScreen> createState() => _KuraimiScreenState();
}

class _KuraimiScreenState extends State<KuraimiScreen> {
  Uint8List? _img;
  bool _sending = false;
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _pick(ImageSource src) async {
    final x = await ImagePicker().pickImage(source: src, maxWidth: 1000, maxHeight: 1000, imageQuality: 55);
    if (x == null) return;
    final b = await x.readAsBytes();
    if (!mounted) return;
    if (b.length > 600 * 1024) {
      toast(context, tr('الصورة كبيرة جدًّا، صوّرها أقرب'));
      return;
    }
    setState(() => _img = b);
  }

  Future<void> _send() async {
    final b = _img;
    if (b == null) return;
    setState(() => _sending = true);
    final ok = await Pay.I.sendReceipt(jpeg: b, sheikhId: widget.s.id, sheikhName: widget.s.name, name: Cloud.I.user?.displayName ?? '', note: _note.text.trim(), amount: widget.amount > 0 ? widget.amount : MajlisCloud.I.priceCents);
    if (!mounted) return;
    setState(() => _sending = false);
    if (ok) {
      Navigator.of(context).pop();
      toast(context, tr('وصل إيصالك إلى الإشراف، ويُفعَّل اشتراكك بعد مراجعته بإذن الله'));
    } else {
      toast(context, tr('تعذّر الإرسال. تأكد من الاتصال ثم أعد المحاولة'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final soft = softInk(context);
    final mc = MajlisCloud.I;
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('الدفع عبر الكريمي'))),
      body: ListView(padding: EdgeInsets.fromLTRB(16, 10, 16, barRoom(context) + 24), children: [
        GroupCard(title: tr('حوّل إلى هذا الحساب'), children: [
          ListTile(
            title: Text(mc.kuraimi, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16, height: 1.6)),
            subtitle: Text('${_price(widget.amount)} ${tr('عن شهر واحد')}'),
            trailing: IconButton(
              icon: const Icon(Sf.copy_rounded),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: mc.kuraimi));
                toast(context, tr('نُسخ'));
              },
            ),
          ),
        ]),
        GroupCard(title: tr('صورة الإيصال'), children: [
          if (_img != null)
            Padding(
              padding: const EdgeInsets.all(12),
              child: ClipRRect(borderRadius: BorderRadius.circular(14), child: Image.memory(_img!, height: 260, fit: BoxFit.contain)),
            ),
          ListTile(leading: const Icon(Sf.photo_camera_rounded), title: Text(tr('صوّر الإيصال')), onTap: () => _pick(ImageSource.camera)),
          ListTile(leading: const Icon(Sf.photo_library_outlined), title: Text(tr('اختر من الصور')), onTap: () => _pick(ImageSource.gallery)),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
            child: TextField(controller: _note, decoration: InputDecoration(hintText: tr('ملاحظة للإشراف (اختياري)'))),
          ),
        ]),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: Text(tr('يراجع مشرف الدفعات إيصالك، ثم تنضمّ إلى الشيخ ويبدأ شهرك من يومها.'), style: TextStyle(fontSize: 12.5, color: soft, height: 1.6)),
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 52,
          child: FilledButton(
            style: FilledButton.styleFrom(shape: const StadiumBorder()),
            onPressed: _img == null || _sending ? null : _send,
            child: _sending
                ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                : Text(tr('أرسل الإيصال'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          ),
        ),
      ]),
    );
  }
}

/// «اشتراكي»: what he pays, since when, until when, and the way to stop it.
class MySubscriptionTile extends StatelessWidget {
  const MySubscriptionTile({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Pay.I,
        builder: (context, _) {
          final p = Pay.I..ensure();
          final m = p.mine;
          final on = p.subscribed;
          final until = (m['until'] as num?)?.toInt() ?? 0;
          return GroupCard(title: tr('اشتراكي'), children: [
            GroupTile(
              icon: Sf.workspace_premium_rounded,
              color: kGoldDeep,
              title: on ? tr(m['state'] == 'cancelled' ? 'ملغى، ينتهي في آخر الشهر' : 'مشترك') : tr('لا اشتراك'),
              subtitle: on
                  ? '${p.myCents > 0 ? '${money(p.myCents)} ${tr('في الشهر')} • ' : ''}${tr('عبر')} ${m['via'] == 'kuraimi' ? tr('الكريمي') : (m['via'] == 'invite' ? tr('دعوة') : 'Stripe')} • ${tr('حتى')} ${dateText(until)}'
                  : tr('اشترك من صفحة الشيخ'),
              trailing: on && supportLevel(p.myCents) > 0 ? SupportSeal(level: supportLevel(p.myCents), size: 24) : const SizedBox.shrink(),
            ),
            if (on && m['state'] != 'cancelled')
              GroupTile(
                icon: Sf.cancel_rounded,
                color: const Color(0xFFC62828),
                title: tr('إلغاء الاشتراك'),
                subtitle: tr('يبقى إلى آخر الشهر الذي دفعته'),
                onTap: () => _cancel(context),
              ),
          ]);
        },
      );
}

const _reasons = [
  'لم أجد وقتًا للحلقة',
  'الموعد لا يناسبني',
  'أريد شيخًا آخر',
  'السعر',
  'مشكلة في الصوت أو التطبيق',
  'أتممتُ ما أردت',
  'سبب آخر',
];

Future<void> _cancel(BuildContext context) async {
  final why = await showModalBottomSheet<String>(
    context: context,
    builder: (c) => SafeArea(
      top: false,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        SheetHeader(title: tr('لماذا تلغي؟'), sub: tr('يساعدنا جوابك على تحسين المقرأة')),
        for (final r in _reasons) ListTile(title: Text(tr(r)), onTap: () => Navigator.of(c).pop(r)),
        const SizedBox(height: 10),
      ]),
    ),
  );
  if (why == null || !context.mounted) return;
  final ok = await Pay.I.cancel(why);
  if (context.mounted) toast(context, tr(ok ? 'أُلغي التجديد، ويبقى اشتراكك إلى آخر الشهر' : 'تعذّر الإلغاء الآن، أعد المحاولة'));
}

/// For the developer and the supervisors of payments: Stripe's subscriptions and the money by month,
/// and the receipts of Al-Kuraimi to accept or refuse.
class PaymentsScreen extends StatefulWidget {
  const PaymentsScreen({super.key});
  @override
  State<PaymentsScreen> createState() => _PaymentsScreenState();
}

class _PaymentsScreenState extends State<PaymentsScreen> {
  int tab = 0;
  List<Map<String, dynamic>>? subs;

  @override
  void initState() {
    super.initState();
    if (Cloud.I.isDev) Pay.I.all().then((v) => mounted ? setState(() => subs = v) : null);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('الدفعات'))),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
          child: LensTabs(items: [(null, tr('إيصالات الكريمي')), if (Cloud.I.isDev) (null, 'Stripe')], selected: tab, onChanged: (i) => setState(() => tab = i)),
        ),
        Expanded(child: tab == 0 ? _receipts() : _stripe()),
      ]),
    );
  }

  Widget _receipts() => StreamBuilder(
        stream: Pay.I.receipts(),
        builder: (context, snap) {
          final docs = snap.data?.docs ?? const [];
          if (docs.isEmpty) return Center(child: Text(tr(snap.hasData ? 'لا إيصالات بعد' : '…')));
          return ListView(padding: EdgeInsets.only(bottom: barRoom(context) + 20), children: [
            for (final d in docs)
              Builder(builder: (context) {
                final r = d.data();
                final st = '${r['state']}';
                return Card(
                  margin: const EdgeInsets.fromLTRB(14, 6, 14, 6),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Row(children: [
                        Flexible(child: Text('${r['name']}', style: const TextStyle(fontWeight: FontWeight.w800))),
                        if (((r['amt'] as num?)?.toInt() ?? 0) > 0) ...[
                          const SizedBox(width: 8),
                          Text(money((r['amt'] as num).toInt()), style: const TextStyle(fontWeight: FontWeight.w800, color: kGoldDeep)),
                          if (supportLevel((r['amt'] as num).toInt()) > 0)
                            Padding(padding: const EdgeInsetsDirectional.only(start: 6), child: SupportSeal(level: supportLevel((r['amt'] as num).toInt()), size: 18)),
                        ],
                      ]),
                      Text('${r['sheikhName']} • ${dateText((r['at'] as num).toInt())}${'${r['note'] ?? ''}'.isEmpty ? '' : ' • ${r['note']}'}', style: const TextStyle(fontSize: 12.5)),
                      const SizedBox(height: 8),
                      GestureDetector(
                        onTap: () => showDialog(context: context, builder: (_) => Dialog(child: InteractiveViewer(child: Image.memory(base64Decode('${r['img']}'))))),
                        child: ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.memory(base64Decode('${r['img']}'), height: 180, fit: BoxFit.cover)),
                      ),
                      const SizedBox(height: 8),
                      if (st == 'new')
                        Row(children: [
                          Expanded(child: FilledButton(onPressed: () => Pay.I.accept(d.id, r, true), child: Text(tr('قبول وتفعيل')))),
                          const SizedBox(width: 8),
                          Expanded(child: OutlinedButton(onPressed: () => Pay.I.accept(d.id, r, false), child: Text(tr('رفض')))),
                        ])
                      else
                        Text(tr(st == 'ok' ? 'قُبل وفُعِّل' : 'رُفض'), textAlign: TextAlign.center, style: TextStyle(color: st == 'ok' ? kEmerald : const Color(0xFFC62828), fontWeight: FontWeight.w700)),
                    ]),
                  ),
                );
              }),
          ]);
        },
      );

  Widget _stripe() {
    final l = subs;
    if (l == null) return const Center(child: CircularProgressIndicator());
    if (l.isEmpty) return Center(child: Text(tr('لا اشتراكات بعد')));
    // the money by month
    final byMonth = <String, int>{};
    for (final s in l) {
      for (final p in (s['paid'] as List? ?? const [])) {
        final m = p as Map;
        final d = DateTime.fromMillisecondsSinceEpoch(((m['at'] as num?)?.toInt() ?? 0) * 1000);
        final k = '${d.year}/${d.month}';
        byMonth[k] = (byMonth[k] ?? 0) + ((m['amount'] as num?)?.toInt() ?? 0);
      }
    }
    return ListView(padding: EdgeInsets.only(bottom: barRoom(context) + 20), children: [
      GroupCard(title: tr('المدفوع في كل شهر'), children: [
        for (final e in byMonth.entries) ListTile(title: Text(e.key), trailing: Text('\$${(e.value / 100).toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.w800))),
      ]),
      GroupCard(title: '${tr('المشتركون')} (${ar(l.length)})', children: [
        for (final s in l)
          Builder(builder: (context) {
            // what he pays a month: as the server says, or his last payment
            final paid = (s['paid'] as List? ?? const []);
            final month = (s['amount'] as num?)?.toInt() ?? (paid.isEmpty ? 0 : ((paid.first as Map)['amount'] as num?)?.toInt() ?? 0);
            final lv = supportLevel(month);
            return ListTile(
              title: Row(children: [
                Flexible(child: Text('${s['name'] ?? s['email'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis)),
                if (lv > 0) Padding(padding: const EdgeInsetsDirectional.only(start: 6), child: SupportSeal(level: lv, size: 18)),
              ]),
              subtitle: Text('${s['sheikhName'] ?? ''} • ${s['status']}${month > 0 ? ' • ${money(month)} ${tr('في الشهر')}' : ''}'),
              trailing: Text('\$${(((s['total'] as num?) ?? 0) / 100).toStringAsFixed(2)}'),
            );
          }),
      ]),
    ]);
  }
}

/// For a sheikh (and the developer): who is subscribed to him, what each pays a month, and what
/// reaches him of it after Stripe's fee, the tax set aside and the running of the app, each shown.
class SheikhIncomeScreen extends StatefulWidget {
  final Sheikh s;
  const SheikhIncomeScreen(this.s, {super.key});
  @override
  State<SheikhIncomeScreen> createState() => _SheikhIncomeScreenState();
}

class _SheikhIncomeScreenState extends State<SheikhIncomeScreen> {
  List<Map<String, dynamic>>? _card;
  bool _asked = false;

  @override
  void initState() {
    super.initState();
    Pay.I.sheikhSubs(widget.s.id).then((v) {
      if (mounted) {
        setState(() {
          _card = v;
          _asked = true;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final soft = softInk(context);
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('مشتركو الحلقة ودعمهم'))),
      body: ListenableBuilder(
        listenable: MajlisCloud.I,
        builder: (context, _) {
          final mc = MajlisCloud.I;
          final now = DateTime.now().millisecondsSinceEpoch;
          // (name, cents a month, by card?)
          final rows = <(String, int, bool)>[
            for (final x in _card ?? const <Map<String, dynamic>>[])
              if (x['active'] == true) ('${x['name'] ?? ''}', (x['amount'] as num?)?.toInt() ?? 0, true),
            for (final e in mc.sup.entries)
              if ('${e.value['s']}' == widget.s.id && ((e.value['u'] as num?)?.toInt() ?? 0) > now)
                ('${e.value['n'] ?? ''}', (e.value['c'] as num?)?.toInt() ?? 0, false),
          ]..sort((a, b) => b.$2.compareTo(a.$2));
          var sum = const Cut(0, 0, 0, 0);
          for (final r in rows) {
            sum = sum + Cut.of(r.$2, card: r.$3, taxPct: mc.taxPct, appPct: mc.appPct);
          }
          String pct(double v) => v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1);
          Widget line(String t, int cents, {bool minus = false, bool strong = false}) => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
                child: Row(children: [
                  Expanded(child: Text(t, style: TextStyle(fontSize: 14.5, fontWeight: strong ? FontWeight.w800 : FontWeight.w500))),
                  Text('${minus && cents > 0 ? '−' : ''}\$${(cents / 100).toStringAsFixed(2)}',
                      style: TextStyle(fontSize: strong ? 17 : 14.5, fontWeight: strong ? FontWeight.w800 : FontWeight.w600, color: strong ? kEmerald : (minus ? soft : null))),
                ]),
              );
          return ListView(padding: EdgeInsets.only(bottom: barRoom(context) + 24), children: [
            GroupCard(title: tr('هذا الشهر'), children: [
              line(tr('ما دفعه المشتركون'), sum.paid),
              line(tr('رسوم Stripe (2.9% و30 سنتًا من كل دفعة بالبطاقة)'), sum.stripe, minus: true),
              if (mc.taxPct > 0) line('${tr('مخصّص الضريبة')} (${pct(mc.taxPct)}%)', sum.tax, minus: true),
              if (mc.appPct > 0) line('${tr('تشغيل التطبيق: التخزين السحابي والخوادم')} (${pct(mc.appPct)}%)', sum.app, minus: true),
              line(tr('الصافي الذي يصلك'), sum.net, strong: true),
            ]),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 6),
              child: Text(tr('البطاقات الصادرة خارج الولايات المتحدة تزيد رسومها عند Stripe 1.5%، فقد ينقص الصافي قليلًا عمّا هنا. والتحويل إلى الكريمي لا رسوم عليه من Stripe.'),
                  style: TextStyle(fontSize: 12, height: 1.7, color: soft)),
            ),
            GroupCard(title: '${tr('المشتركون')} (${ar(rows.length)})', children: [
              if (rows.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(22),
                  child: Text(tr(_asked ? 'لا مشتركين بعد. يظهرون هنا مع أول اشتراك.' : '…'), textAlign: TextAlign.center, style: TextStyle(color: soft)),
                ),
              for (final r in rows)
                Builder(builder: (context) {
                  final cut = Cut.of(r.$2, card: r.$3, taxPct: mc.taxPct, appPct: mc.appPct);
                  final lv = supportLevel(r.$2);
                  return ListTile(
                    title: Row(children: [
                      Flexible(child: Text(r.$1.isEmpty ? tr('مشترك') : r.$1, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700))),
                      if (lv > 0) Padding(padding: const EdgeInsetsDirectional.only(start: 6), child: SupportSeal(level: lv, size: 18)),
                    ]),
                    subtitle: Text('${tr(r.$3 ? 'بالبطاقة' : 'الكريمي')} • ${tr('يصلك منه')} ${money(cut.net)}', style: const TextStyle(fontSize: 12.5)),
                    trailing: Text('${money(r.$2)} ${tr('في الشهر')}', style: const TextStyle(fontWeight: FontWeight.w800)),
                  );
                }),
            ]),
          ]);
        },
      ),
    );
  }
}
