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
import 'package:smart_mushaf/services/settings.dart';
import 'package:smart_mushaf/services/store.dart';
import 'package:smart_mushaf/services/use_time.dart' show arenaDay;
import 'package:smart_mushaf/services/support.dart';
import 'package:smart_mushaf/ui/common.dart';
import 'package:smart_mushaf/ui/more_screen.dart';
import 'package:smart_mushaf/ui/promo_strip.dart';
import 'package:smart_mushaf/ui/support_screen.dart';

Future<void> _font(String f, List<String> l) async {
  final x = FontLoader(f);
  for (final p in l) {
    x.addFont(Future.value(ByteData.sublistView(File(p).readAsBytesSync())));
  }
  await x.load();
}

void main() {
  for (final small in const [false, true]) {
    testWidgets('support ${small ? 'small' : ''}', (t) async {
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
      AppSettings.I.theme = ReadTheme.day;
      SupportPay.peek = {for (final d in [...kSupportMain, ...kSupportMore]) d: '\$$d.00'};
      final now = DateTime.now().millisecondsSinceEpoch;
      Gift.peek = [
        Gift(id: '1', name: 'عبد الله بن سعيد', os: 'ios', dollars: 25, at: now, note: 'جزاكم الله خيرًا على هذا التطبيق، نفع الله بكم.'),
        Gift(id: '2', os: 'android', dollars: 5, at: now - 86400000),
        Gift(id: '3', name: 'أحمد', os: 'ios', dollars: 100, at: now - 3 * 86400000, trial: true),
      ];
      final d = arenaDay();
      SupportNums.peek = {
        'now': SupportNums(people: 812, read: 4120, listen: 2310, recite: 640, day: d, at: now, span: 'now'),
        'y': SupportNums(people: 1692, read: 10893, listen: 6497, recite: 1526, day: d - 1, at: now, span: 'y'),
        'w': SupportNums(people: 4310, read: 48210, listen: 30127, recite: 8120, day: d, at: now, span: 'w'),
        'all': SupportNums(people: 6120, read: 90500, listen: 61200, recite: 15800, at: now, span: 'all'),
      };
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

      final tag = small ? 'sup_s' : 'sup';
      Future<void> shot(String n, {double by = 1.5}) async {
        await t.runAsync(() async {
          final img = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: by);
          final d = await img.toByteData(format: ui.ImageByteFormat.png);
          Directory('peek').createSync();
          File('peek/${tag}_$n.png').writeAsBytesSync(d!.buffer.asUint8List());
        });
      }

      rootTab.value = AppSettings.I.openMushaf ? kTabMushaf : kTabBrowse;
      await t.pumpWidget(RepaintBoundary(key: key, child: const SmartMushafApp()));
      await t.runAsync(() async {
        final c = key.currentContext!;
        await precacheImage(const AssetImage('assets/support/1.webp'), c);
        await precacheImage(const AssetImage('assets/support/2.webp'), c);
      });
      await rest(8);
      final nav = BarRoutes.navKey.currentState!;
      nav.push(MaterialPageRoute<void>(builder: (_) => const SupportScreen()));
      await rest(6);
      await shot('1');
      if (!small) await shot('review', by: 3);
      final sc = find.descendant(of: find.byType(SupportScreen), matching: find.byType(Scrollable)).first;
      if (small) {
        await t.scrollUntilVisible(find.text('مبلغ آخر'), 60, scrollable: sc);
      }
      expect(find.text('مبلغ آخر'), findsOneWidget);
      if (small) await t.drag(sc, const Offset(0, 170));
      await rest(2);
      await shot('pick');
      await t.tap(find.text('مبلغ آخر'));
      await rest(6);
      await shot('more');
      await t.tap(find.text('\$300'));
      await rest(5);
      expect(find.textContaining('\$300'), findsWidgets);
      for (var i = 2; i < 5; i++) {
        await t.drag(sc, Offset(0, -size.height * 0.62));
        await rest(4);
        await shot('$i');
      }
      SupportPay.I.made = 25;
      SupportPay.I.step = PayStep.done;
      // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
      SupportPay.I.notifyListeners();
      await rest(6);
      expect(find.text('جزاك الله خيرًا وبارك فيك'), findsOneWidget);
      await shot('thanks');
      await t.tap(find.text('تم'));
      await rest(5);
      nav.pop();
      await rest(3);
      nav.push(MaterialPageRoute<void>(builder: (_) => const SupportDevScreen()));
      await rest(6);
      await shot('dev1');
      final sd = find.descendant(of: find.byType(SupportDevScreen), matching: find.byType(Scrollable)).first;
      await t.drag(sd, Offset(0, -size.height * 0.62));
      await rest(4);
      await shot('dev2');
      await t.drag(sd, Offset(0, -size.height));
      await rest(4);
      await shot('dev3');
      for (final k in ['w', 'now']) {
        SupportStore.I.takeNums(SupportNums.peek![k]!.map);
        nav.push(MaterialPageRoute<void>(builder: (_) => const SupportScreen()));
        await rest(5);
        await shot('span_$k');
        nav.pop();
        await rest(3);
      }
      nav.pop();
      await rest(3);
      nav.push(MaterialPageRoute<void>(builder: (_) => MoreScreen(onTab: (_) {})));
      await rest(4);
      expect(find.text('ادعم التطبيق'), findsWidgets);
      await shot('in_more');
      nav.pop();
      await rest(3);
      nav.push(MaterialPageRoute<void>(builder: (_) => const StripAllScreen(dev: false)));
      await rest(5);
      await shot('strip');
      nav.pop();
      await rest(3);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(minutes: 11));
      t.takeException();
      FlutterError.onError = old;
      for (final f in faults.toSet()) {
        debugPrint('FAULT $f');
      }
      expect(faults, isEmpty);
    }, timeout: const Timeout(Duration(minutes: 5)));
  }
}
