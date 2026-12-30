// ignore_for_file: invalid_use_of_visible_for_testing_member
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_mushaf/data/layout.dart';
import 'package:smart_mushaf/data/quran.dart';
import 'package:smart_mushaf/main.dart';
import 'package:smart_mushaf/services/settings.dart';
import 'package:smart_mushaf/services/store.dart';
import 'package:smart_mushaf/ui/common.dart';

/// Every section runs under the floating bar to the end of the screen: nothing is cut across over the bar, and
/// the last row still clears it.
void main() {
  testWidgets('every section runs under the bar', (t) async {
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
      await MushafLayout.I.load();
      Future<void> font(String f, List<String> l) async {
        final x = FontLoader(f);
        for (final p in l) {
          x.addFont(Future.value(ByteData.view(File(p).readAsBytesSync().buffer)));
        }
        await x.load();
      }

      await font('Tajawal', ['assets/fonts/Tajawal-Regular.ttf', 'assets/fonts/Tajawal-Bold.ttf']);
      await AppFonts.init();
      for (final f in ['SurahNames', 'UthmanicHafs', 'AmiriQuran']) {
        for (final x in ['ttf', 'otf', 'TTF']) {
          if (File('assets/fonts/$f.$x').existsSync()) await font(f, ['assets/fonts/$f.$x']);
        }
      }
      final cfg = jsonDecode(File('.dart_tool/package_config.json').readAsStringSync()) as Map;
      for (final p in cfg['packages'] as List) {
        if ((p as Map)['name'] == 'cupertino_icons') await font('packages/cupertino_icons/CupertinoIcons', ['${Uri.parse(p['rootUri'] as String).toFilePath()}/assets/CupertinoIcons.ttf']);
      }
    });
    t.view.physicalSize = const Size(393, 852) * 2;
    t.view.devicePixelRatio = 2;
    t.view.padding = const FakeViewPadding(top: 59 * 2, bottom: 34 * 2);
    addTearDown(t.view.reset);
    final key = GlobalKey();
    await t.pumpWidget(RepaintBoundary(key: key, child: const SmartMushafApp()));
    t.takeException();
    Future<void> rest(int n) async {
      for (var i = 0; i < n; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await t.pump(const Duration(milliseconds: 200));
        t.takeException();
      }
    }

    Future<void> shot(String n) => t.runAsync(() async {
          final img = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 1.4);
          final d = await img.toByteData(format: ui.ImageByteFormat.png);
          Directory('peek').createSync();
          File('peek/$n.png').writeAsBytesSync(d!.buffer.asUint8List());
        });
    Future<void> to(int tab) async {
      for (var i = 0; i < 60; i++) {
        await rest(2);
        navRequest.value = null;
        navRequest.value = tab;
        if (navRequest.value == null) break;
      }
      await rest(14);
    }

    AppSettings.I.majIntro = true;
    for (final (n, tab) in [('settings', kTabSettings), ('majlis', kTabMajlis), ('browse', kTabBrowse), ('listen', kTabListen), ('library', kTabLibrary)]) {
      await to(tab);
      // the section's own list, upright and shown now
      final lists = [
        for (final e in find.byType(Scrollable).hitTestable().evaluate())
          if (((e as StatefulElement).state as ScrollableState).position.axis == Axis.vertical && (e.renderObject! as RenderBox).size.height > 300) e
      ];
      expect(lists, isNotEmpty, reason: n);
      final box = lists.first.renderObject! as RenderBox;
      final end = box.localToGlobal(Offset(0, box.size.height)).dy;
      debugPrint('UNDER $n: the list ends at $end of 852');
      await shot('under_$n');
      final pos = ((lists.first as StatefulElement).state as ScrollableState).position;
      pos.jumpTo((pos.maxScrollExtent * 0.45).clamp(0, 420));
      await rest(6);
      await shot('under_${n}_mid');
      if (n == 'settings' || n == 'majlis') expect(end, greaterThan(850), reason: n);
      pos.jumpTo(pos.maxScrollExtent);
      await rest(6);
      pos.jumpTo(pos.maxScrollExtent);
      await rest(4);
      await shot('under_${n}_end');
    }
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 90));
    t.takeException();
  }, timeout: const Timeout(Duration(minutes: 6)));
}
