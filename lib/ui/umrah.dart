import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Icon, MaterialPageRoute;
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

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

  String get _words => 'تطبيق «تبيان القرآن»: مصحف وتسميع وتفاسير وأذكار، بلا إعلانات.';

  void _share() => Share.share('$_words\n$_link');

  /// Straight to where most of the sharing happens, the words and the link already written.
  void _to(String where) {
    final t = Uri.encodeComponent('$_words\n$_link');
    final u = where == 'wa' ? 'https://wa.me/?text=$t' : 'https://t.me/share/url?url=${Uri.encodeComponent(_link)}&text=${Uri.encodeComponent(_words)}';
    launchUrl(Uri.parse(u), mode: LaunchMode.externalApplication).catchError((_) => false);
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _link));
    if (mounted) toast(context, tr('تم النسخ'));
  }

  /// The steps of sharing: each a number of people reached through his link.
  static const _marks = [1, 5, 10, 25, 50, 100];

  Widget _way(IconData icon, String label, VoidCallback f) => Expanded(
        child: Pulse(
          low: 0.94,
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () {
              HapticFeedback.selectionClick();
              f();
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: brownOf(context).withValues(alpha: 0.11),
                    border: Border.all(color: brownOf(context).withValues(alpha: 0.16)),
                  ),
                  child: Icon(icon, color: brownOf(context), size: 23),
                ),
                const SizedBox(height: 6),
                Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
              ]),
            ),
          ),
        ),
      );

  /// How far his sharing has gone: the people who opened his link against the next step.
  Widget _progress() {
    final brown = brownOf(context);
    final n = _count?.$1 ?? 0;
    final next = _marks.firstWhere((m) => m > n, orElse: () => _marks.last);
    final prev = _marks.lastWhere((m) => m <= n, orElse: () => 0);
    final t = next == prev ? 1.0 : ((n - prev) / (next - prev)).clamp(0.0, 1.0);
    return SoftCard(
      radius: 24,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(tr('درجات النشر'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: softInk(context)))),
          Text(n >= _marks.last ? tr('بلغتَ أعلى درجة') : '${tr('بقي')} ${ar(next - n)} ${tr('لتبلغ')} ${ar(next)}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: brown)),
        ]),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: Stack(children: [
            Container(height: 9, color: brown.withValues(alpha: 0.12)),
            FractionallySizedBox(
              widthFactor: _loading ? 0 : math.max(t, n > 0 ? 0.04 : 0.0),
              child: Container(height: 9, decoration: BoxDecoration(gradient: LinearGradient(colors: [Color.lerp(brown, const Color(0xFFC9A24A), 0.7)!, brown]))),
            ),
          ]),
        ),
        const SizedBox(height: 12),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          for (final m in _marks)
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: n >= m ? brown : Colors.transparent,
                border: Border.all(color: n >= m ? brown : brown.withValues(alpha: 0.28), width: 1.4),
              ),
              child: n >= m
                  ? const Icon(Sf.check_rounded, color: Colors.white, size: 19)
                  : Text(ar(m), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: brown, height: 1.2)),
            ),
        ]),
      ]),
    );
  }

  /// His place in the contest once he has registered: a card like a permit, with his name, the number
  /// of his taking part and what came of his link.
  Widget _permit() {
    const ink = Color(0xFFF6EBD0);
    return ClipRRect(
      borderRadius: BorderRadius.circular(26),
      child: CustomPaint(
        painter: _Lattice(),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const KaabaMark(size: 44, onDark: true),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr('بطاقة المشاركة'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: ink.withValues(alpha: 0.72))),
                  Text(_as, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: ink, height: 1.5)),
                ]),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: ink.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(12), border: Border.all(color: ink.withValues(alpha: 0.25))),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Sf.check_rounded, size: 14, color: ink),
                  const SizedBox(width: 4),
                  Text(tr('مسجَّل'), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: ink)),
                ]),
              ),
            ]),
            const SizedBox(height: 14),
            Container(height: 1, color: ink.withValues(alpha: 0.18)),
            const SizedBox(height: 12),
            Row(children: [
              for (final (label, value) in [(tr('رقم المشاركة'), _code.toUpperCase()), (tr('فتحوا رابطك'), _count == null ? '-' : ar(_count!.$1)), (tr('انضموا'), _count == null ? '-' : ar(_count!.$2))])
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(label, style: TextStyle(fontSize: 11.5, color: ink.withValues(alpha: 0.7), fontWeight: FontWeight.w600)),
                    const SizedBox(height: 2),
                    Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: ink, height: 1.3)),
                  ]),
                ),
            ]),
          ]),
        ),
      ),
    );
  }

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
              const KaabaMark(size: 56),
              const SizedBox(width: 14),
              Expanded(child: Text(title, style: TextStyle(color: paneInk(context), fontSize: 22, fontWeight: FontWeight.w800, height: 1.5))),
            ]),
            if (ad.daysLeft != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsetsDirectional.fromSTEB(10, 5, 12, 5),
                decoration: BoxDecoration(color: tone.withValues(alpha: 0.11), borderRadius: BorderRadius.circular(14)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Sf.schedule_rounded, size: 15, color: tone),
                  const SizedBox(width: 6),
                  Text(ad.daysLeft! > 0 ? '${tr('بقي')} ${ar(ad.daysLeft!)} ${tr('يومًا')}' : tr('انتهت المسابقة'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: tone)),
                ]),
              ),
            ],
            if (ad.text.trim().isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(ad.text.trim(), style: TextStyle(color: soft, fontSize: 14, height: 1.8)),
            ],
            const SizedBox(height: 16),
            GoldButton(label: tr('انشر رابطك'), icon: Sf.ios_share_rounded, onTap: _share),
            const SizedBox(height: 10),
            Row(children: [
              _way(Sf.question_answer_rounded, tr('واتساب'), () => _to('wa')),
              _way(Sf.send_rounded, tr('تيليجرام'), () => _to('tg')),
              _way(Sf.copy_rounded, tr('نسخ الرابط'), _copy),
              _way(Sf.ios_share_rounded, tr('غير ذلك'), _share),
            ]),
          ]),
        ),
        if (_done) ...[
          const SizedBox(height: 14),
          _permit(),
        ],
        const SizedBox(height: 14),
        _progress(),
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
        // his registration; once done, his card stands at the head of the page instead
        if (!_done)
        SoftCard(
          radius: 24,
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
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

/// The Kaaba as the mark of the contest: its black cloth, the gold band round its upper part and its
/// door, on a pale disc rimmed in gold (or, on a dark card, on a disc of pale gold).
class KaabaMark extends StatelessWidget {
  final double size;
  final bool onDark;
  const KaabaMark({super.key, this.size = 52, this.onDark = false});
  @override
  Widget build(BuildContext context) => SizedBox(width: size, height: size, child: CustomPaint(painter: _KaabaPaint(onDark, isDark(context))));
}

class _KaabaPaint extends CustomPainter {
  final bool onDark, night;
  _KaabaPaint(this.onDark, this.night);
  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, c = s.center(Offset.zero);
    const gold = Color(0xFFC9A24A), band = Color(0xFFD9B759);
    canvas.drawCircle(c, w / 2 - 1, Paint()..color = onDark ? const Color(0xFFF6EBD0) : (night ? const Color(0xFF2A251D) : const Color(0xFFFFFBF1)));
    canvas.drawCircle(c, w / 2 - 1, Paint()..style = PaintingStyle.stroke..strokeWidth = w * 0.045..color = gold);
    final kb = Rect.fromCenter(center: c + Offset(0, w * 0.01), width: w * 0.47, height: w * 0.50);
    canvas.drawRRect(RRect.fromRectAndRadius(kb.shift(Offset(0, w * 0.02)), Radius.circular(w * 0.05)), Paint()..color = Colors.black.withValues(alpha: 0.22)..maskFilter = MaskFilter.blur(BlurStyle.normal, w * 0.03));
    canvas.drawRRect(RRect.fromRectAndRadius(kb, Radius.circular(w * 0.05)), Paint()..shader = ui.Gradient.linear(kb.topLeft, kb.bottomRight, const [Color(0xFF2E2A22), Color(0xFF0D0B08)]));
    canvas.drawRect(Rect.fromLTWH(kb.left, kb.top + kb.height * 0.22, kb.width, kb.height * 0.15), Paint()..color = band);
    canvas.drawRect(Rect.fromLTWH(kb.left, kb.top + kb.height * 0.275, kb.width, kb.height * 0.04), Paint()..color = const Color(0xFF8A6A1E));
    for (var i = 0; i < 4; i++) {
      canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(kb.left + kb.width * (0.11 + i * 0.212), kb.top + kb.height * 0.46, kb.width * 0.14, kb.height * 0.07), Radius.circular(w * 0.01)),
          Paint()..color = band.withValues(alpha: 0.85));
    }
    canvas.drawRRect(
        RRect.fromRectAndCorners(Rect.fromLTWH(kb.right - kb.width * 0.40, kb.bottom - kb.height * 0.40, kb.width * 0.22, kb.height * 0.34), topLeft: Radius.circular(w * 0.02), topRight: Radius.circular(w * 0.02)),
        Paint()..color = band);
    canvas.drawRect(Rect.fromLTWH(kb.left + 1, kb.bottom - kb.height * 0.07, kb.width - 2, kb.height * 0.04), Paint()..color = Colors.white.withValues(alpha: 0.2));
  }

  @override
  bool shouldRepaint(_KaabaPaint o) => o.onDark != onDark || o.night != night;
}

/// The ground of the participant's card: a warm dark pane with a fine lattice of eight-pointed forms in
/// faint gold, as the gates of the Two Mosques are worked.
class _Lattice extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final r = Offset.zero & s;
    canvas.drawRect(r, Paint()..shader = ui.Gradient.linear(r.topRight, r.bottomLeft, const [Color(0xFF4A3A22), Color(0xFF2A2116), Color(0xFF1C1610)], const [0, 0.6, 1]));
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = const Color(0xFFD9B759).withValues(alpha: 0.13);
    const u = 34.0;
    for (var y = -u; y < s.height + u; y += u) {
      for (var x = -u; x < s.width + u; x += u) {
        final c = Offset(x + u / 2, y + u / 2);
        // two squares, one turned an eighth of a turn: the eight-pointed form
        canvas.drawRect(Rect.fromCenter(center: c, width: u * 0.62, height: u * 0.62), line);
        final d = u * 0.62 / math.sqrt2;
        canvas.drawPath(
            Path()
              ..moveTo(c.dx, c.dy - d)
              ..lineTo(c.dx + d, c.dy)
              ..lineTo(c.dx, c.dy + d)
              ..lineTo(c.dx - d, c.dy)
              ..close(),
            line);
      }
    }
    canvas.drawRRect(RRect.fromRectAndRadius(r.deflate(5), const Radius.circular(21)), Paint()..style = PaintingStyle.stroke..strokeWidth = 1..color = const Color(0xFFD9B759).withValues(alpha: 0.35));
  }

  @override
  bool shouldRepaint(_Lattice o) => false;
}
