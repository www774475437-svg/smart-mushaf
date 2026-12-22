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
import 'browse_kit.dart' show softInk, barRoom;
import 'common.dart';
import 'majlis.dart' show dateText;
import 'durar_account.dart' show durarSignIn;
import 'glass_sheet.dart';
import 'page_route.dart';

String _price() => '\$${MajlisCloud.I.price}';

/// «اشترك» at a sheikh: the two ways to pay, and what the month means.
Future<void> showSubscribe(BuildContext context, Sheikh s) async {
  if (!Cloud.I.signedIn) {
    await durarSignIn(context);
    if (!Cloud.I.signedIn || !context.mounted) return;
  }
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (c) => _Subscribe(s),
  );
}

class _Subscribe extends StatefulWidget {
  final Sheikh s;
  const _Subscribe(this.s);
  @override
  State<_Subscribe> createState() => _SubscribeState();
}

class _SubscribeState extends State<_Subscribe> with WidgetsBindingObserver {
  bool _busy = false, _away = false;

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
    final (url, err) = await Pay.I.checkout(sheikhId: widget.s.id, sheikhName: widget.s.name, name: Cloud.I.user?.displayName ?? '');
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
    return SafeArea(
      top: false,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        SheetHeader(title: tr('الاشتراك في المجلس'), sub: widget.s.name),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('${_price()} ${tr('في الشهر')}', textAlign: TextAlign.center, style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: ink)),
            const SizedBox(height: 6),
            Text(tr('لا يبدأ شهرك إلا حين تنضمّ إلى الشيخ، فلا يضيع عليك يوم. ويتجدّد وحده كل شهر، وتلغيه متى شئت.'),
                textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: soft, height: 1.7)),
            const SizedBox(height: 18),
            way(
              icon: CupertinoIcons.creditcard,
              title: 'البطاقة أو Apple Pay أو Google Pay',
              sub: 'صفحة دفع آمنة من Stripe، تُفتح ثم تعود إلى التطبيق',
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
                  : () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => KuraimiScreen(widget.s))),
              trail: mc.kuraimi.isEmpty
                  ? Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(color: kGold.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(99)),
                      child: Text(tr('قريبًا'), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: kGoldDeep)),
                    )
                  : null,
            ),
            if (_away || _busy) ...[
              const SizedBox(height: 14),
              TextButton(onPressed: _busy ? null : _check, child: Text(tr('دفعتُ، تحقّق من اشتراكي'))),
            ],
          ]),
        ),
      ]),
    );
  }
}

/// Al-Kuraimi: the account to send to, then the photo of the receipt.
class KuraimiScreen extends StatefulWidget {
  final Sheikh s;
  const KuraimiScreen(this.s, {super.key});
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
    final x = await ImagePicker().pickImage(source: src, maxWidth: 1100, maxHeight: 1100, imageQuality: 62);
    if (x == null) return;
    final b = await x.readAsBytes();
    if (!mounted) return;
    if (b.length > 700 * 1024) {
      toast(context, tr('الصورة كبيرة جدًّا، صوّرها أقرب'));
      return;
    }
    setState(() => _img = b);
  }

  Future<void> _send() async {
    final b = _img;
    if (b == null) return;
    setState(() => _sending = true);
    final ok = await Pay.I.sendReceipt(jpeg: b, sheikhId: widget.s.id, sheikhName: widget.s.name, name: Cloud.I.user?.displayName ?? '', note: _note.text.trim());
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
            subtitle: Text('${_price()} ${tr('عن شهر واحد')}'),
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
              subtitle: on ? '${tr('عبر')} ${m['via'] == 'kuraimi' ? tr('الكريمي') : 'Stripe'} • ${tr('حتى')} ${dateText(until)}' : tr('اشترك من صفحة الشيخ'),
              trailing: const SizedBox.shrink(),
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
        SheetHeader(title: tr('لماذا تلغي؟'), sub: tr('يساعدنا جوابك على تحسين المجلس')),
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
                      Text('${r['name']}', style: const TextStyle(fontWeight: FontWeight.w800)),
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
          ListTile(
            title: Text('${s['name'] ?? s['email'] ?? ''}'),
            subtitle: Text('${s['sheikhName'] ?? ''} • ${s['status']}'),
            trailing: Text('\$${(((s['total'] as num?) ?? 0) / 100).toStringAsFixed(2)}'),
          ),
      ]),
    ]);
  }
}
