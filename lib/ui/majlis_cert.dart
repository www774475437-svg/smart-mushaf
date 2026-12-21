import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart' hide Icon, MaterialPageRoute;
import 'page_route.dart';
import 'package:flutter/rendering.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../services/majlis_store.dart';
import '../services/settings.dart';
import 'common.dart';
import 'majlis.dart';

/// The certificate designs are not inside the app: they stay with the project's files and are
/// fetched the first time one is needed, then kept on the phone.
const _certBase = 'https://raw.githubusercontent.com/www774475437-svg/smart-mushaf/main/tool/site/cert/';
const _certVer = 2;

/// The ranks of a certificate: the more he memorized, the grander its design. The last is for
/// the whole Quran or for mastery.
const kCertRanks = <(int, String)>[
  (1, 'إتمام حفظ جزء'),
  (2, 'إتمام حفظ جزأين'),
  (3, 'إتمام حفظ خمسة أجزاء'),
  (4, 'إتمام حفظ عشرة أجزاء'),
  (5, 'إتمام حفظ خمسة عشر جزءًا'),
  (6, 'إتمام حفظ عشرين جزءًا'),
  (7, 'إتمام حفظ خمسة وعشرين جزءًا'),
  (8, 'ختم القرآن الكريم كاملًا'),
  (9, 'الإجازة بالسند في القرآن الكريم'),
];

String ratingOf(int g) => g >= 95
    ? 'ممتاز مع مرتبة الشرف'
    : g >= 90
        ? 'ممتاز'
        : g >= 80
            ? 'جيد جدًّا'
            : g >= 70
                ? 'جيد'
                : 'مقبول';

final Map<int, ImageProvider> _bgCache = {};

Future<ImageProvider?> certBackground(int tier) async {
  final hit = _bgCache[tier];
  if (hit != null) return hit;
  final url = '${_certBase}t$tier.jpg';
  try {
    if (kIsWeb) return _bgCache[tier] = NetworkImage(url);
    final f = File('${(await getApplicationDocumentsDirectory()).path}/cert_v${_certVer}_t$tier.jpg');
    if (!await f.exists() || await f.length() < 20000) {
      final r = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 30));
      if (r.statusCode != 200) return null;
      await f.writeAsBytes(r.bodyBytes, flush: true);
    }
    return _bgCache[tier] = FileImage(f);
  } catch (_) {
    return null;
  }
}

class _SigPainter extends CustomPainter {
  final List sig;
  final Color color;
  _SigPainter(this.sig, this.color);
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = size.height * 0.035;
    for (final s in sig) {
      final pts = s as List;
      if (pts.isEmpty) continue;
      final path = Path();
      for (var i = 0; i < pts.length; i++) {
        final x = ((pts[i] as List)[0] as num).toDouble() * size.width;
        final y = ((pts[i] as List)[1] as num).toDouble() * size.height;
        i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
      }
      if (pts.length == 1) path.relativeLineTo(0.5, 0.5);
      canvas.drawPath(path, p);
    }
  }

  @override
  bool shouldRepaint(_SigPainter old) => old.sig != sig || old.color != color;
}

/// The certificate as it is printed: the design behind, and over it the name, the achievement,
/// the grade, the sheikh's name and signature, and the code that leads to it.
class CertificateView extends StatefulWidget {
  final Map<String, dynamic> c;
  const CertificateView(this.c, {super.key});
  @override
  State<CertificateView> createState() => _CertificateViewState();
}

class _CertificateViewState extends State<CertificateView> {
  ImageProvider? bg;
  bool failed = false;
  int _tier = 0;

  int get tier => ((widget.c['tier'] as num?)?.toInt() ?? 1).clamp(1, 9);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(CertificateView old) {
    super.didUpdateWidget(old);
    if (tier != _tier) _load();
  }

  Future<void> _load() async {
    final t = _tier = tier;
    setState(() {
      bg = _bgCache[t];
      failed = false;
    });
    if (bg != null) return;
    final b = await certBackground(t);
    if (!mounted || t != _tier) return;
    setState(() {
      bg = b;
      failed = b == null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final t = tier;
    const dark = false;
    final ink = dark ? const Color(0xFFF6E9C4) : const Color(0xFF2B2418);
    final deep = dark ? const Color(0xFFE7CF8C) : const Color(0xFF0F5C4A);
    final top = t >= 5 ? 263.0 : 205.0;
    final by = t >= 3 ? 1024.0 : 1064.0;
    final women = c['women'] == true;
    final when = DateTime.fromMillisecondsSinceEpoch((c['t'] as num?)?.toInt() ?? DateTime.now().millisecondsSinceEpoch);
    final no = '${c['no'] ?? ''}';
    final sig = c['sig'] as List? ?? const [];
    return AspectRatio(
      aspectRatio: 2000 / 1414,
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: LayoutBuilder(builder: (context, box) {
          final k = box.maxWidth / 2000;
          Widget at(double x, double y, double w, double h, Widget child) =>
              Positioned(left: x * k, top: y * k, width: w * k, height: h * k, child: child);
          Text tx(String s, double size, {Color? color, String font = 'NotoNaskh', FontWeight w = FontWeight.w400, double height = 1.3, int? lines}) => Text(s,
              textAlign: TextAlign.center,
              maxLines: lines,
              overflow: lines == null ? null : TextOverflow.ellipsis,
              textScaler: TextScaler.noScaling,
              style: TextStyle(fontFamily: font, fontSize: size * k, color: color ?? ink, fontWeight: w, height: height));
          return Stack(children: [
            Positioned.fill(
              child: bg != null
                  ? Image(image: bg!, fit: BoxFit.fill, filterQuality: FilterQuality.high)
                  : Container(
                      decoration: BoxDecoration(
                          color: dark ? const Color(0xFF0B2B24) : const Color(0xFFFBF6E9), border: Border.all(color: kGold, width: 6 * k)),
                      alignment: Alignment.topCenter,
                      padding: EdgeInsets.only(top: 150 * k),
                      child: failed
                          ? tx('شهادة إتمام وتقدير', 90, color: deep, w: FontWeight.w700)
                          : SizedBox(width: 60 * k, height: 60 * k, child: const CircularProgressIndicator(strokeWidth: 2)),
                    ),
            ),
            at(300, top + 330, 1400, 108, FittedBox(fit: BoxFit.scaleDown, child: tx('${c['name'] ?? ''}', 80, color: deep, font: 'AmiriQuran', height: 1.2))),
            at(250, top + 458, 1500, 70, FittedBox(fit: BoxFit.scaleDown, child: tx('${c['title'] ?? ''}', 46, w: FontWeight.w700))),
            at(330, top + 532, 1340, by - 28 - (top + 532), Center(child: tx('${c['body'] ?? ''}', 32, height: 1.75, lines: t >= 5 ? 3 : 4))),
            if (no.isNotEmpty)
              at(289, by + 3, 182, 182,
                  QrImageView(data: '${kSite}cert.html?n=$no', padding: EdgeInsets.zero, backgroundColor: Colors.white, version: QrVersions.auto)),
            if (sig.isNotEmpty) at(1350, by + 4, 360, 124, CustomPaint(painter: _SigPainter(sig, dark ? const Color(0xFFE7CF8C) : const Color(0xFF1B2A5A)))),
            at(1320, by + 138, 420, 40, tx(women ? 'المعلّمة المقرئة' : 'الشيخ المقرئ', 25, font: 'Tajawal')),
            at(1280, by + 174, 500, 54, FittedBox(fit: BoxFit.scaleDown, child: tx('${c['sheikh'] ?? ''}', 36, w: FontWeight.w700))),
            if (no.isNotEmpty)
              at(600, by + 214, 800, 36,
                  tx('رقم التحقق: $no  •  ${when.year}/${when.month}/${when.day}', 21, font: 'Tajawal', color: ink.withValues(alpha: 0.75))),
          ]);
        }),
      ),
    );
  }
}

String certBody(Halaqa h, String title, int grade) {
  final by = h.women ? 'على معلّمتها' : 'على شيخه';
  return 'قد أتمّ بحمد الله «$title» تسميعًا $by في «${h.name}» بمجلس الحفاظ،\nبدرجة ${ar(grade)} من ${ar(100)} وتقدير «${ratingOf(grade)}»،\nنسأل الله له الثبات والإتقان، وأن يجعله من أهل القرآن.';
}

String ijazaBody(Halaqa h) {
  final s = h.sanad.trim().split('\n').first;
  return 'قد قرأ عليّ القرآن الكريم كاملًا عن ظهر قلب قراءةً متقنة، فأجزته أن يقرأ ويُقرئ بما قرأ به عليّ${s.isEmpty ? '' : '،\nبالسند: $s'}،\nوأوصيه بتقوى الله وتعاهد كتابه.';
}

/// The sheikh writes a certificate and sees it before him as it will come out; once issued it never changes.
class IssueCertScreen extends StatefulWidget {
  final Halaqa h;
  final Member m;
  const IssueCertScreen({super.key, required this.h, required this.m});
  @override
  State<IssueCertScreen> createState() => _IssueCertScreenState();
}

class _IssueCertScreenState extends State<IssueCertScreen> {
  int tier = 1;
  late int grade = widget.m.grade < 0 ? 95 : widget.m.grade;
  late final _title = TextEditingController(text: kCertRanks.first.$2);
  late final _body = TextEditingController(text: certBody(widget.h, kCertRanks.first.$2, grade));
  bool _bodyEdited = false;

  Halaqa get h => widget.h;
  Member get m => widget.m;

  Map<String, dynamic> get _draft => {
        'tier': tier,
        'name': m.name,
        'title': _title.text.trim(),
        'body': _body.text.trim(),
        'grade': grade,
        'sheikh': h.sheikh,
        'women': h.women,
        'sig': h.sig,
        'n': m.number,
      };

  void _refill() {
    if (!_bodyEdited) _body.text = tier == 9 ? ijazaBody(h) : certBody(h, _title.text.trim(), grade);
    setState(() {});
  }

  Future<void> _issue() async {
    if (_title.text.trim().isEmpty) {
      toast(context, 'لا عنوان للشهادة');
      return;
    }
    if (!await askSure(context, 'إصدار الشهادة؟', body: 'بعد الإصدار لا تُعدَّل الشهادة ولا تُحذف.', ok: 'إصدار') || !mounted) return;
    final st = MajlisStore.I;
    final c = {..._draft, 'no': st.newCertNo(), 't': DateTime.now().millisecondsSinceEpoch, 'hid': h.id, 'hname': h.name};
    h.certs.add(c);
    st.send(h, 't', '${tr('صدرت لك شهادة')}: ${c['title']}', to: m.number);
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => CertScreen(h: h, c: c)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: GlassAppBar(title: Text('${tr('شهادة لـ')} ${m.name}')),
      body: ListView(padding: barPad(context, const EdgeInsets.only(bottom: 40)), children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
          child: ClipRRect(borderRadius: BorderRadius.circular(10), child: CertificateView(_draft)),
        ),
        Center(child: Text(tr('هكذا تخرج الشهادة • الرقم والرمز يُضافان عند الإصدار'), style: const TextStyle(fontSize: 11.5))),
        if (h.sig.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
            child: OutlinedButton.icon(
                onPressed: () async {
                  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => SignatureScreen(h: h)));
                  if (mounted) setState(() {});
                },
                icon: const Icon(Sf.draw_outlined),
                label: Text(tr('لم يوقّع الشيخ بعد • أضف التوقيع'))),
          ),
        GroupCard(title: 'مرتبة الشهادة', children: [
          for (final r in kCertRanks)
            RadioListTile<int>(
              dense: true,
              value: r.$1,
              groupValue: tier,
              title: Text(tr(r.$2), style: const TextStyle(fontSize: 14.5)),
              subtitle: r.$1 == 8
                  ? Text(tr('الشهادة الكبرى: للختم كاملًا أو للإتقان'), style: const TextStyle(fontSize: 12))
                  : (r.$1 == 9 ? Text(tr('لمن ختم على الشيخ، ويُكتب فيها السند'), style: const TextStyle(fontSize: 12)) : null),
              onChanged: (v) {
                tier = v ?? 1;
                _title.text = r.$2;
                _refill();
              },
            ),
        ]),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Column(children: [
            TextField(controller: _title, onChanged: (_) => _refill(), decoration: InputDecoration(labelText: tr('نص الإنجاز (يعدّله الشيخ)'), hintText: tr('مثال: إتقان القراءة برواية حفص'))),
            const SizedBox(height: 10),
            Row(children: [
              Text('${tr('الدرجة')}: ${ar(grade)}', style: const TextStyle(fontWeight: FontWeight.w700)),
              Expanded(
                child: Slider(
                    value: grade.toDouble(),
                    min: 50,
                    max: 100,
                    divisions: 50,
                    onChanged: (v) {
                      grade = v.round();
                      _refill();
                    }),
              ),
              Text(tr(ratingOf(grade)), style: const TextStyle(fontSize: 12.5, color: kGoldDeep)),
            ]),
            TextField(
                controller: _body,
                maxLines: 5,
                minLines: 3,
                onChanged: (_) {
                  _bodyEdited = true;
                  setState(() {});
                },
                decoration: InputDecoration(labelText: tr('نص الشهادة'))),
            const SizedBox(height: 16),
            FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                onPressed: _issue,
                icon: const Icon(Sf.workspace_premium_rounded),
                label: Text(tr('إصدار الشهادة'))),
          ]),
        ),
      ]),
    );
  }
}

/// One issued certificate: seen first, then the way to its owner's page.
class CertScreen extends StatefulWidget {
  final Halaqa h;
  final Map<String, dynamic> c;
  const CertScreen({super.key, required this.h, required this.c});
  @override
  State<CertScreen> createState() => _CertScreenState();
}

class _CertScreenState extends State<CertScreen> {
  final _key = GlobalKey();
  bool busy = false;

  Future<void> _share() async {
    setState(() => busy = true);
    try {
      final boundary = _key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await boundary.toImage(pixelRatio: 2000 / boundary.size.width);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      await Share.shareXFiles([XFile.fromData(data!.buffer.asUint8List(), mimeType: 'image/png', name: 'certificate_${widget.c['no']}.png')]);
    } catch (_) {
      if (mounted) toast(context, 'تعذّرت المشاركة');
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final m = widget.h.member('${c['n']}');
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('الشهادة')), actions: [
        BarIcon(
            tooltip: tr('مشاركة'),
            onPressed: busy ? null : _share,
            icon: busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Sf.ios_share_rounded)),
      ]),
      body: ListView(padding: barPad(context, const EdgeInsets.only(bottom: 40)), children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
          child: InteractiveViewer(maxScale: 5, child: RepaintBoundary(key: _key, child: CertificateView(c))),
        ),
        GroupCard(children: [
          GroupTile(icon: Sf.verified_rounded, color: kEmerald, title: tr('شهادة موثّقة'), subtitle: '${tr('رقم التحقق')}: ${c['no']}', trailing: const SizedBox.shrink()),
          GroupTile(icon: Sf.person_rounded, color: kGoldDeep, title: '${c['name']}', subtitle: '${c['hname'] ?? widget.h.name} • ${c['sheikh']}', trailing: const SizedBox.shrink()),
          GroupTile(icon: Sf.event_rounded, color: kGoldDeep, title: tr('تاريخ الإصدار'), subtitle: dateText((c['t'] as num).toInt()), trailing: const SizedBox.shrink()),
          if (m != null)
            GroupTile(
                icon: Sf.badge_outlined,
                color: kEmerald,
                title: tr('صفحة صاحب الشهادة'),
                subtitle: tr('حفظه والتزامه وتقييم الشيخ وشهاداته'),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => StudentProfileScreen(h: widget.h, m: m)))),
        ]),
      ]),
    );
  }
}

/// Anyone may check a certificate by the number written on it.
Future<void> verifyCert(BuildContext context) async {
  final no = await askText(context, 'تحقق من شهادة', hint: 'TQ00000000', ok: 'تحقق');
  if (no == null || no.isEmpty || !context.mounted) return;
  final hit = MajlisStore.I.findCert(no);
  if (hit == null) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Sf.gpp_bad_outlined, color: Color(0xFFC62828), size: 40),
        title: Text(tr('لا شهادة بهذا الرقم')),
        content: Text(tr('لم نجد شهادة صادرة بهذا الرقم. تأكد من الرقم المكتوب أسفل الشهادة.'), textAlign: TextAlign.center),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('حسنًا')))],
      ),
    );
    return;
  }
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => CertScreen(h: hit.$1, c: hit.$2)));
}

/// The sheikh signs once with his finger; his signature then goes on every certificate he issues.
class SignatureScreen extends StatefulWidget {
  final Halaqa h;
  const SignatureScreen({super.key, required this.h});
  @override
  State<SignatureScreen> createState() => _SignatureScreenState();
}

class _SignatureScreenState extends State<SignatureScreen> {
  late final List<List<List<double>>> strokes = [
    for (final s in widget.h.sig) [for (final p in s as List) [((p as List)[0] as num).toDouble(), (p[1] as num).toDouble()]]
  ];
  Size _size = Size.zero;

  void _add(Offset o, {bool start = false}) {
    if (_size.isEmpty) return;
    final p = [(o.dx / _size.width).clamp(0.0, 1.0), (o.dy / _size.height).clamp(0.0, 1.0)];
    setState(() => start ? strokes.add([p]) : strokes.last.add(p));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('توقيع الشيخ'))),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          Text(tr('وقّع بإصبعك داخل المربع. يظهر التوقيع في مكانه على كل شهادة تصدرها.'), textAlign: TextAlign.center, style: const TextStyle(height: 1.7)),
          const SizedBox(height: 12),
          AspectRatio(
            aspectRatio: 360 / 124,
            child: LayoutBuilder(builder: (context, box) {
              _size = box.biggest;
              return GestureDetector(
                onPanStart: (d) => _add(d.localPosition, start: true),
                onPanUpdate: (d) => _add(d.localPosition),
                child: Container(
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: kGold, width: 1.5)),
                  child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: CustomPaint(painter: _SigPainter([...strokes], const Color(0xFF1B2A5A)), size: Size.infinite)),
                ),
              );
            }),
          ),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: OutlinedButton(onPressed: () => setState(strokes.clear), child: Text(tr('مسح')))),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton(
                  onPressed: () {
                    widget.h.sig = strokes;
                    MajlisStore.I.save();
                    toast(context, 'حُفظ التوقيع');
                    Navigator.pop(context);
                  },
                  child: Text(tr('حفظ التوقيع'))),
            ),
          ]),
        ]),
      ),
    );
  }
}

/// A student's page as others see it (after a certificate's code is scanned): what the sheikh
/// recorded about him. Nothing here can be changed by the student.
class StudentProfileScreen extends StatelessWidget {
  final Halaqa h;
  final Member m;
  const StudentProfileScreen({super.key, required this.h, required this.m});

  @override
  Widget build(BuildContext context) {
    const levels = ['لم يُقيَّم', 'ضعيف', 'متوسط', 'جيد', 'متقن'];
    final certs = h.certs.where((c) => c['n'] == m.number).toList();
    final done = m.plan.where((p) => p['done'] == true).length;
    return Scaffold(
      appBar: GlassAppBar(title: Text(m.name)),
      body: ListView(padding: barPad(context, const EdgeInsets.only(bottom: 40)), children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
                gradient: const LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [Color(0xFF3C362D), Color(0xFF1C1914)]), borderRadius: BorderRadius.circular(22)),
            child: Row(children: [
              const CircleAvatar(radius: 26, backgroundColor: Colors.white12, child: Icon(Sf.person_rounded, color: kGold, size: 30)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(m.name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 18)),
                  Text('${tr('رقم')} ${m.number} • ${h.name}', style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
                  Text('${tr('عند')} ${h.sheikh} • ${tr('منذ')} ${dateText(m.joined)}', style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
                ]),
              ),
              if (m.grade >= 0)
                Column(children: [
                  Text(ar(m.grade), style: const TextStyle(color: kGold, fontWeight: FontWeight.w800, fontSize: 24)),
                  Text(tr('الدرجة'), style: const TextStyle(color: Colors.white70, fontSize: 11)),
                ]),
            ]),
          ),
        ),
        GroupCard(title: 'ما سجّله الشيخ', children: [
          GroupTile(icon: Sf.menu_book_outlined, color: kEmerald, title: tr('الحفظ'), subtitle: m.memorized.isEmpty ? tr('لم يُكتب') : m.memorized, trailing: m.hafiz ? const Tag('حافظ', kGoldDeep) : const SizedBox.shrink()),
          GroupTile(icon: Sf.verified_outlined, color: kGoldDeep, title: tr('الإتقان'), subtitle: tr(levels[m.mastery.clamp(0, 4)]), trailing: const SizedBox.shrink()),
          GroupTile(icon: Sf.graphic_eq_rounded, color: kGoldDeep, title: tr('التجويد'), subtitle: tr(levels[m.tajweed.clamp(0, 4)]), trailing: const SizedBox.shrink()),
          GroupTile(icon: Sf.record_voice_over_outlined, color: kEmerald, title: tr('القراءات'), subtitle: m.qiraat.isEmpty ? tr('حفص عن عاصم') : m.qiraat, trailing: const SizedBox.shrink()),
          GroupTile(
              icon: Sf.local_fire_department_outlined,
              color: const Color(0xFFE65100),
              title: tr('الالتزام'),
              subtitle: '${tr('حضر')} ${ar(m.week)} ${tr('من آخر سبعة أيام')} • ${ar(m.days.length)} ${tr('يوم حضور')} • ${ar(m.minutes)} ${tr('دقيقة')}',
              trailing: m.regular ? const Tag('مداوم', Color(0xFFE65100)) : const SizedBox.shrink()),
          if (m.plan.isNotEmpty)
            GroupTile(icon: Sf.flag_outlined, color: kEmerald, title: tr('خطة الحفظ'), subtitle: '${ar(done)} ${tr('من')} ${ar(m.plan.length)}', trailing: const SizedBox.shrink()),
        ]),
        GroupCard(title: 'الشهادات', children: [
          if (certs.isEmpty) Padding(padding: const EdgeInsets.all(18), child: Text(tr('لا شهادات بعد.'), textAlign: TextAlign.center)),
          for (final c in certs.reversed)
            ListTile(
              leading: const Icon(Sf.workspace_premium_rounded, color: kGoldDeep),
              title: Text('${c['title']}', style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text('${c['no']} • ${dateText((c['t'] as num).toInt())}', style: const TextStyle(fontSize: 12)),
              trailing: const FwdIcon(),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CertScreen(h: h, c: c))),
            ),
        ]),
      ]),
    );
  }
}
