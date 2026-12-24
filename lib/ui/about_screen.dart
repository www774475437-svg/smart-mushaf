import 'package:flutter/material.dart' hide Icon, MaterialPageRoute;
import 'page_route.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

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
            GroupTile(
              icon: Sf.person_rounded,
              color: const Color(0xFF8A5E24),
              title: tr('أبو عبد الرحمن الأثري'),
              subtitle: tr('عفا الله عنه'),
              trailing: const SizedBox.shrink(),
            ),
            GroupTile(
              icon: Sf.send_rounded,
              color: const Color(0xFF229ED9),
              title: tr('تواصل مع المطوّر'),
              subtitle: tr('تيليجرام'),
              onTap: () => launchUrl(Uri.parse('https://t.me/alhsaar4'), mode: LaunchMode.externalApplication),
            ),
          ]),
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
            Container(
              width: 74,
              height: 74,
              decoration: BoxDecoration(color: brown.withValues(alpha: 0.13), shape: BoxShape.circle),
              child: Icon(Sf.volunteer_activism_rounded, color: brown, size: 36),
            ),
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
