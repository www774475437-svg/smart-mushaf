import 'package:flutter/material.dart' hide Icon, MaterialPageRoute;
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/cloud.dart';
import '../services/majlis_store.dart' show kSite;
import '../services/promo.dart';
import '../services/refs.dart';
import '../services/settings.dart';
import 'account.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'page_route.dart';

/// «مسابقة العمرة»: the page behind the developer's card at the head of «تصفح». The reader registers
/// his name once, shares the app through his own link, and sees what came of the link; the prize, its
/// last day and how the winner is chosen are the developer's own words, written from his box. The
/// registration reaches the developer as a message in his own inbox, by the way readers already write
/// to him; nothing of it is shown to anyone else.
class UmrahScreen extends StatefulWidget {
  const UmrahScreen({super.key});
  @override
  State<UmrahScreen> createState() => _UmrahScreenState();
}

class _UmrahScreenState extends State<UmrahScreen> {
  final _name = TextEditingController();
  final _land = TextEditingController();
  final _reach = TextEditingController();
  String _code = '';
  (int, int)? _count;
  bool _loading = true, _busy = false, _done = false;
  String _as = '';

  @override
  void initState() {
    super.initState();
    Cloud.I.addListener(_again);
    PromoStore.I.addListener(_again);
    _load();
  }

  @override
  void dispose() {
    Cloud.I.removeListener(_again);
    PromoStore.I.removeListener(_again);
    _name.dispose();
    _land.dispose();
    _reach.dispose();
    super.dispose();
  }

  void _again() {
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    final c = await Refs.code();
    if (!mounted) return;
    setState(() {
      _code = c;
      _as = p.getString('umrahName') ?? '';
      _done = _as.isNotEmpty;
    });
    final n = await Refs.mine();
    if (!mounted) return;
    setState(() {
      _count = n;
      _loading = false;
    });
  }

  String get _link => '${kSite}go.html${_code.isEmpty ? '' : '?r=$_code'}';

  void _share() => Share.share('تطبيق «تبيان القرآن»: مصحف وتسميع وتفاسير وأذكار، بلا إعلانات.\n$_link');

  Future<void> _register() async {
    final name = _name.text.trim(), land = _land.text.trim(), reach = _reach.text.trim();
    if (name.length < 3) return toast(context, tr('اكتب اسمك'));
    if (land.isEmpty) return toast(context, tr('اكتب بلدك'));
    if (reach.length < 5) return toast(context, tr('اكتب رقمًا أو وسيلة نتواصل بها معك إن فزت'));
    if (!Cloud.I.signedIn) return toast(context, tr('ادخل بحسابك أولًا'));
    setState(() => _busy = true);
    final err = await Cloud.I.dmSend(Cloud.I.uid, 'تسجيل في مسابقة العمرة\nالاسم: $name\nالبلد: $land\nللتواصل: $reach\nرمز رابطه: $_code');
    if (!mounted) return;
    if (err != null) {
      setState(() => _busy = false);
      return toast(context, tr(err));
    }
    final p = await SharedPreferences.getInstance();
    await p.setString('umrahName', name);
    if (!mounted) return;
    HapticFeedback.mediumImpact();
    setState(() {
      _busy = false;
      _done = true;
      _as = name;
    });
  }

  Widget _step(int n, String title, String text) {
    final brown = brownOf(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 30,
          height: 30,
          alignment: Alignment.center,
          decoration: BoxDecoration(shape: BoxShape.circle, color: brown.withValues(alpha: 0.13)),
          child: Text(ar(n), style: TextStyle(color: brown, fontWeight: FontWeight.w800, fontSize: 14.5, height: 1.2)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, height: 1.5)),
            Text(text, style: TextStyle(fontSize: 13, height: 1.7, color: softInk(context))),
          ]),
        ),
      ]),
    );
  }

  Widget _num(IconData icon, int? n, String label) => SoftCard(
        radius: 22,
        padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
        child: Column(children: [
          Icon(icon, color: brownOf(context), size: 24),
          const SizedBox(height: 6),
          _loading
              ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.2))
              : Text(n == null ? '-' : ar(n), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, height: 1.2)),
          const SizedBox(height: 2),
          Text(label, textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: softInk(context), fontWeight: FontWeight.w600)),
        ]),
      );

  Widget _field(TextEditingController c, String label, {TextInputType? type, int max = 40}) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(
          controller: c,
          keyboardType: type,
          maxLength: max,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(labelText: tr(label), counterText: ''),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final ad = PromoStore.I;
    final soft = softInk(context);
    final tone = paneTone(context);
    final title = ad.title.trim().isEmpty ? tr('مسابقة العمرة') : ad.title.trim();
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('مسابقة العمرة'))),
      body: ListView(padding: EdgeInsets.fromLTRB(16, 8, 16, barRoom(context) + 24), children: [
        DarkHead(
          padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              TintSquare(Sf.mosque_rounded, tone, size: 54),
              const SizedBox(width: 14),
              Expanded(child: Text(title, style: TextStyle(color: paneInk(context), fontSize: 22, fontWeight: FontWeight.w800, height: 1.5))),
            ]),
            if (ad.text.trim().isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(ad.text.trim(), style: TextStyle(color: soft, fontSize: 14, height: 1.8)),
            ],
            const SizedBox(height: 16),
            GoldButton(label: tr('انشر رابطك'), icon: Sf.ios_share_rounded, onTap: _share),
          ]),
        ),
        const SizedBox(height: 14),
        SoftCard(
          radius: 24,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr('كيف تشارك'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: soft)),
            _step(1, tr('سجّل اسمك'), tr('مرة واحدة، من الخانة أسفل هذه الصفحة.')),
            _step(2, tr('انشر رابطك'), tr('لك رابط خاص بك يفتح صفحة التطبيق في متجر كل هاتف.')),
            _step(3, tr('يُحسب لك كل من جاء عن طريقك'), tr('ويظهر عددهم هنا، ولك مثل أجر من قرأ بسببك بإذن الله.')),
          ]),
        ),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(child: _num(Sf.touch_app_rounded, _count?.$1, tr('فتحوا رابطك'))),
          const SizedBox(width: 12),
          Expanded(child: _num(Sf.group_add_rounded, _count?.$2, tr('انضموا عن طريقك'))),
        ]),
        const SizedBox(height: 14),
        SoftCard(
          radius: 24,
          padding: const EdgeInsets.fromLTRB(16, 14, 10, 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr('رابطك'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: soft)),
            const SizedBox(height: 6),
            Row(children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                  decoration: BoxDecoration(color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.06), borderRadius: BorderRadius.circular(14)),
                  child: Text(_link, maxLines: 1, overflow: TextOverflow.ellipsis, textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 13)),
                ),
              ),
              IconButton(
                tooltip: tr('نسخ'),
                icon: const Icon(Sf.copy_rounded),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: _link));
                  if (context.mounted) toast(context, tr('تم النسخ'));
                },
              ),
            ]),
          ]),
        ),
        const SizedBox(height: 14),
        // his registration
        SoftCard(
          radius: 24,
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: _done
              ? Row(children: [
                  const TintSquare(Sf.check_rounded, Color(0xFF3E8E6B), size: 42),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(tr('أنت مسجَّل في المسابقة'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, height: 1.5)),
                      Text('${tr('باسم')} $_as', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: soft, height: 1.6)),
                    ]),
                  ),
                ])
              : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(tr('سجّل مشاركتك'), style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, height: 1.5)),
                  Text(tr('يصل ما تكتبه هنا إلى مطوّر التطبيق وحده، ليتواصل معك إن فزت.'), style: TextStyle(fontSize: 12.5, color: soft, height: 1.7)),
                  const SizedBox(height: 12),
                  _field(_name, 'الاسم'),
                  _field(_land, 'البلد'),
                  _field(_reach, 'رقم الهاتف أو وسيلة التواصل', type: TextInputType.phone, max: 30),
                  const SizedBox(height: 4),
                  if (!Cloud.I.signedIn)
                    SoftButton(
                        label: tr('ادخل بحسابك لتسجّل'),
                        icon: Sf.person_outline_rounded,
                        soft: true,
                        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AccountScreen())))
                  else
                    SoftButton(label: tr(_busy ? 'جارٍ التسجيل…' : 'سجّل مشاركتي'), icon: Sf.check_rounded, onTap: _busy ? null : _register),
                ]),
        ),
        if (ad.terms.trim().isNotEmpty) ...[
          const SizedBox(height: 14),
          SoftCard(
            radius: 24,
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr('شروط المسابقة'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: soft)),
              const SizedBox(height: 6),
              Text(ad.terms.trim(), style: const TextStyle(fontSize: 14, height: 1.9)),
            ]),
          ),
        ],
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 12, 8, 0),
          child: Text(tr('هذه المسابقة من مطوّر التطبيق وحده، وليست Apple ولا Google طرفًا فيها ولا راعية لها.'),
              textAlign: TextAlign.center, style: TextStyle(fontSize: 11.5, color: soft, height: 1.7)),
        ),
      ]),
    );
  }
}
