import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart' hide Icon, MaterialPageRoute;
import 'package:url_launcher/url_launcher.dart';

import '../services/cloud.dart';
import '../services/majlis_store.dart' show kSite;
import '../services/tr.dart';
import 'browse_kit.dart';
import 'common.dart';

/// On the website the app is only looked at, not used: after a short look (twenty seconds) a card that
/// cannot be closed stands over everything and leads to the app in the stores. Nothing can be registered
/// or counted from the site. The developer, entered with his own account, is let through.
class SiteGate extends StatefulWidget {
  final Widget child;

  /// For the pictures taken of the app's pages: the card as it stands when the time is up.
  static bool peek = false;
  const SiteGate({super.key, required this.child});
  @override
  State<SiteGate> createState() => _SiteGateState();
}

class _SiteGateState extends State<SiteGate> {
  Timer? _t;
  bool _shut = false;

  @override
  void initState() {
    super.initState();
    if (kIsWeb) {
      _t = Timer(const Duration(seconds: 20), () {
        if (mounted && !Cloud.I.isDev) setState(() => _shut = true);
      });
    }
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_shut && !SiteGate.peek) return widget.child;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Stack(children: [
      IgnorePointer(child: ExcludeFocus(child: ExcludeSemantics(child: widget.child))),
      Positioned.fill(child: ColoredBox(color: Colors.black.withValues(alpha: 0.58))),
      Center(
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: Material(
              color: Theme.of(context).scaffoldBackgroundColor,
              borderRadius: BorderRadius.circular(30),
              elevation: 18,
              shadowColor: Colors.black.withValues(alpha: dark ? 0.6 : 0.28),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 26, 22, 20),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  ClipRRect(borderRadius: BorderRadius.circular(20), child: Image.asset('assets/images/logo.png', width: 76, height: 76, errorBuilder: (_, __, ___) => const SizedBox(height: 76))),
                  const SizedBox(height: 16),
                  Text(tr('حمّل تطبيق «تبيان القرآن»'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, height: 1.5)),
                  const SizedBox(height: 6),
                  Text(tr('الموقع للتعريف بالتطبيق فقط. حمّله على هاتفك لتقرأ وتسمّع حفظك وتستمع، بلا إعلانات.'),
                      textAlign: TextAlign.center, style: TextStyle(fontSize: 14, height: 1.8, color: softInk(context))),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: SoftButton(
                        label: tr('حمّل التطبيق'),
                        icon: Sf.download_for_offline_outlined,
                        onTap: () => launchUrl(Uri.parse('${kSite}go.html'), webOnlyWindowName: '_self').catchError((_) => false)),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    ]);
  }
}
