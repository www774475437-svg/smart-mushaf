import 'package:flutter/material.dart' hide Icon, showModalBottomSheet;
import 'package:geolocator/geolocator.dart';

import '../services/notify.dart';
import '../services/prayer_ctl.dart';
import '../services/settings.dart';
import 'browse_kit.dart';
import 'common.dart';
import 'glass_sheet.dart';

/// Before the phone asks its own question, the app says in its own words why it wants it: a pane of
/// glass with the mark of what is asked, a few lines, the app's brown button, and «ليس الآن».
/// Returns true when the reader chose to go on.
Future<bool> explainPermission(BuildContext context, {required IconData icon, required String title, required String body, required String go}) async {
  final r = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) {
      final brown = brownOf(ctx);
      return SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 4, 24, 18),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(color: brown.withValues(alpha: 0.12), shape: BoxShape.circle),
              child: Icon(icon, size: 40, color: brown),
            ),
            const SizedBox(height: 14),
            Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, height: 1.5)),
            const SizedBox(height: 8),
            Text(body, textAlign: TextAlign.center, style: TextStyle(fontSize: 14.5, color: softInk(ctx), height: 1.8)),
            const SizedBox(height: 20),
            SoftButton(label: go, onTap: () => Navigator.of(ctx).pop(true)),
            const SizedBox(height: 6),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(tr('ليس الآن'), style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: softInk(ctx))),
            ),
          ]),
        ),
      );
    },
  );
  return r == true;
}

/// The first time the app opens after the welcome: the place (for the prayer times and the qibla), then
/// the alerts (for the adhan and the wird), each explained first and asked once.
Future<void> maybeAskFirstPermissions(BuildContext context) async {
  final st = AppSettings.I;
  if (!st.seenWelcome || st.numOf('permAsked') == 1) return;
  st.setNum('permAsked', 1);
  final pr = PrayerCtl.I;
  if (!pr.ready) {
    final go = await explainPermission(
      context,
      icon: Sf.location_on_rounded,
      title: tr('أوقات الصلاة واتجاه القبلة'),
      body: tr('نحتاج موقعك لنحسب أوقات الصلاة في مدينتك، ونريك اتجاه القبلة والمساجد القريبة منك. يُحسب ذلك على جوالك، ولا نحفظ موقعك عندنا.'),
      go: tr('متابعة'),
    );
    if (go) await pr.locate();
    if (!context.mounted) return;
  }
  if (st.textOf('notifOk').isEmpty) {
    final go = await explainPermission(
      context,
      icon: Sf.notifications_active_rounded,
      title: tr('تنبيهات الأذان والورد'),
      body: tr('لننبّهك عند دخول وقت كل صلاة، ونذكّرك بوردك وختمتك في الوقت الذي تختاره. لا نرسل إليك غير ما تختاره، وتغيّره متى شئت من الإعدادات.'),
      go: tr('متابعة'),
    );
    if (go && await Notify.ask()) st.setText('notifOk', '1');
  }
}

/// Whether the phone has said no to the place for good, so only its settings can allow it now.
Future<bool> locationRefused() async {
  try {
    final p = await Geolocator.checkPermission();
    return p == LocationPermission.deniedForever;
  } catch (_) {
    return false;
  }
}

/// Opens the app's page in the phone's settings, where the place and the alerts are allowed.
Future<void> openPhoneSettings() async {
  try {
    await Geolocator.openAppSettings();
  } catch (_) {}
}
