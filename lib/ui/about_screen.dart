import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/cloud.dart';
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
      appBar: AppBar(title: Text(tr('عن التطبيق'))),
      body: ListTileTheme(
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 2),
        child: ListView(padding: EdgeInsets.only(top: 6, bottom: barRoom(context) + 20), children: [
          GroupCard(title: tr('المطوّر'), children: [
            GroupTile(
              icon: Icons.person_rounded,
              color: const Color(0xFF8A5E24),
              title: tr('أبو عبد الرحمن الأثري'),
              subtitle: tr('المطوّر'),
              trailing: const SizedBox.shrink(),
            ),
            GroupTile(
              icon: Icons.send_rounded,
              color: const Color(0xFF229ED9),
              title: tr('تواصل مع المطوّر'),
              subtitle: tr('تيليجرام'),
              onTap: () => launchUrl(Uri.parse('https://t.me/alhsaar4'), mode: LaunchMode.externalApplication),
            ),
          ]),
          GroupCard(title: tr('التحديثات'), children: [
            GroupTile(
              icon: Icons.new_releases_outlined,
              color: kGoldDeep,
              title: tr('ما الجديد'),
              subtitle: tr('ما أضيف في آخر تحديث'),
              onTap: () => showNews(context),
            ),
          ]),
          GroupCard(title: tr('المصادر والتراخيص'), children: [
            GroupTile(
              icon: Icons.info_outline_rounded,
              color: const Color(0xFF607D8B),
              title: tr('المصادر'),
              subtitle: tr('نص المصحف والتفاسير من مصادر مفتوحة (Tanzil، مجمع الملك فهد، Quran.com)، والتلاوات من EveryAyah و MP3Quran'),
              trailing: const SizedBox.shrink(),
            ),
            GroupTile(
              icon: Icons.gavel_rounded,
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
              child: Text('${tr('تبيان القرآن')} • ${tr('الإصدار')} 1.0.${const String.fromEnvironment('BUILD', defaultValue: '0')}',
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
  @override
  void initState() {
    super.initState();
    if (!kStoreBuild) {
      Cloud.I.init().then((_) {
        if (mounted) setState(() {});
      });
    }
  }

  String get _link {
    final c = Cloud.I;
    final code = !kStoreBuild && c.signedIn && c.uid.length >= 8 ? c.uid.substring(0, 8) : '';
    return '${kSite}go.html${code.isEmpty ? '' : '?r=$code'}';
  }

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
      appBar: AppBar(title: Text(tr('الأجر بالنشر'))),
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
              child: Icon(Icons.volunteer_activism_rounded, color: brown, size: 36),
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
                icon: const Icon(Icons.copy_rounded),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: _link));
                  if (context.mounted) toast(context, tr('تم النسخ'));
                },
              ),
            ]),
            const SizedBox(height: 8),
            point(Icons.phone_iphone_rounded, tr('من يفتحه على الآيفون يذهب إلى صفحة التطبيق في App Store.')),
            point(Icons.android_rounded, tr('ومن يفتحه على سامسونج أو أي أندرويد يذهب إلى Google Play.')),
          ]),
        ),
        const SizedBox(height: 16),
        SoftButton(label: tr('شارك التطبيق'), icon: Icons.ios_share_rounded, onTap: () => Share.share(text)),
      ]),
    );
  }
}
