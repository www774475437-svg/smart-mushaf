// The pages of «ادعم التطبيق» as they stand: the reader's, the developer's, and the ways in to them.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:smart_mushaf/data/browse_data.dart';
import 'package:smart_mushaf/data/quran.dart';
import 'package:smart_mushaf/main.dart';
import 'package:smart_mushaf/services/kids.dart';
import 'package:smart_mushaf/services/lite.dart';
import 'package:smart_mushaf/services/tr.dart';
import 'package:smart_mushaf/services/settings.dart';
import 'package:smart_mushaf/ui/kids_banner.dart';
import 'package:smart_mushaf/ui/kalima.dart';
import 'package:smart_mushaf/services/store.dart';
import 'package:smart_mushaf/services/support.dart';
import 'package:smart_mushaf/ui/common.dart';
import 'package:smart_mushaf/ui/more_screen.dart';
import 'package:smart_mushaf/ui/promo_strip.dart';

Future<void> _font(String f, List<String> l) async {
  final x = FontLoader(f);
  for (final p in l) {
    x.addFont(Future.value(ByteData.sublistView(File(p).readAsBytesSync())));
  }
  await x.load();
}

void main() {
  for (final (mode, small) in const [('day', false), ('dark', false), ('en', false), ('small', true)]) {
    testWidgets('kids banner $mode', (t) async {
      KidsStore.debugOn = true;
      Endless.still = false;
      SharedPreferences.setMockInitialValues({'seenWelcome': true, 'lang': 'ar', 'x_permAsked': 1, 'tasTourSeen': true});
      final bm = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      bm.allMessagesHandler = (channel, handler, message) {
        if (channel.startsWith('flutter/')) return handler != null ? handler(message) : bm.delegate.send(channel, message);
        if (channel.contains('pigeon')) return Future<ByteData?>.value(const StandardMessageCodec().encodeMessage(<Object?>[null]));
        return Future<ByteData?>.value(const StandardMethodCodec().encodeSuccessEnvelope(null));
      };
      await t.runAsync(() async {
        await AppSettings.I.init();
        try {
          await UserStore.I.init();
        } catch (_) {}
        await QuranData.I.load();
        await AdhkarData.I.load();
        await _font('Tajawal', ['assets/fonts/Tajawal-Regular.ttf', 'assets/fonts/Tajawal-Medium.ttf', 'assets/fonts/Tajawal-Bold.ttf']);
        await _font('UthmanicHafs', ['assets/fonts/UthmanicHafs.ttf']);
        await _font('MaterialIcons', ['/home/claude/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf']);
        final cfg = jsonDecode(File('.dart_tool/package_config.json').readAsStringSync()) as Map;
        for (final p in cfg['packages'] as List) {
          if ((p as Map)['name'] == 'cupertino_icons') {
            await _font('packages/cupertino_icons/CupertinoIcons', ['${Uri.parse(p['rootUri'] as String).toFilePath()}/assets/CupertinoIcons.ttf']);
          }
        }
      });
      final size = small ? const Size(320, 568) : const Size(393, 852);
      t.view.physicalSize = size * 2;
      t.view.devicePixelRatio = 2;
      t.view.padding = const FakeViewPadding(top: 59 * 2, bottom: 34 * 2);
      addTearDown(t.view.reset);
      AppSettings.I.theme = mode == 'dark' ? ReadTheme.night : ReadTheme.day;
      AppSettings.I.lang = mode == 'en' ? 'en' : 'ar';
      SupportPay.peek = {for (final d in [...kSupportMain, ...kSupportMore]) d: '\$$d.00'};
      final now = DateTime.now().millisecondsSinceEpoch;
      Gift.peek = [
        Gift(id: '1', name: 'عبد الله بن سعيد', os: 'ios', dollars: 25, at: now),
        Gift(id: '2', os: 'android', dollars: 5, at: now - 86400000),
        Gift(id: '3', name: 'أحمد', os: 'ios', dollars: 100, at: now - 3 * 86400000, trial: true),
      ];
      final faults = <String>[];
      final old = FlutterError.onError;
      FlutterError.onError = (d) {
        final s = d.exceptionAsString();
        if (!s.contains('Firebase') && !s.contains('no-app') && !s.contains('PluginException') && !s.contains('PlatformException')) faults.add('$s\n${d.stack.toString().split('\n').where((l) => l.contains('smart_mushaf')).take(3).join('\n')}');
        old?.call(d);
      };
      final key = GlobalKey();
      Future<void> rest(int n) async {
        for (var i = 0; i < n; i++) {
          await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
          await t.pump(const Duration(milliseconds: 200));
        }
        t.takeException();
      }

      final tag = 'kb_$mode';
      Future<void> shot(String n, {double by = 1.5}) async {
        await t.runAsync(() async {
          final img = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: by);
          final d = await img.toByteData(format: ui.ImageByteFormat.png);
          Directory('peek').createSync();
          File('peek/${tag}_$n.png').writeAsBytesSync(d!.buffer.asUint8List());
        });
      }

      AppSettings.I.openMushaf = false;
      rootTab.value = kTabBrowse;
      await t.pumpWidget(RepaintBoundary(key: key, child: const SmartMushafApp()));
      await rest(10);
      final strip = find.descendant(of: find.byType(PromoStrip), matching: find.byType(PageView));
      for (var i = 0; i < 7; i++) {
        if (find.byType(KidsBanner).hitTestable().evaluate().isNotEmpty) break;
        await t.drag(strip, const Offset(300, 0));
        await rest(5);
      }
      expect(find.byType(KidsBanner).hitTestable(), findsOneWidget);
      await shot('strip', by: 2);
      for (var i = 0; i < 14; i++) {
        if (find.text(tr('آية اليوم')).hitTestable().evaluate().isNotEmpty) break;
        await t.dragFrom(Offset(size.width / 2, size.height * 0.60), Offset(0, -size.height * 0.36));
        await rest(3);
      }
      await rest(3);
      await shot('page', by: 2);
      // it moves by itself while it is in sight, and stands while the page is under the finger
      Animation<double> an(Finder f) {
        for (final e in find.descendant(of: f, matching: find.byType(CustomPaint)).evaluate()) {
          final p = (e.widget as CustomPaint).painter;
          if ('${p.runtimeType}' == '_Sky') return (p as dynamic).t as Animation<double>;
        }
        throw 'none';
      }

      Future<double> moved(Animation<double> a, int n) async {
        final a0 = a.value;
        for (var i = 0; i < n; i++) {
          await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
          await t.pump(const Duration(milliseconds: 33));
        }
        return a.value - a0;
      }

      final sky = an(find.byType(KidsBanner).last);
      final m1 = await moved(sky, 30);
      final g = await t.startGesture(Offset(size.width / 2, size.height * 0.5));
      await g.moveBy(const Offset(0, -30));
      await t.pump(const Duration(milliseconds: 16));
      await g.moveBy(const Offset(0, -20));
      await t.pump(const Duration(milliseconds: 16));
      final m2 = await moved(sky, 12);
      await g.up();
      await rest(6);
      await t.dragFrom(Offset(size.width / 2, size.height * 0.4), Offset(0, size.height * 3));
      await rest(8);
      final gone = find.byType(KidsBanner).evaluate().length < 2;
      debugPrint('MOVES $mode free $m1 held $m2 ${gone ? 'and away when out of sight' : ''}');
      expect(m1, greaterThan(0));
      expect(m2, 0);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(minutes: 11));
      t.takeException();
      FlutterError.onError = old;
      for (final f in faults.toSet()) {
        debugPrint('FAULT $f');
      }
    }, timeout: const Timeout(Duration(minutes: 5)));
  }
}
