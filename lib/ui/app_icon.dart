import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/settings.dart';
import 'common.dart';

/// The icons the reader can give the app on his home screen. The first is the app's own.
const kAppIcons = <(String, String, String)>[
  ('', 'stand', 'الكرسي الأسود'),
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

String appIconLabel(String name) {
  for (final i in kAppIcons) {
    if (i.$1 == name) return tr(i.$3);
  }
  return tr('الكرسي الأسود');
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
            const SizedBox(height: 18),
            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 4,
              mainAxisSpacing: 10,
              childAspectRatio: 0.74,
              children: [
                for (final i in kAppIcons)
                  GestureDetector(
                      onTap: () async {
                        if (i.$1 == cur) return;
                        final ok = await AppIconSwitch.set(i.$1);
                        if (ok) {
                          cur = i.$1;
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
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: AspectRatio(aspectRatio: 1, child: Image.asset('assets/images/icon_${i.$2}.png', fit: BoxFit.cover)),
                          ),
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
