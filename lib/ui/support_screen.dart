import 'dart:typed_data';

import 'package:flutter/material.dart' hide Icon, MaterialPageRoute, showModalBottomSheet;
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';

import '../services/promo.dart';
import '../services/settings.dart';
import '../services/support.dart';
import '../services/use_time.dart' show useDay;
import 'about_screen.dart' show ShareAppScreen, SprigMark;
import 'browse_kit.dart';
import 'common.dart';
import 'fresh_line.dart';
import 'glass_sheet.dart';
import 'page_route.dart';

/// 10,893.
String _k(int n) {
  final s = '$n', b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return b.toString();
}

/// Dollars after Arabic words keep their sign before the number.
String _usd(int d) => '\u200E\$${_k(d)}';

Widget _head(BuildContext context, String t, {String sub = ''}) => Padding(
      padding: const EdgeInsets.fromLTRB(6, 24, 6, 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(tr(t), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: brownOf(context))),
        if (sub.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text(sub, style: TextStyle(fontSize: 12.5, color: softInk(context), height: 1.6))),
      ]),
    );

/// «ادعم التطبيق»: the amounts, then what the app does for people in true numbers, the pictures the developer put
/// there, and what the support is spent on.
class SupportScreen extends StatefulWidget {
  const SupportScreen({super.key});
  @override
  State<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends State<SupportScreen> {
  final _name = TextEditingController(), _note = TextEditingController();
  final pay = SupportPay.I, store = SupportStore.I;
  int _sum = 10;

  @override
  void initState() {
    super.initState();
    pay.addListener(_heard);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      store.watch();
      store.watchNums();
      pay.rest();
      pay.load();
    });
    SupportPay.lastName().then((v) {
      if (mounted && _name.text.isEmpty) _name.text = v;
    });
  }

  @override
  void dispose() {
    pay.removeListener(_heard);
    store.restNums();
    _name.dispose();
    _note.dispose();
    super.dispose();
  }

  PayStep _was = PayStep.idle;
  void _heard() {
    if (!mounted) return;
    final s = pay.step;
    if (s == _was) return;
    _was = s;
    if (s == PayStep.done) {
      _note.clear();
      _thanks(pay.made);
      pay.rest();
    } else if (s == PayStep.failed) {
      toast(context, tr('لم يتم الدفع. حاول مرة أخرى.'));
      pay.rest();
    } else if (s == PayStep.waiting) {
      toast(context, tr('طلبك عند المتجر، ويتم حين تكتمل الموافقة عليه.'));
      pay.rest();
    }
  }

  void _thanks(int d) => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (ctx) => SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 6, 24, 20),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const SprigMark(size: 84),
              const SizedBox(height: 14),
              Text(tr('جزاك الله خيرًا وبارك فيك'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, height: 1.5)),
              const SizedBox(height: 8),
              Text('${tr('وصل دعمك')} \u2066${pay.price(d)}\u2069. ${tr('نسأل الله أن يتقبّل منك وينفع بك.')}',
                  textAlign: TextAlign.center, style: TextStyle(fontSize: 15.5, height: 1.8, color: softInk(ctx))),
              const SizedBox(height: 20),
              SizedBox(width: double.infinity, child: SoftButton(label: tr('تم'), onTap: () => Navigator.of(ctx).pop())),
            ]),
          ),
        ),
      );

  Future<void> _other() async {
    final d = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 2, 18, 20),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(tr('مبلغ آخر'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(tr('هذه المبالغ التي يقبلها المتجر.'), style: TextStyle(fontSize: 13, color: softInk(ctx))),
            const SizedBox(height: 16),
            _grid([for (final d in kSupportMore) if (!pay.ready || pay.has(d)) _amount(ctx, d, on: d == _sum, onTap: () => Navigator.of(ctx).pop(d))], 4),
          ]),
        ),
      ),
    );
    if (d != null && mounted) setState(() => _sum = d);
  }

  Widget _grid(List<Widget> l, int cols) => LayoutBuilder(builder: (context, box) {
        final w = (box.maxWidth - 8 * (cols - 1)) / cols - 0.01;
        return Wrap(spacing: 8, runSpacing: 8, children: [for (final t in l) SizedBox(width: w, child: t)]);
      });

  Widget _amount(BuildContext context, int d, {required bool on, required VoidCallback onTap}) => _Pick(on: on, onTap: onTap, label: pay.price(d));

  @override
  Widget build(BuildContext context) {
    final soft = softInk(context);
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('ادعم التطبيق'))),
      body: ListenableBuilder(
        listenable: Listenable.merge([pay, store]),
        builder: (context, _) {
          final more = kSupportMore.contains(_sum);
          return ListView(padding: EdgeInsets.fromLTRB(16, 8, 16, barRoom(context) + 24), children: [
            _Head(store),
            const SizedBox(height: 14),
            // all of the paying in one pane: the amount, the name, the button
            SoftCard(
              radius: 28,
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(tr('اختر المبلغ'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 14),
                if (pay.closed) ...[
                  Text(tr('لم يُفتح المتجر على هذا الهاتف الآن. تأكد من الإنترنت، ومن دخولك إلى حسابك في المتجر.'), textAlign: TextAlign.center, style: TextStyle(fontSize: 14.5, height: 1.8, color: soft)),
                  const SizedBox(height: 14),
                  SoftButton(label: tr('أعد المحاولة'), soft: true, height: 46, onTap: pay.load),
                ] else ...[
                  _grid([
                    for (final d in kSupportMain) _amount(context, d, on: d == _sum, onTap: () => setState(() => _sum = d)),
                    _Pick(on: more, onTap: _other, label: more ? pay.price(_sum) : tr('مبلغ آخر')),
                  ], 4),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _name,
                    maxLength: 36,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(
                        hintText: tr('اسمك (اختياري)'),
                        counterText: '',
                        prefixIcon: const Icon(Sf.person_outline_rounded),
                        filled: true,
                        fillColor: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.045)),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _note,
                    maxLength: 240,
                    minLines: 1,
                    maxLines: 4,
                    decoration: InputDecoration(
                        hintText: tr('رسالة مع دعمك (اختيارية)'),
                        helperText: tr('يراهما المطوّر وحده'),
                        counterText: '',
                        prefixIcon: const Icon(Sf.edit_outlined),
                        filled: true,
                        fillColor: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.045)),
                  ),
                  const SizedBox(height: 14),
                  GoldButton(
                    label: pay.step == PayStep.busy || !pay.ready ? tr('لحظة…') : '${tr('ساهم بمبلغ')} \u2066${pay.price(_sum)}\u2069',
                    onTap: pay.step == PayStep.busy || !pay.ready ? null : () => pay.has(_sum) ? pay.give(_sum, _name.text, _note.text) : toast(context, tr('هذا المبلغ غير متاح في متجرك، اختر غيره.')),
                  ),
                  const SizedBox(height: 10),
                  Text(tr('يُدفع مرة واحدة، من حسابك في متجر هاتفك.'), textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: soft, height: 1.6)),
                ],
              ]),
            ),
            if (store.pics.isNotEmpty) ...[
              _head(context, 'صور من الإعلانات'),
              SupportPics(store.pics),
            ],
            _head(context, 'كيف يصل دعمك؟'),
            SoftCard(
              radius: 28,
              padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                _Step(1, store.word('s1')),
                _Step(2, store.word('s2')),
                _Step(3, store.word('s3'), last: true),
                Padding(padding: const EdgeInsets.only(top: 14), child: Text(tr(store.word('about')), textAlign: TextAlign.center, style: TextStyle(fontSize: 13.5, height: 1.8, color: soft))),
              ]),
            ),
            const SizedBox(height: 14),
            GoldPane(
              radius: 28,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 22, 18, 18),
                child: Column(children: [
                  Text(tr('«مَن دَلَّ على خيرٍ فله مثلُ أجرِ فاعلِه»'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, height: 1.8, color: kPaleGold)),
                  Text(tr('رواه مسلم'), style: const TextStyle(fontSize: 12.5, color: kCream)),
                  const SizedBox(height: 14),
                  Text(tr('ومن لم يستطع فلينشر التطبيق، فهو من الدلالة على الخير.'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 13.5, color: kCream, height: 1.7)),
                  const SizedBox(height: 14),
                  GoldButton(label: tr('شارك التطبيق'), line: true, height: 50, onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ShareAppScreen()))),
                ]),
              ),
            ),
          ]);
        },
      ),
    );
  }
}

/// The words on the dark pane: the pale gold of its titles and the cream of what is under them.
const Color kPaleGold = Color(0xFFF1D9A6), kCream = Color(0xFFD9CDB4);

/// The pane of «ادعم التطبيق», the colours of the app's own mark: near black with the gold's warmth at its head, a
/// lattice of thin rings hardly seen, and a gilt edge. The same by day and by night.
class GoldPane extends StatelessWidget {
  final Widget child;
  final double radius;
  const GoldPane({super.key, required this.child, this.radius = 28});
  @override
  Widget build(BuildContext context) => Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          gradient: const RadialGradient(center: Alignment(0, -0.75), radius: 1.35, colors: [Color(0xFF4A3920), Color(0xFF261D12), Color(0xFF15110B)], stops: [0, 0.5, 1]),
          boxShadow: [BoxShadow(color: const Color(0xFF2A1E0C).withValues(alpha: 0.22), blurRadius: 20, offset: const Offset(0, 9))],
        ),
        foregroundDecoration: BoxDecoration(borderRadius: BorderRadius.circular(radius), border: Border.all(color: const Color(0xFFD2AC62).withValues(alpha: 0.55), width: 0.9)),
        child: CustomPaint(painter: const _Rings(), child: Material(type: MaterialType.transparency, child: child)),
      );
}

/// Thin rings crossing one another, as on the leaves of the app's pictures in the stores.
class _Rings extends CustomPainter {
  const _Rings();
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7
      ..color = const Color(0xFFE9CF8E).withValues(alpha: 0.075);
    const r = 46.0;
    for (var y = 0.0; y < s.height + r; y += r) {
      for (var x = (y / r).round().isEven ? 0.0 : r; x < s.width + r; x += r * 2) {
        c.drawCircle(Offset(x, y), r, p);
      }
    }
  }

  @override
  bool shouldRepaint(_Rings old) => false;
}

/// A button of the same gold; [line]: only its edge, for the second one of a page.
class GoldButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final bool line;
  final double height;
  const GoldButton({super.key, required this.label, this.onTap, this.line = false, this.height = 58});
  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(height / 2);
    return Opacity(
      opacity: onTap == null ? 0.55 : 1,
      child: Pulse(
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: r,
            gradient: line ? null : const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF3DFA9), Color(0xFFD9B566), Color(0xFFC1974A)], stops: [0, 0.55, 1]),
            border: Border.all(color: line ? const Color(0xFFD9B566).withValues(alpha: 0.8) : Colors.white.withValues(alpha: 0.5), width: 1),
            boxShadow: line ? null : [BoxShadow(color: const Color(0xFFB8893A).withValues(alpha: 0.34), blurRadius: 16, offset: const Offset(0, 7))],
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: r,
              onTap: onTap,
              child: SizedBox(
                height: height,
                width: double.infinity,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    child: FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1, style: TextStyle(fontSize: line ? 16 : 18.5, fontWeight: FontWeight.w800, color: line ? kPaleGold : const Color(0xFF2A2014)))),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The app's golden book with a glow under it.
class _Book extends StatelessWidget {
  final double size;
  const _Book(this.size);
  @override
  Widget build(BuildContext context) => SizedBox(
        width: size * 1.2,
        height: size,
        child: Stack(alignment: Alignment.center, children: [
          Container(
            decoration: const BoxDecoration(gradient: RadialGradient(colors: [Color(0x66E9CF8E), Color(0x22E9CF8E), Color(0x00E9CF8E)], stops: [0, 0.5, 1])),
          ),
          Image.asset('assets/images/book.png', width: size, filterQuality: FilterQuality.medium),
        ]),
      );
}

/// A short title on one line, made a little smaller on a narrow phone; a long one takes its lines.
Widget _oneLine(String t, TextStyle s) =>
    t.length < 30 ? FittedBox(fit: BoxFit.scaleDown, child: Text(t, maxLines: 1, style: s)) : Text(t, textAlign: TextAlign.center, style: s);

/// What the numbers are of, in words. Today's say the hour they were counted at; once that day is over they are a day
/// like any other.
String supportWhen(SupportNums n) {
  final t = DateTime.fromMillisecondsSinceEpoch(n.at);
  switch (n.span) {
    case 'now' when n.day == useDay():
      return '${tr('اليوم من 12 ليلًا بتوقيت كل بلد، حتى الساعة')} ${t.hour % 12 == 0 ? 12 : t.hour % 12}:${t.minute.toString().padLeft(2, '0')} ${AppSettings.I.lang == 'ar' ? (t.hour < 12 ? 'ص' : 'م') : (t.hour < 12 ? 'AM' : 'PM')}';
    case 'w':
      return '${tr('في آخر 7 أيام، إلى')} ${supportDay(n.day)}';
    case 'm':
      return '${tr('في آخر 30 يومًا، إلى')} ${supportDay(n.day)}';
    case 'all':
      return '${tr('منذ بدء العدّ إلى')} ${t.day}/${t.month}/${t.year}';
    default:
      return '${tr('في يوم واحد')}: ${supportDay(n.day)}';
  }
}

/// The head of the page: the book, what it is for, and what the app does for people in true numbers.
class _Head extends StatelessWidget {
  final SupportStore s;
  const _Head(this.s);
  @override
  Widget build(BuildContext context) {
    final n = s.nums;
    Widget num(int v, String label) => Expanded(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            FittedBox(fit: BoxFit.scaleDown, child: Text(_k(v), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, height: 1.3, color: kPaleGold))),
            FittedBox(fit: BoxFit.scaleDown, child: Text(tr(label), maxLines: 1, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: kCream))),
          ]),
        );
    Widget rule() => Container(width: 0.7, height: 36, margin: const EdgeInsets.symmetric(horizontal: 6), color: const Color(0xFFE9CF8E).withValues(alpha: 0.28));
    return GoldPane(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
        child: Column(children: [
          _Book(MediaQuery.sizeOf(context).height < 700 ? 84 : 112),
          const SizedBox(height: 4),
          _oneLine(tr(s.word('line')), const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, height: 1.5, color: kPaleGold)),
          const SizedBox(height: 6),
          for (final (i, l) in tr(s.word('sub')).split('\n').indexed)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 6),
              child: Text(l, textAlign: TextAlign.center, style: TextStyle(fontSize: 14.5, height: 1.8, color: i == 0 ? kCream : kPaleGold, fontWeight: i == 0 ? FontWeight.w400 : FontWeight.w700)),
            ),
          if (n.people > 0) ...[
            Padding(padding: const EdgeInsets.symmetric(vertical: 16), child: Container(height: 0.7, color: const Color(0xFFE9CF8E).withValues(alpha: 0.22))),
            // how many times people came to the app: the largest number of the page, by itself over the three
            if (n.showVisits) ...[
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(_k(n.visits), maxLines: 1, style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w800, height: 1.15, color: kPaleGold)),
              ),
              Text(tr('زيارة للتطبيق'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, height: 1.6, color: kCream)),
              const SizedBox(height: 14),
            ],
            Row(children: [
              num(n.people, n.span == 'all' ? 'يستعملون التطبيق' : 'فتحوا التطبيق'),
              rule(),
              num(n.read, 'دقيقة قراءة'),
              rule(),
              num(n.listen, 'دقيقة استماع'),
            ]),
            const SizedBox(height: 8),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              // the green point stands only while the numbers are of this last half hour
              if (n.span == 'now' && DateTime.now().millisecondsSinceEpoch - n.at < 35 * 60000)
                Container(width: 7, height: 7, margin: const EdgeInsetsDirectional.only(end: 6), decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF6BBF7A))),
              Flexible(child: Text(supportWhen(n), textAlign: TextAlign.center, style: TextStyle(fontSize: 12, height: 1.5, color: kCream.withValues(alpha: 0.8)))),
            ]),
            // the different people of the last thirty days, each counted once
            if (n.month > 0 && n.span != 'm') ...[
              const SizedBox(height: 10),
              Text.rich(
                TextSpan(children: [
                  TextSpan(text: _k(n.month), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: kPaleGold)),
                  TextSpan(text: ' ${tr('شخصًا فتحوا التطبيق في آخر 30 يومًا')}'),
                ]),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13.5, height: 1.6, fontWeight: FontWeight.w600, color: kCream),
              ),
            ],
          ],
        ]),
      ),
    );
  }
}

/// The card of «ادعم التطبيق» in the strip at the head of «تصفح», to the measure of the other cards.
class SupportFace extends StatelessWidget {
  final VoidCallback? onTap;
  const SupportFace({super.key, this.onTap});
  @override
  Widget build(BuildContext context) => SizedBox(
        height: 148,
        child: GoldPane(
          radius: 26,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(8, 12, 16, 12),
              child: Row(children: [
                const _Book(92),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: Text(tr(SupportStore.I.word('line')), maxLines: 1, style: const TextStyle(color: kPaleGold, fontSize: 18.5, fontWeight: FontWeight.w800, height: 1.4))),
                    const SizedBox(height: 2),
                    Text(tr(SupportStore.I.word('short')), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: kCream, fontSize: 12.5, height: 1.6)),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsetsDirectional.fromSTEB(16, 6, 10, 6),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF3DFA9), Color(0xFFCBA254)]),
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Text(tr(SupportStore.I.word('btn')), style: const TextStyle(color: Color(0xFF2A2014), fontSize: 13, fontWeight: FontWeight.w800)),
                        const SizedBox(width: 2),
                        const FwdIcon(color: Color(0xFF2A2014), size: 15),
                      ]),
                    ),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      );
}

/// One of the three steps by which a support reaches a new reader.
class _Step extends StatelessWidget {
  final int n;
  final String t;
  final bool last;
  const _Step(this.n, this.t, {this.last = false});
  @override
  Widget build(BuildContext context) => IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Column(children: [
            Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFEFD79C), Color(0xFFC59C4E)])),
              child: Text(ar(n), style: const TextStyle(fontSize: 15.5, height: 1.2, fontWeight: FontWeight.w800, color: Color(0xFF2A2014))),
            ),
            if (!last) Expanded(child: Container(width: 1.4, margin: const EdgeInsets.symmetric(vertical: 3), color: const Color(0xFFC59C4E).withValues(alpha: 0.45))),
          ]),
          const SizedBox(width: 12),
          Expanded(child: Padding(padding: EdgeInsets.only(top: 2, bottom: last ? 0 : 20), child: Text(tr(t), style: const TextStyle(fontSize: 15.5, height: 1.7, fontWeight: FontWeight.w600)))),
        ]),
      );
}

/// One amount, pressed once; the chosen one is gilt.
class _Pick extends StatelessWidget {
  final bool on;
  final String label;
  final VoidCallback onTap;
  const _Pick({required this.on, required this.label, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: on,
      child: Pulse(
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 56,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            color: on ? null : cs.onSurface.withValues(alpha: 0.045),
            gradient: on ? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF1DBA2), Color(0xFFC9A052)]) : null,
            boxShadow: on ? [BoxShadow(color: const Color(0xFFB8893A).withValues(alpha: 0.32), blurRadius: 10, offset: const Offset(0, 4))] : null,
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: on ? const Color(0xFF2A2014) : cs.onSurface)))),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The pictures in a row that is drawn sideways, each as it was taken, with its line under it. One pressed fills
/// the screen; a film plays only when it is pressed.
class SupportPics extends StatelessWidget {
  final List<SupportPic> pics;
  const SupportPics(this.pics, {super.key});

  static Future<void> open(BuildContext context, SupportPic p) async {
    if (!p.film) {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => _PicScreen(p)));
      return;
    }
    final u = Uri.tryParse(p.link);
    if (u == null || u.scheme != 'https') return;
    if (RegExp(r'\.(mp4|m4v|mov)$', caseSensitive: false).hasMatch(u.path)) {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => _FilmScreen(p)));
    } else {
      try {
        await launchUrl(u, mode: LaunchMode.externalApplication);
      } catch (_) {}
    }
  }

  @override
  Widget build(BuildContext context) {
    final soft = softInk(context);
    return SizedBox(
      height: 392,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 2),
        itemCount: pics.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (context, i) {
          final p = pics[i];
          return SizedBox(
            width: 158,
            child: Column(children: [
              GestureDetector(
                onTap: () => open(context, p),
                child: Container(
                  height: 338,
                  width: 158,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.6)),
                  ),
                  child: p.film
                      ? Center(child: Icon(Sf.play_circle_fill_rounded, size: 56, color: brownOf(context)))
                      : SupportPicture(p, fit: BoxFit.contain),
                ),
              ),
              const SizedBox(height: 6),
              Expanded(child: Text(tr(p.cap), maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, height: 1.5, color: soft))),
            ]),
          );
        },
      ),
    );
  }
}

/// A picture of the row, from inside the app or as he added it.
class SupportPicture extends StatelessWidget {
  final SupportPic p;
  final BoxFit fit;
  const SupportPicture(this.p, {super.key, this.fit = BoxFit.cover});
  @override
  Widget build(BuildContext context) {
    if (p.asset.isNotEmpty) return Image.asset(p.asset, fit: fit, filterQuality: FilterQuality.medium, errorBuilder: (_, __, ___) => const SizedBox.shrink());
    return FutureBuilder<Uint8List?>(
      future: SupportStore.I.bytesOf(p),
      builder: (context, s) => s.data != null
          ? Image.memory(s.data!, fit: fit, gaplessPlayback: true, filterQuality: FilterQuality.medium, errorBuilder: (_, __, ___) => const SizedBox.shrink())
          : Center(
              child: s.connectionState == ConnectionState.done
                  ? Icon(Sf.image_outlined, size: 30, color: softInk(context))
                  : const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.2))),
    );
  }
}

class _PicScreen extends StatelessWidget {
  final SupportPic p;
  const _PicScreen(this.p);
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: GlassAppBar(title: Text(tr('صور من الإعلانات'))),
        body: SafeArea(
          child: Padding(
            padding: EdgeInsets.only(bottom: barRoom(context)),
            child: Column(children: [
              Expanded(child: InteractiveViewer(maxScale: 5, child: Center(child: SupportPicture(p, fit: BoxFit.contain)))),
              if (p.cap.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(20, 10, 20, 6), child: Text(tr(p.cap), textAlign: TextAlign.center, style: const TextStyle(height: 1.6))),
            ]),
          ),
        ),
      );
}

class _FilmScreen extends StatefulWidget {
  final SupportPic p;
  const _FilmScreen(this.p);
  @override
  State<_FilmScreen> createState() => _FilmScreenState();
}

class _FilmScreenState extends State<_FilmScreen> {
  VideoPlayerController? _c;
  bool _ready = false, _bad = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    try {
      final c = _c = VideoPlayerController.networkUrl(Uri.parse(widget.p.link));
      await c.initialize();
      if (!mounted) return;
      setState(() => _ready = true);
      await c.play();
    } catch (_) {
      if (mounted) setState(() => _bad = true);
    }
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('فيديو'))),
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, 8, 16, barRoom(context)),
          child: Column(children: [
            Expanded(
              child: Center(
                child: _bad
                    ? Text(tr('تعذّر تشغيل الفيديو. تأكد من الإنترنت.'), style: TextStyle(color: softInk(context)))
                    : !_ready || c == null
                        ? const CircularProgressIndicator(strokeWidth: 2.6)
                        : AspectRatio(
                            aspectRatio: c.value.aspectRatio > 0 ? c.value.aspectRatio : 9 / 16,
                            child: GestureDetector(
                              onTap: () => setState(() => c.value.isPlaying ? c.pause() : c.play()),
                              child: ClipRRect(borderRadius: BorderRadius.circular(22), child: VideoPlayer(c)),
                            ),
                          ),
              ),
            ),
            if (_ready && c != null) Padding(padding: const EdgeInsets.only(top: 10), child: VideoProgressIndicator(c, allowScrubbing: true, colors: VideoProgressColors(playedColor: brownOf(context)))),
            if (widget.p.cap.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text(tr(widget.p.cap), textAlign: TextAlign.center, style: const TextStyle(height: 1.6))),
          ]),
        ),
      ),
    );
  }
}

// ======================================================================= the developer's own page

/// «ادعم التطبيق» in the developer's box: who gave and how much, the words of the page, its pictures and films, and
/// whether it is shown.
class SupportDevScreen extends StatefulWidget {
  const SupportDevScreen({super.key});
  @override
  State<SupportDevScreen> createState() => _SupportDevScreenState();
}

class _SupportDevScreenState extends State<SupportDevScreen> {
  final s = SupportStore.I;
  late final Map<String, TextEditingController> _words = {for (final k in kSupportWords.keys) k: TextEditingController(text: s.raw(k))};
  List<Gift>? _l;
  bool _bad = false, _busy = false;

  /// Which of them the list shows: 0 all, 1 those with money in them, 2 the trials. And how many made on this very
  /// phone still wait to be sent.
  int _only = 0, _waitN = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      s.watch();
      PromoStore.I.watch();
      _load();
      s.freshNums().whenComplete(() {
        if (mounted) _count();
      });
    });
  }

  @override
  void dispose() {
    for (final c in _words.values) {
      c.dispose();
    }
    super.dispose();
  }

  /// What each choice would show, so he chooses with his eyes on them.
  Map<String, SupportNums?> _nums = const {};
  bool _counting = false;
  Future<void> _count() async {
    if (_counting) return;
    setState(() => _counting = true);
    // the week brings its days with it, and yesterday and today are then of the same count
    for (final k in const ['w', 'now', 'y', 'all', 'm']) {
      final n = await SupportNums.count(k);
      if (!mounted) return;
      setState(() => _nums = {..._nums, k: n ?? _nums[k]});
    }
    setState(() => _counting = false);
  }

  Future<void> _freshNums() async {
    await _count();
    final n = _nums[s.span];
    if (!mounted) return;
    if (n == null) return toast(context, tr('تعذّر العدّ الآن'));
    await _do(() => s.choose(s.span, had: n), ok: 'تجددت الأرقام');
  }

  Future<void> _load() async {
    try {
      // what was paid on this phone and has not reached the list is sent first, so that it stands in it
      final w = SupportPay.peek != null ? 0 : await SupportPay.sendWaiting();
      final l = await Gift.all();
      if (!mounted) return;
      setState(() {
        _l = l;
        _waitN = w;
        _bad = false;
      });
    } catch (_) {
      if (mounted) setState(() => _bad = true);
    }
  }

  Future<void> _do(Future<bool> Function() f, {String ok = 'حُفظ'}) async {
    if (_busy) return;
    setState(() => _busy = true);
    final r = await f();
    if (!mounted) return;
    setState(() => _busy = false);
    toast(context, tr(r ? ok : 'تعذّر الحفظ، تأكد من الإنترنت'));
  }

  Future<String?> _ask(String title, {String initial = '', String hint = ''}) async {
    final c = TextEditingController(text: initial);
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr(title)),
        content: TextField(controller: c, autofocus: true, maxLines: 3, minLines: 1, decoration: InputDecoration(hintText: tr(hint))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('إلغاء'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: Text(tr('حفظ'))),
        ],
      ),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => c.dispose());
    return v;
  }

  Future<void> _addPic() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1000, maxHeight: 2200, imageQuality: 78);
    if (x == null) return;
    final b = await x.readAsBytes();
    if (!mounted) return;
    if (b.length > 900 * 1024) {
      toast(context, tr('الصورة كبيرة جدًّا، اختر أصغر منها'));
      return;
    }
    final cap = await _ask('سطر تحت الصورة', hint: 'اكتبه أو اتركه فارغًا');
    if (cap == null) return;
    await _do(() => s.addPic(b, cap), ok: 'أُضيفت الصورة');
  }

  Future<void> _addFilm() async {
    final link = await _ask('رابط الفيديو', hint: 'https://');
    if (link == null || link.isEmpty || !mounted) return;
    if (Uri.tryParse(link)?.scheme != 'https') {
      toast(context, tr('اكتب رابطًا يبدأ بـ https'));
      return;
    }
    final cap = await _ask('سطر تحت الفيديو', hint: 'اكتبه أو اتركه فارغًا');
    if (cap == null) return;
    await _do(() => s.addFilm(link, cap), ok: 'أُضيف الفيديو');
  }

  @override
  Widget build(BuildContext context) {
    final soft = softInk(context);
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('ادعم التطبيق')), actions: [IconButton(tooltip: tr('تحديث'), icon: const Icon(Sf.refresh_rounded), onPressed: _load)]),
      body: ListenableBuilder(
        listenable: Listenable.merge([s, PromoStore.I]),
        builder: (context, _) => ListView(padding: EdgeInsets.fromLTRB(0, 8, 0, barRoom(context) + 24), children: [
          ..._gifts(context),
          GroupCard(title: tr('الأرقام التي يراها الناس'), children: [
            for (final (k, t) in const [('now', 'اليوم مباشرة'), ('y', 'أمس'), ('w', 'آخر أسبوع'), ('m', 'آخر شهر'), ('all', 'منذ بدء العدّ')])
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                selected: s.span == k,
                enabled: !_busy && (_nums[k] != null || _counting),
                title: Text(tr(t), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
                subtitle: Text(
                    _nums[k] != null
                        ? '${_k(_nums[k]!.people)} ${tr('شخص')} • ${_k(_nums[k]!.read)} ${tr('دقيقة قراءة')} • ${_k(_nums[k]!.listen)} ${tr('دقيقة استماع')}'
                            '${_nums[k]!.visits > 0 ? ' • ${_k(_nums[k]!.visits)} ${tr('زيارة')}' : ''}${_nums[k]!.month > 0 ? ' • ${_k(_nums[k]!.month)} ${tr('في 30 يومًا')}' : ''}'
                        : tr(_counting ? 'لحظة…' : k == 'm' ? 'لم يكتمل عدّ 30 يومًا بعد' : 'تعذّر العدّ الآن'),
                    style: TextStyle(fontSize: 12.5, height: 1.6, color: soft)),
                trailing: Icon(s.span == k ? Sf.check_circle_rounded : Sf.circle_outlined, color: s.span == k ? const Color(0xFF1E7A5A) : soft.withValues(alpha: 0.5)),
                onTap: _nums[k] == null ? null : () => _do(() => s.choose(k, had: _nums[k]), ok: 'ظهرت للناس'),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                SoftButton(label: tr(_counting ? 'لحظة…' : 'حدّث الأرقام الآن'), soft: true, height: 46, onTap: _counting || _busy ? null : _freshNums),
                const SizedBox(height: 10),
                // what the people see now, and of which hour it is
                FreshLine(s.nums.at, busy: _counting),
                Text(tr('«اليوم مباشرة» يتجدد كل نصف ساعة ما دام التطبيق مفتوحًا على هاتفك، ويرى الناس ساعة آخر تحديث. وغيره يتجدد كل ساعة.'), style: TextStyle(fontSize: 12, height: 1.7, color: soft)),
              ]),
            ),
          ]),
          GroupCard(title: tr('الإظهار'), children: [
            SwitchListTile(title: Text(tr('ظاهر للجميع')), subtitle: Text(tr('في الإعدادات و«المزيد»')), value: s.on, onChanged: _busy ? null : (v) => _do(() => s.save({'on': v}))),
            SwitchListTile(
                title: Text(tr('بطاقته في أعلى «تصفح»')),
                subtitle: Text(tr('مع البطاقات المتحركة')),
                value: PromoStore.I.cardOn('support'),
                onChanged: _busy ? null : (v) => _do(() => PromoStore.I.showCard('support', v))),
            GroupTile(icon: Sf.visibility_outlined, color: const Color(0xFF2F6C8A), title: tr('كما يراها القارئ'), onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SupportScreen()))),
          ]),
          GroupCard(title: tr('الكلام'), children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (final (k, label) in const [
                  ('line', 'العنوان'),
                  ('sub', 'الكلام تحت العنوان'),
                  ('short', 'كلام البطاقة المتحركة'),
                  ('btn', 'زر البطاقة المتحركة'),
                  ('s1', 'الخطوة الأولى'),
                  ('s2', 'الخطوة الثانية'),
                  ('s3', 'الخطوة الثالثة'),
                  ('about', 'السطر تحت الخطوات'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: TextField(controller: _words[k], minLines: 1, maxLines: 8, decoration: InputDecoration(labelText: tr(label))),
                  ),
                SoftButton(
                  label: tr(_busy ? 'لحظة…' : 'حفظ الكلام'),
                  height: 48,
                  onTap: _busy
                      ? null
                      : () => _do(() => s.save({
                            // what is left as the app has it is not written, so a later version may better it
                            for (final e in _words.entries) e.key: e.value.text.trim() == kSupportWords[e.key] ? '' : e.value.text.trim(),
                          })),
                ),
                const SizedBox(height: 8),
                Text(tr('إن تركت خانةً فارغة رجع كلام التطبيق.'), style: TextStyle(fontSize: 12, height: 1.7, color: soft)),
                Text(tr('لا تكتب «تبرّع» ولا «صدقة»: لا يقبلها المتجران إلا من جمعية خيرية مسجّلة، وقد يُرفض التطبيق بسببها.'), style: TextStyle(fontSize: 12, height: 1.7, color: soft)),
              ]),
            ),
          ]),
          GroupCard(title: tr('الصور والفيديو'), children: [
            for (final (i, p) in s.pics.indexed)
              ListTile(
                contentPadding: const EdgeInsetsDirectional.only(start: 14, end: 4),
                leading: SizedBox(width: 34, height: 60, child: p.film ? Icon(Sf.play_circle_fill_rounded, color: brownOf(context)) : ClipRRect(borderRadius: BorderRadius.circular(6), child: SupportPicture(p))),
                title: Text(p.cap.isEmpty ? tr('بلا سطر') : tr(p.cap), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, height: 1.5)),
                onTap: () => SupportPics.open(context, p),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (i > 0)
                    IconButton(tooltip: tr('قدّمها'), icon: const Icon(Sf.arrow_upward_rounded, size: 20), onPressed: _busy ? null : () => _do(() => s.setPics([for (final (k, x) in s.pics.indexed) k == i - 1 ? p : (k == i ? s.pics[i - 1] : x)]))),
                  IconButton(
                      tooltip: tr('عدّل السطر'),
                      icon: const Icon(Sf.edit_outlined, size: 20),
                      onPressed: _busy
                          ? null
                          : () async {
                              final v = await _ask('السطر الذي تحتها', initial: p.cap);
                              if (v != null) _do(() => s.setPics([for (final x in s.pics) x.id == p.id ? p.said(v) : x]));
                            }),
                  IconButton(tooltip: tr('حذف'), icon: const Icon(Sf.delete_outline_rounded, size: 20), onPressed: _busy ? null : () => _remove(p)),
                ]),
              ),
            GroupTile(icon: Sf.image_outlined, color: const Color(0xFF2E7D5B), title: tr('أضف صورة'), subtitle: tr('من صور هاتفك، كما هي'), onTap: _busy ? null : _addPic),
            GroupTile(icon: Sf.movie_creation_rounded, color: const Color(0xFF8A5E24), title: tr('أضف فيديو'), subtitle: tr('برابطه: يوتيوب أو تيليجرام أو ملف mp4'), onTap: _busy ? null : _addFilm),
          ]),
        ]),
      ),
    );
  }

  Future<void> _remove(SupportPic p) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('حذف')),
        content: Text(tr('تُحذف من الصفحة عند الجميع.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('إلغاء'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('حذف'))),
        ],
      ),
    );
    if (sure == true) await _do(() => s.setPics([for (final x in s.pics) if (x.id != p.id) x]), ok: 'حُذفت');
  }

  List<Widget> _gifts(BuildContext context) {
    final soft = softInk(context);
    final l = _l;
    if (l == null) {
      return [
        Padding(
          padding: const EdgeInsets.all(26),
          child: _bad
              ? Text(tr('تعذّر إحضار قائمة الداعمين. تأكد من الإنترنت، ومن نشر قاعدة «الدعم» في Firebase.'), textAlign: TextAlign.center, style: TextStyle(height: 1.8, color: soft))
              : const Center(child: CircularProgressIndicator(strokeWidth: 2.6)),
        ),
      ];
    }
    final real = [for (final g in l) if (!g.trial) g];
    final now = DateTime.now();
    final month = [
      for (final g in real)
        if (DateTime.fromMillisecondsSinceEpoch(g.at) case final t when t.year == now.year && t.month == now.month) g
    ];
    int sum(List<Gift> x) => x.fold(0, (a, g) => a + g.dollars);
    Widget tile(String v, String label) => Expanded(
          child: SoftCard(
            radius: 22,
            padding: const EdgeInsets.fromLTRB(8, 14, 8, 12),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              FittedBox(fit: BoxFit.scaleDown, child: Text(v, style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w800, height: 1.25))),
              Text(tr(label), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: soft)),
            ]),
          ),
        );
    final trials = l.length - real.length;
    final shown = _only == 1 ? real : (_only == 2 ? [for (final g in l) if (g.trial) g] : l);
    final brown = brownOf(context);
    Widget pick(int k, String label, int n) => Padding(
          padding: const EdgeInsetsDirectional.only(end: 8),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => setState(() => _only = k),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
              decoration: BoxDecoration(
                color: _only == k ? brown.withValues(alpha: 0.14) : Colors.transparent,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: _only == k ? brown.withValues(alpha: 0.55) : soft.withValues(alpha: 0.28)),
              ),
              child: Text('${tr(label)} ${_k(n)}', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _only == k ? brown : soft)),
            ),
          ),
        );
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
        child: Row(children: [
          tile(_usd(sum(real)), 'المجموع'),
          const SizedBox(width: 10),
          tile(_k(real.length), 'مرات الدعم'),
          const SizedBox(width: 10),
          tile(_usd(sum(month)), 'هذا الشهر'),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(22, 8, 22, 0),
        child: Text(tr('الأرقام الثلاثة للمال الحقيقي وحده، قبل نصيب المتجر والضريبة. والذي يصلك فعلًا تراه في حسابك عند أبل وجوجل.'),
            style: TextStyle(fontSize: 12, height: 1.7, color: soft)),
      ),
      // a support paid on this very phone that has not reached the list
      if (_waitN > 0)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: SoftCard(
            radius: 20,
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
            child: Row(children: [
              Expanded(
                child: Text('${tr('في هذا الهاتف دعم دُفع ولم يصل إلى القائمة بعد')}: ${_k(_waitN)}', style: const TextStyle(fontSize: 13.5, height: 1.6, fontWeight: FontWeight.w600)),
              ),
              TextButton(onPressed: _busy ? null : _load, child: Text(tr('أرسله الآن'))),
            ]),
          ),
        ),
      GroupCard(title: tr('من دعم وكم'), children: [
        if (l.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 6),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [pick(0, 'الكل', l.length), pick(1, 'مال حقيقي', real.length), pick(2, 'تجربة بلا مال', trials)]),
            ),
          ),
        if (l.isEmpty) Padding(padding: const EdgeInsets.all(22), child: Text(tr('لم يدعم أحد بعد.'), textAlign: TextAlign.center, style: TextStyle(color: soft))),
        if (l.isNotEmpty && shown.isEmpty) Padding(padding: const EdgeInsets.all(22), child: Text(tr('لا شيء هنا.'), textAlign: TextAlign.center, style: TextStyle(color: soft))),
        for (final g in shown) _GiftRow(g),
      ]),
    ];
  }
}

class _GiftRow extends StatelessWidget {
  final Gift g;
  const _GiftRow(this.g);
  @override
  Widget build(BuildContext context) {
    final t = DateTime.fromMillisecondsSinceEpoch(g.at);
    final soft = softInk(context);
    return ListTile(
      title: Text(g.name.isEmpty ? tr('قارئ بلا اسم') : g.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (g.note.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2, bottom: 4), child: SelectableText(g.note, style: TextStyle(fontSize: 14.5, height: 1.7, color: Theme.of(context).colorScheme.onSurface))),
        Text('${t.day}/${t.month}/${t.year} • ${t.hour % 12 == 0 ? 12 : t.hour % 12}:${t.minute.toString().padLeft(2, '0')} ${tr(t.hour < 12 ? 'ص' : 'م')} • ${tr(g.os == 'ios' ? 'آيفون' : 'أندرويد')}',
            style: TextStyle(fontSize: 12.5, color: soft)),
      ]),
      // the amount in a mark of its own: green where money came, grey with its word where it was a trial
      trailing: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
          decoration: BoxDecoration(color: (g.trial ? soft : const Color(0xFF2E7D5B)).withValues(alpha: 0.13), borderRadius: BorderRadius.circular(14)),
          child: Text(_usd(g.dollars), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: g.trial ? soft : const Color(0xFF2E7D5B))),
        ),
        if (g.trial) Padding(padding: const EdgeInsets.only(top: 3), child: Text(tr('تجربة، بلا مال'), style: TextStyle(fontSize: 11, color: soft))),
      ]),
    );
  }
}
