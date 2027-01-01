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
import 'package:smart_mushaf/ui/our_apps.dart';
import 'package:smart_mushaf/ui/licenses.dart';
import 'package:smart_mushaf/ui/about_screen.dart';
import 'package:smart_mushaf/ui/majlis_sheikhs.dart';
import 'package:smart_mushaf/services/majlis_cloud.dart';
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
      Endless.still = true;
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
        await _font('Ruqaa', [for (final f in Directory('assets/ruqaa').listSync().whereType<File>()) if (f.path.contains('Ruqaa')) f.path]);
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
      OurApps.peek = {'القرآن كروما': mode != 'day', 'مكتبة العلماء السلفية': true};
      MajlisCloud.I.loaded = true;
      MajlisCloud.I.demoAll = true;
      await t.pumpWidget(RepaintBoundary(key: key, child: const SmartMushafApp()));
      await rest(12);
      for (var i = 0; i < 40; i++) {
        if (find.text(tr('وضع الكفيف')).hitTestable().evaluate().isNotEmpty) break;
        await t.dragFrom(Offset(size.width / 2, size.height * 0.62), Offset(0, -size.height * 0.12));
        await rest(2);
      }
      expect(find.text(tr('وضع الكفيف')), findsOneWidget);
      await shot('blind', by: 2);
      await t.tap(find.text(tr('وضع الكفيف')));
      await rest(4);
      await shot('blind_word', by: 2);
      await t.tap(find.text(tr('حسنًا')));
      await rest(3);
      navRequest.value = kTabSettings;
      await rest(8);
      for (var i = 0; i < 30; i++) {
        if (find.textContaining(tr('الإصدار')).hitTestable().evaluate().isNotEmpty) break;
        await t.dragFrom(Offset(size.width / 2, size.height * 0.62), Offset(0, -size.height * 0.4));
        await rest(2);
      }
      await rest(3);
      expect(find.byType(OurApps), findsOneWidget);
      expect(find.byType(MakerSign), findsOneWidget);
      await shot('set', by: 2);
      final nav = BarRoutes.navKey.currentState!;
      nav.push(MaterialPageRoute<void>(builder: (_) => const AboutScreen()));
      await rest(6);
      await shot('about', by: 2);
      nav.pop();
      await rest(3);
      nav.push(MaterialPageRoute<void>(builder: (_) => Scaffold(body: ListView(padding: const EdgeInsets.fromLTRB(16, 60, 16, 60), children: const [SheikhsSection(branch: 0)]))));
      await rest(6);
      await shot('sheikhs', by: 2);
      nav.pop();
      await rest(3);
      nav.push(MaterialPageRoute<void>(builder: (_) => const LegalScreen()));
      await rest(6);
      await shot('legal', by: 2);
      nav.push(MaterialPageRoute<void>(builder: (_) => const LicensesScreen()));
      await rest(6);
      await shot('lic', by: 2);
      nav.pop();
      await rest(3);
      nav.pop();
      await rest(3);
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
