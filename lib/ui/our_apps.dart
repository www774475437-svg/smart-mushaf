import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' hide Icon, MaterialPageRoute, showModalBottomSheet;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/new_ver.dart';
import '../services/tr.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'settings_screen.dart' show versionTap;

/// Another app of the same maker: its name and icon as they are in the store, and its page in each store.
class OurApp {
  final String name, icon, ios, android;
  const OurApp(this.name, this.icon, {required this.ios, required this.android});
}

const List<OurApp> kOurApps = [
  OurApp('مكتبة العلماء السلفية', 'assets/apps/library.webp',
      ios: 'https://apps.apple.com/app/id6840545771', android: 'https://play.google.com/store/apps/details?id=com.salafilibrary.salafi_library'),
  OurApp('القرآن كروما', 'assets/apps/chroma.webp',
      ios: 'https://apps.apple.com/app/id6840540132', android: 'https://play.google.com/store/apps/details?id=com.fawaid.quranchroma'),
];

/// «تطبيقاتنا» at the foot of the settings: each opens its page in the phone's own store. On Android an app that is not
/// in the store yet says that it is coming; the store itself is asked (once in half a day), so the day it is there its
/// page opens, with no new version of this app.
class OurApps extends StatefulWidget {
  const OurApps({super.key});

  /// For the pictures of a test: which of them are in the store.
  static Map<String, bool>? peek;
  @override
  State<OurApps> createState() => _OurAppsState();
}

class _OurAppsState extends State<OurApps> {
  static final bool _droid = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  Map<String, bool> _on = OurApps.peek ?? const {};

  bool _there(OurApp a) => OurApps.peek?[a.name] ?? (!_droid || (_on[a.name] ?? false));

  @override
  void initState() {
    super.initState();
    if (_droid && OurApps.peek == null) _ask();
  }

  Future<void> _ask() async {
    try {
      final p = await SharedPreferences.getInstance();
      final now = DateTime.now().millisecondsSinceEpoch;
      final on = {for (final a in kOurApps) a.name: p.getBool('ourApp_${a.icon}') ?? false};
      if (mounted) setState(() => _on = on);
      if (now - (p.getInt('ourAppAt') ?? 0) < 12 * 3600000) return;
      for (final a in kOurApps) {
        final r = await http.get(Uri.parse(a.android)).timeout(const Duration(seconds: 12));
        // only a plain yes or a plain no of the store changes what is known
        if (r.statusCode == 200 || r.statusCode == 404) {
          on[a.name] = r.statusCode == 200;
          await p.setBool('ourApp_${a.icon}', r.statusCode == 200);
        }
      }
      await p.setInt('ourAppAt', now);
      if (mounted) setState(() => _on = {...on});
    } catch (_) {}
  }

  void _open(OurApp a) {
    if (!_there(a)) {
      toast(context, tr('سيتوفر قريبًا بإذن الله'));
      return;
    }
    launchUrl(Uri.parse(_droid ? a.android : a.ios), mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final soft = softInk(context);
    return GroupCard(title: tr('تطبيقاتنا'), children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(10, 16, 10, 14),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          for (final a in kOurApps)
            Expanded(
              child: Semantics(
                button: true,
                label: tr(a.name),
                child: Pulse(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _open(a),
                    child: Column(children: [
                      Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(17),
                          image: DecorationImage(image: AssetImage(a.icon), fit: BoxFit.cover, filterQuality: FilterQuality.medium),
                          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: isDark(context) ? 0.4 : 0.13), blurRadius: 14, offset: const Offset(0, 6))],
                        ),
                        foregroundDecoration: BoxDecoration(borderRadius: BorderRadius.circular(17), border: Border.all(color: Colors.black.withValues(alpha: 0.07), width: 0.8)),
                      ),
                      const SizedBox(height: 10),
                      Text(tr(a.name), textAlign: TextAlign.center, maxLines: 2, style: const TextStyle(fontSize: 14, height: 1.45, fontWeight: FontWeight.w700)),
                      if (!_there(a)) Text(tr('سيتوفر قريبًا'), textAlign: TextAlign.center, style: TextStyle(fontSize: 12, height: 1.6, color: soft)),
                    ]),
                  ),
                ),
              ),
            ),
        ]),
      ),
    ]);
  }
}

/// «قيّمنا»: plain to see at the foot of the settings. It only opens the app's page in the store, for every reader the
/// same, whatever he thinks of it; nothing is asked of him before, and nothing is promised.
class RateCard extends StatelessWidget {
  const RateCard({super.key});
  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    final brown = accentOf(dark);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 10),
      child: Semantics(
        button: true,
        label: tr('قيّم التطبيق'),
        child: Pulse(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => NewVer.open(rate: true),
            child: Container(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
              decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(26)),
              child: Column(children: [
                Row(mainAxisSize: MainAxisSize.min, children: [
                  for (var i = 0; i < 5; i++) const Padding(padding: EdgeInsets.symmetric(horizontal: 4), child: Icon(Sf.star_rounded, size: 30, color: Color(0xFFF2B01E))),
                ]),
                const SizedBox(height: 10),
                Text(tr('قيّم «تبيان القرآن»'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 19, height: 1.4, fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text(tr('رأيك يصلنا، وينتفع به من يبحث عن مصحف'), textAlign: TextAlign.center, style: TextStyle(fontSize: 13.5, height: 1.6, color: softInk(context))),
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  height: 48,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: brown, borderRadius: BorderRadius.circular(24)),
                  child: Text(tr('قيّمنا الآن'), style: TextStyle(fontSize: 16, height: 1.3, fontWeight: FontWeight.w800, color: dark ? const Color(0xFF1B1408) : Colors.white)),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

const String kMakerChannel = 'https://t.me/alhsaar4';

/// Who made the app, at its foot: his name in the Ruqaa hand, a prayer for him, the way to him, and under them the
/// version, small.
class MakerSign extends StatelessWidget {
  const MakerSign({super.key});
  @override
  Widget build(BuildContext context) {
    final soft = softInk(context), ink = isDark(context) ? Colors.white : const Color(0xFF1F1B14);
    const ver = String.fromEnvironment('VER'), build = String.fromEnvironment('BUILD', defaultValue: '0');
    return Padding(
      // close under «تطبيقاتنا», and small (asked 2027-01-01: the name smaller in the same hand, its lines nearer to it,
      // and the way to Telegram very small, as a link)
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 8),
      child: Column(children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(textDirection: TextDirection.rtl, mainAxisSize: MainAxisSize.min, children: [
            Text('أبو عبد الرحمن الأثري', textDirection: TextDirection.rtl, style: TextStyle(fontFamily: 'Ruqaa', fontSize: 21, height: 1.4, fontWeight: FontWeight.w700, color: ink)),
            const SizedBox(width: 7),
            // the gold mark that stands beside his name
            Container(
              width: 14,
              height: 14,
              margin: const EdgeInsets.only(top: 6),
              decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFDDC277), Color(0xFFA97F3B)])),
              child: const Icon(Sf.check_rounded, size: 9, color: Colors.white),
            ),
          ]),
        ),
        Text('عفا الله عنه', textDirection: TextDirection.rtl, style: TextStyle(fontFamily: 'Ruqaa', fontSize: 14, height: 1.3, color: soft)),
        const SizedBox(height: 6),
        // the way to him: the same button as before (the blue plane and «اضغط هنا»), only small: not a link (he said so,
        // 2027-01-01)
        Semantics(
          button: true,
          label: tr('قناته على تيليجرام للتواصل'),
          child: Pulse(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => launchUrl(Uri.parse(kMakerChannel), mode: LaunchMode.externalApplication),
              child: Container(
                padding: const EdgeInsetsDirectional.fromSTEB(4, 4, 12, 4),
                decoration: BoxDecoration(
                  color: isDark(context) ? const Color(0xFF1C1C1E) : Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [if (!isDark(context)) BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 8, offset: const Offset(0, 3))],
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Container(
                    width: 22,
                    height: 22,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF37AEE2), Color(0xFF1E96C8)])),
                    child: const Directionality(textDirection: TextDirection.ltr, child: Padding(padding: EdgeInsets.only(right: 1, top: 1), child: Icon(Sf.send_rounded, size: 12, color: Colors.white))),
                  ),
                  const SizedBox(width: 7),
                  Text(tr('اضغط هنا'), style: TextStyle(fontSize: 12, height: 1.4, fontWeight: FontWeight.w800, color: ink)),
                ]),
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => versionTap(context),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
            child: Text('${tr('تبيان القرآن')} • ${tr('الإصدار')} ${ver == '' ? '1.0.$build' : ver}', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: soft, fontWeight: FontWeight.w600)),
          ),
        ),
      ]),
    );
  }
}
