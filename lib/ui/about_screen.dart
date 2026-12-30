import 'dart:math' as math;

import 'package:flutter/material.dart' hide Icon, MaterialPageRoute;
import 'page_route.dart';
import 'package:flutter/services.dart';
import '../services/share.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/readers.dart' show Readers;
import '../services/refs.dart';
import '../services/majlis_store.dart' show kSite;
import '../services/settings.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'licenses.dart';
import 'settings_screen.dart' show versionTap;
import 'welcome.dart';

/// «عن التطبيق»: the developer and how to reach him, what is new, the sources and the licences,
/// and the version as one quiet line at the very end.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final soft = softInk(context);
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('عن التطبيق'))),
      body: ListTileTheme(
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 2),
        child: ListView(padding: EdgeInsets.only(top: 6, bottom: barRoom(context) + 20), children: [
          GroupCard(title: tr('المطوّر'), children: [
            // his name and the way to him, one button
            GroupTile(
              icon: Sf.send_rounded,
              color: const Color(0xFF229ED9),
              title: tr('أبو عبد الرحمن الأثري'),
              subtitle: '${tr('عفا الله عنه')}\n${tr('راسل المطوّر على تيليجرام')}',
              onTap: () => launchUrl(Uri.parse('https://t.me/alhsaar4'), mode: LaunchMode.externalApplication),
            ),
            GroupTile(
              icon: Sf.lock_outline_rounded,
              color: const Color(0xFF6B7280),
              title: tr('الخصوصية والمصادر والتراخيص'),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LegalScreen())),
            ),
          ]),
          const SizedBox(height: 10),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => versionTap(context),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text('${tr('تبيان القرآن')} • ${tr('الإصدار')} ${const String.fromEnvironment('VER', defaultValue: '') == '' ? '1.0.${const String.fromEnvironment('BUILD', defaultValue: '0')}' : const String.fromEnvironment('VER')}',
                  textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: soft, fontWeight: FontWeight.w600)),
            ),
          ),
        ]),
      ),
    );
  }
}

/// «الخصوصية والمصادر والتراخيص»: all of it behind one button: what goes to the developer, in words, the
/// policy, whose the texts and the picture are, and the licences.
class LegalScreen extends StatefulWidget {
  const LegalScreen({super.key});
  @override
  State<LegalScreen> createState() => _LegalScreenState();
}

class _LegalScreenState extends State<LegalScreen> {
  @override
  Widget build(BuildContext context) {
    final soft = softInk(context);
    final off = Readers.off;
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('الخصوصية والمصادر'))),
      body: ListTileTheme(
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 2),
        child: ListView(padding: EdgeInsets.only(top: 6, bottom: barRoom(context) + 20), children: [
          GroupCard(title: tr('الخصوصية'), children: [
            GroupTile(
              icon: Sf.lock_outline_rounded,
              color: const Color(0xFF6B7280),
              title: tr('سياسة الخصوصية'),
              onTap: () => launchUrl(Uri.parse('https://tibyanalquran.com/privacy.html'), mode: LaunchMode.externalApplication),
            ),
          ]),
          Padding(
            padding: const EdgeInsets.fromLTRB(26, 10, 26, 0),
            child: Text.rich(
              TextSpan(children: [
                TextSpan(text: '${tr('يصل إلى المطوّر: أيام الاستعمال ودقائق القراءة والاستماع وعدد التسميع ونوع الهاتف، ليُحسَّن التطبيق. ولا يصله ما تقرؤه ولا مكانك.')} '),
                WidgetSpan(
                  alignment: PlaceholderAlignment.baseline,
                  baseline: TextBaseline.alphabetic,
                  child: GestureDetector(
                    onTap: () {
                      AppSettings.I.setNum('useOff', off ? 0 : 1);
                      off ? Readers.I.beat() : Readers.forget();
                      setState(() {});
                      toast(context, tr(off ? 'عاد الإرسال' : 'أُوقف الإرسال وحُذف ما أُرسل'));
                    },
                    child: Text(tr(off ? 'الإرسال موقوف، أعده' : 'أوقف ذلك'), style: TextStyle(fontSize: 12.5, height: 1.8, color: soft, decoration: TextDecoration.underline)),
                  ),
                ),
              ]),
              style: TextStyle(fontSize: 12.5, height: 1.8, color: soft),
            ),
          ),
          GroupCard(title: tr('المصادر والتراخيص'), children: [
            GroupTile(
              icon: Sf.mail_outline_rounded,
              color: const Color(0xFF8A5E24),
              title: tr('لأصحاب الحقوق'),
              subtitle: tr('نصوص الكتب من طبعات قديمة أو مأذون بنشرها، بكلام مؤلفيها وحده بلا حواشي المحققين. وإن رأيتَ في التطبيق ما تملك حقه فراسلنا على rights@tibyanalquran.com ونحذفه فورًا.'),
              onTap: () => launchUrl(Uri.parse('mailto:rights@tibyanalquran.com?subject=${Uri.encodeComponent('بشأن حقوق في تبيان القرآن')}')),
            ),
            GroupTile(
              icon: Sf.info_outline_rounded,
              color: const Color(0xFF607D8B),
              title: tr('المصادر'),
              subtitle: tr('نص المصحف والتفاسير من مصادر مفتوحة (Tanzil، مجمع الملك فهد، Quran.com)، والتلاوات من EveryAyah و MP3Quran'),
              trailing: const SizedBox.shrink(),
            ),
            // what stood at the foot of the contest's page: the picture's owner and licence, and whose the contest is
            GroupTile(
              icon: Sf.image_outlined,
              color: const Color(0xFF8A5E24),
              title: tr('صورة الكعبة في صفحة الجوائز'),
              subtitle: 'Adli Wahid • CC BY-SA 4.0 • ${tr('معدّلة')}',
              onTap: () => launchUrl(Uri.parse('https://commons.wikimedia.org/wiki/File:The_Kaaba_during_Hajj.jpg'), mode: LaunchMode.externalApplication).catchError((_) => false),
            ),
            GroupTile(
              icon: Sf.emoji_events_outlined,
              color: const Color(0xFF8A5E24),
              title: tr('مسابقة العمرة'),
              subtitle: tr('هذه المسابقة من مطوّر التطبيق وحده، وليست Apple ولا Google طرفًا فيها ولا راعية لها.'),
              trailing: const SizedBox.shrink(),
            ),
            GroupTile(
              icon: Sf.gavel_rounded,
              color: const Color(0xFF607D8B),
              title: tr('التراخيص'),
              subtitle: tr('أصحاب نماذج الصوت والمصادر المفتوحة ورخصهم'),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LicensesScreen())),
            ),
          ]),
        ]),
      ),
    );
  }
}

/// «الأجر بالنشر»: one link that opens the right store for the phone that taps it, carrying the
/// mark of the one who shared it.
class ShareAppScreen extends StatefulWidget {
  const ShareAppScreen({super.key});
  @override
  State<ShareAppScreen> createState() => _ShareAppScreenState();
}

class _ShareAppScreenState extends State<ShareAppScreen> {
  String _code = '';
  (int, int)? _count;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final c = await Refs.code();
    final n = await Refs.mine();
    if (!mounted) return;
    setState(() {
      _code = c;
      _count = n;
      _loading = false;
    });
  }

  String get _link => '${kSite}go.html${_code.isEmpty ? '' : '?r=$_code'}';

  @override
  Widget build(BuildContext context) {
    final soft = softInk(context);
    final brown = brownOf(context);
    final cs = Theme.of(context).colorScheme;
    final text = 'تطبيق «تبيان القرآن»: مصحف وتسميع وتفاسير وأذكار، بلا إعلانات.\n$_link';
    Widget point(IconData i, String t) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(i, size: 20, color: brown),
            const SizedBox(width: 10),
            Expanded(child: Text(t, style: const TextStyle(fontSize: 14.5, height: 1.7))),
          ]),
        );
    return Scaffold(
      appBar: GlassAppBar(title: Text(tr('الأجر بالنشر'))),
      body: ListView(padding: EdgeInsets.fromLTRB(16, 8, 16, barRoom(context) + 20), children: [
        SoftCard(
          radius: 26,
          tint: kGold,
          padding: const EdgeInsets.fromLTRB(18, 22, 18, 20),
          child: Column(children: [
            const SprigMark(size: 92),
            const SizedBox(height: 14),
            Text(tr('«مَن دَلَّ على خيرٍ فله مثلُ أجرِ فاعلِه»'),
                textAlign: TextAlign.center, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, height: 1.8)),
            Text(tr('رواه مسلم'), style: TextStyle(fontSize: 12.5, color: soft)),
            const SizedBox(height: 10),
            Text(tr('كل من قرأ أو حفظ بسبب دعوتك فلك مثل أجره بإذن الله.'), textAlign: TextAlign.center, style: TextStyle(color: soft, height: 1.7)),
          ]),
        ),
        const SizedBox(height: 14),
        // what came of his link
        Row(children: [
          Expanded(child: _num(context, Sf.touch_app_rounded, _count?.$1, tr('فتحوا رابطك'))),
          const SizedBox(width: 12),
          Expanded(child: _num(context, Sf.group_add_rounded, _count?.$2, tr('انضموا عن طريقك'))),
        ]),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
          child: Text(
              _count == null && !_loading
                  ? tr('تعذّر إحضار العدد. تأكد من اتصال الشبكة.')
                  : tr('يُعدّ من فتح رابطك، ومن نزّل التطبيق عن طريقه من Google Play. أما الآيفون فلا تخبر أبل بمن جاء عن طريق رابط، فيُعدّ صاحبه فيمن فتحوه.'),
              style: TextStyle(fontSize: 12, color: soft, height: 1.7)),
        ),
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
                  decoration: BoxDecoration(color: cs.onSurface.withValues(alpha: 0.06), borderRadius: BorderRadius.circular(14)),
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
            const SizedBox(height: 8),
            point(Sf.phone_iphone_rounded, tr('من يفتحه على الآيفون يذهب إلى صفحة التطبيق في App Store.')),
            point(Sf.android_rounded, tr('ومن يفتحه على سامسونج أو أي أندرويد يذهب إلى Google Play.')),
          ]),
        ),
        const SizedBox(height: 16),
        SoftButton(label: tr('شارك التطبيق'), icon: Sf.ios_share_rounded, onTap: () => Share.share(text)),
      ]),
    );
  }

  Widget _num(BuildContext context, IconData icon, int? n, String label) {
    final brown = brownOf(context);
    return SoftCard(
      radius: 22,
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
      child: Column(children: [
        Icon(icon, color: brown, size: 24),
        const SizedBox(height: 6),
        _loading
            ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.2))
            : Text(n == null ? '-' : ar(n), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, height: 1.2)),
        const SizedBox(height: 2),
        Text(label, textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: softInk(context), fontWeight: FontWeight.w600)),
      ]),
    );
  }
}

/// A sprig of leaves as a printer's cut would leave it on paper: one ink, the leaves full on one side of
/// their rib and lined on the other, with fine breaks where the ink did not take.
class SprigMark extends StatelessWidget {
  final double size;

  /// Its colour where it stands on a ground of its own; otherwise the page's ink.
  final Color? ink;
  const SprigMark({super.key, this.size = 90, this.ink});
  @override
  Widget build(BuildContext context) => SizedBox(width: size, height: size, child: CustomPaint(painter: _Sprig(ink ?? (isDark(context) ? const Color(0xFFE6DCC6) : const Color(0xFF2B241A)))));
}

class _Sprig extends CustomPainter {
  final Color ink;
  _Sprig(this.ink);

  void _leaf(Canvas c, Offset at, double angle, double len) {
    c.save();
    c.translate(at.dx, at.dy);
    c.rotate(angle);
    final w = len * 0.27;
    // the leaf lies along x: its upper half full of ink, its lower half cut in lines
    final up = Path()
      ..moveTo(0, 0)
      ..cubicTo(len * 0.22, -w * 1.15, len * 0.66, -w * 1.05, len, 0)
      ..quadraticBezierTo(len * 0.5, -len * 0.035, 0, 0)
      ..close();
    final low = Path()
      ..moveTo(0, 0)
      ..cubicTo(len * 0.22, w * 1.15, len * 0.66, w * 1.05, len, 0)
      ..quadraticBezierTo(len * 0.5, -len * 0.035, 0, 0)
      ..close();
    c.drawPath(up, Paint()..color = ink);
    final line = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = len * 0.034
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    c.drawPath(low, line);
    c.save();
    c.clipPath(low);
    for (var i = 1; i < 9; i++) {
      final x = len * (0.02 + i * 0.105);
      c.drawLine(Offset(x, 0), Offset(x + len * 0.17, w * 1.1), line..strokeWidth = len * 0.026);
    }
    c.restore();
    c.restore();
  }

  @override
  void paint(Canvas canvas, Size z) {
    final s = z.width;
    // the stem, rising in a slow bend
    Offset at(double t) {
      final a = Offset(s * 0.40, s * 0.96), b = Offset(s * 0.42, s * 0.55), d = Offset(s * 0.58, s * 0.16);
      final u = 1 - t;
      return a * (u * u) + b * (2 * u * t) + d * (t * t);
    }

    final stem = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i <= 24; i++) {
      final o = at(i / 24);
      stem.lineTo(o.dx, o.dy);
    }
    canvas.drawPath(
        stem,
        Paint()
          ..color = ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * 0.022
          ..strokeCap = StrokeCap.round);
    // the leaves in pairs, smaller as they rise, and one at the head
    const rows = [(0.30, 0.38), (0.50, 0.36), (0.70, 0.31), (0.87, 0.24)];
    for (final (t, l) in rows) {
      _leaf(canvas, at(t), -math.pi * 0.17, s * l);
      canvas.save();
      final o = at(t);
      canvas.translate(o.dx, o.dy);
      canvas.scale(-1, 1);
      canvas.translate(-o.dx, -o.dy);
      _leaf(canvas, o, -math.pi * 0.25, s * l);
      canvas.restore();
    }
    _leaf(canvas, at(0.98), -math.pi * 0.42, s * 0.24);
  }

  @override
  bool shouldRepaint(_Sprig o) => o.ink != ink;
}
