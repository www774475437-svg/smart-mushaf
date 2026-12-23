import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_mushaf/services/majlis_cloud.dart';
import 'package:smart_mushaf/services/prayer_ctl.dart';
import 'package:smart_mushaf/services/settings.dart';
import 'package:smart_mushaf/services/store.dart';
import 'package:smart_mushaf/ui/browse_kit.dart';
import 'package:smart_mushaf/ui/common.dart';
import 'package:smart_mushaf/ui/majlis_sheikhs.dart';
import 'package:smart_mushaf/ui/prayer_screen.dart';
import 'package:smart_mushaf/ui/tools.dart';

/// Draws the Hijri calendar, the prayer times' page and the sheikh's quiet mark, to be looked at before
/// they go out. A page that cannot be drawn here says why and the others go on.
Future<void> _font(String family, List<String> files) async {
  final l = FontLoader(family);
  for (final f in files) {
    l.addFont(Future.value(ByteData.view(File(f).readAsBytesSync().buffer)));
  }
  await l.load();
}

void main() {
  testWidgets('the third batch of pages', (t) async {
    SharedPreferences.setMockInitialValues({});
    final bm = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    bm.allMessagesHandler = (channel, handler, message) {
      if (channel.startsWith('flutter/')) return handler != null ? handler(message) : bm.delegate.send(channel, message);
      return Future<ByteData?>.value(const StandardMethodCodec().encodeSuccessEnvelope(null));
    };
    await t.runAsync(() async {
      await AppSettings.I.init();
      try {
        await UserStore.I.init();
      } catch (_) {}
      await _font('Tajawal', ['assets/fonts/Tajawal-Regular.ttf', 'assets/fonts/Tajawal-Medium.ttf', 'assets/fonts/Tajawal-Bold.ttf']);
      try {
        final cfg = jsonDecode(File('.dart_tool/package_config.json').readAsStringSync()) as Map;
        for (final p in cfg['packages'] as List) {
          if ((p as Map)['name'] == 'cupertino_icons') {
            final root = Uri.parse(p['rootUri'] as String).toFilePath();
            await _font('packages/cupertino_icons/CupertinoIcons', ['$root/assets/CupertinoIcons.ttf']);
          }
        }
      } catch (_) {}
    });
    final key = GlobalKey();
    Future<void> open(Widget page, {bool dark = false}) async {
      t.view.physicalSize = const Size(393, 852) * 3;
      t.view.devicePixelRatio = 3;
      await t.pumpWidget(RepaintBoundary(
        key: key,
        child: MaterialApp(
          key: UniqueKey(),
          debugShowCheckedModeBanner: false,
          theme: buildTheme(dark),
          home: Directionality(textDirection: TextDirection.rtl, child: page),
        ),
      ));
      await t.pump(const Duration(milliseconds: 600));
      await t.pump(const Duration(milliseconds: 600));
    }

    Future<void> save(String name) async {
      final e = t.takeException();
      if (e != null) debugPrint('PEEK $name: ${e.toString().split('\n').take(6).join(' | ')}');
      await t.runAsync(() async {
        final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final img = await b.toImage(pixelRatio: 2);
        final d = await img.toByteData(format: ui.ImageByteFormat.png);
        Directory('peek').createSync();
        File('peek/$name.png').writeAsBytesSync(d!.buffer.asUint8List());
      });
    }

    await open(const HijriScreen());
    await save('b3_hijri');
    await open(const HijriScreen(), dark: true);
    await save('b3_hijri_dark');

    // the sheikh's mark: on a light card, small in a row, and on the dark head of his page
    await open(Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final s in kDemoSheikhs.take(2))
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: SoftCard(
                  child: Row(children: [
                    SheikhMark(s, size: 48),
                    const SizedBox(width: 12),
                    Expanded(child: Text(s.name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
                  ]),
                ),
              ),
            DarkHead(
              child: Column(children: [
                SheikhMark(kDemoSheikhs[1], size: 72, onDark: true),
                const SizedBox(height: 12),
                Text(kDemoSheikhs[1].name, style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w800)),
              ]),
            ),
          ]),
        ),
      ),
    ));
    await save('b3_marks');

    try {
      PrayerCtl.I.setPlace(42.3928, -83.0496, 'Hamtramck، ميشيغان، الولايات المتحدة');
      await open(const PrayerScreen());
      await save('b3_prayer');
      await open(const PrayerScreen(), dark: true);
      await save('b3_prayer_dark');
    } catch (e) {
      debugPrint('PEEK prayer: $e');
    }
    t.takeException();
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump(const Duration(seconds: 2));
    t.takeException();
  });
}
