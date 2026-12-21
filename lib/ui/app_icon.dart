import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' hide Icon, showModalBottomSheet;
import 'glass_sheet.dart';
import 'package:flutter/services.dart';

import '../services/audio.dart';
import '../services/cloud.dart';
import '../services/settings.dart';
import 'common.dart';

/// The icons the reader can give the app on his home screen. The first is the app's own.
const kAppIcons = <(String, String, String)>[
  ('', 'goldbook', 'المصحف الذهبي'),
  ('IconStand', 'stand', 'الكرسي الأسود'),
  ('IconSilver', 'silverm', 'الفضية'),
  ('IconVelvet', 'velvet', 'الخضراء المخملية'),
  ('IconMaroon', 'maroon', 'العنابية'),
  ('IconTeal', 'teal', 'الزرقاء المخملية'),
  ('IconGold', 'gold', 'الذهبية'),
  ('IconFlatGreen', 'flatgreen', 'الخضراء'),
  ('IconBlack', 'black', 'السوداء'),
  ('IconNavy', 'navy', 'الزرقاء'),
  ('IconClassic', 'classic', 'الأولى'),
];

class AppIconSwitch {
  static const _ch = MethodChannel('tibyan/icon');

  /// Only the phone apps can change their icon (not the website).
  static bool get possible => !kIsWeb && (defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.android);

  static Future<String> current() async {
    if (!possible) return '';
    try {
      final v = await _ch.invokeMethod<String>('get');
      return (v == null || v == 'IconMain') ? '' : v;
    } catch (_) {
      return '';
    }
  }

  static Future<bool> set(String name) async {
    if (!possible) return false;
    try {
      return await _ch.invokeMethod<bool>('set', name) ?? false;
    } catch (_) {
      return false;
    }
  }
}

/// Icons the developer hid from readers (by their picture name).
List<String> appIconsHidden() => ((Cloud.I.config['iconsHidden'] as List?) ?? const []).map((e) => '$e').toList();

String appIconLabel(String name) {
  for (final i in kAppIcons) {
    if (i.$1 == name) return tr(i.$3);
  }
  return tr('المصحف الذهبي');
}

/// The sheet with the four icons; a tap gives the app that icon.
Future<void> showAppIconPicker(BuildContext context, {VoidCallback? onChanged}) async {
  var cur = await AppIconSwitch.current();
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (c) => StatefulBuilder(
      builder: (c, setS) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(tr('أيقونة التطبيق'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text(tr('اختر الأيقونة التي تظهر على شاشة جوالك'),
                textAlign: TextAlign.center, style: const TextStyle(fontSize: 12.5, color: Colors.grey)),
            if (Cloud.I.isDev) ...[
              const SizedBox(height: 6),
              Text(tr('للمطوّر: اضغط مطوّلًا على أيقونة لتخفيها عن القرّاء أو تظهرها'),
                  textAlign: TextAlign.center, style: const TextStyle(fontSize: 11.5, color: kGoldDeep)),
            ],
            const SizedBox(height: 18),
            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 4,
              mainAxisSpacing: 10,
              childAspectRatio: 0.74,
              children: [
                for (final i in kAppIcons.where((i) => Cloud.I.isDev || i.$1.isEmpty || i.$1 == cur || !appIconsHidden().contains(i.$2)))
                  GestureDetector(
                      onLongPress: !Cloud.I.isDev || i.$1.isEmpty
                          ? null
                          : () async {
                              final h = appIconsHidden();
                              final hide = !h.contains(i.$2);
                              hide ? h.add(i.$2) : h.remove(i.$2);
                              await Cloud.I.setConfig({'iconsHidden': h});
                              Cloud.I.config['iconsHidden'] = h;
                              setS(() {});
                              if (context.mounted) toast(context, hide ? tr('أُخفيت عن القرّاء') : tr('تظهر للقرّاء'));
                            },
                      onTap: () async {
                        if (i.$1 == cur) return;
                        final ok = await AppIconSwitch.set(i.$1);
                        if (ok) {
                          cur = i.$1;
                          // the lock screen shows the new icon from the next recitation on
                          AudioCtl.I.prepArt();
                          setS(() {});
                          onChanged?.call();
                        }
                        if (context.mounted) toast(context, ok ? tr('تغيّرت أيقونة التطبيق') : tr('تعذّر تغيير الأيقونة'));
                      },
                      child: Column(children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          margin: const EdgeInsets.symmetric(horizontal: 6),
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: i.$1 == cur ? kGoldDeep : Colors.transparent, width: 2.4),
                          ),
                          child: Stack(children: [
                            Opacity(
                              opacity: appIconsHidden().contains(i.$2) ? 0.35 : 1,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(16),
                                child: AspectRatio(aspectRatio: 1, child: Image.asset('assets/images/icon_${i.$2}.png', fit: BoxFit.cover)),
                              ),
                            ),
                            if (appIconsHidden().contains(i.$2))
                              const Positioned.fill(child: Center(child: Icon(Sf.visibility_off_rounded, color: Colors.white, size: 26))),
                          ]),
                        ),
                        const SizedBox(height: 8),
                        Text(tr(i.$3),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                fontSize: 11.5, fontWeight: i.$1 == cur ? FontWeight.w800 : FontWeight.w500, color: i.$1 == cur ? kGoldDeep : null)),
                      ]),
                    ),
              ],
            ),
          ]),
        ),
      ),
    ),
  );
}
