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

/// The small arrow on «تصفح»: there while the page stands at its head, over the bar; gone once the page moves;
/// pressed, it moves the page down.
void main() {
  testWidgets('the arrow that tells of more below', (t) async {
    SharedPreferences.setMockInitialValues({'seenWelcome': true, 'lang': 'ar', 'x_permAsked': 1});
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
    // the sections are there once the word of where to go is taken
    for (var i = 0; i < 60; i++) {
      await rest(2);
      navRequest.value = null;
      navRequest.value = 0;
      if (navRequest.value == null) break;
    }
    await rest(20);
    final arrow = find.byIcon(Sf.arrow_downward_rounded).hitTestable();
    // a tip of the app floats there at first: the arrow waits for it to be closed
    if (MoreBelow.tip.value) {
      expect(arrow, findsNothing);
      await t.tap(find.byIcon(Sf.close_rounded).hitTestable().last);
      await rest(6);
    }
    await shot('more_top');
    expect(arrow, findsOneWidget);
    final at = t.getCenter(arrow);
    expect(at.dy, lessThan(852 - 34 - 76), reason: 'over the bar');
    await t.tapAt(at);
    await rest(6);
    expect(arrow, findsNothing, reason: 'gone once the page has moved');
    await shot('more_down');
    // the mark of the open section takes the page back to its head, and the arrow is there again
    await t.tap(find.text('تصفح').hitTestable().last);
    await rest(6);
    expect(arrow, findsOneWidget);
    // and so in each of the other sections; from the small circle two quick presses do it
    for (final (i, name) in [(kTabListen, 'استمع'), (kTabLibrary, 'المكتبة'), (kTabBrowse, 'تصفح')]) {
      navRequest.value = i;
      await rest(10);
      double at() {
        var o = 0.0;
        for (final e in find.byType(Scrollable).hitTestable().evaluate()) {
          final s = (e as StatefulElement).state as ScrollableState;
          if (axisDirectionToAxis(s.axisDirection) == Axis.vertical && s.position.pixels > o) o = s.position.pixels;
        }
        return o;
      }

      await t.dragFrom(const Offset(200, 600), const Offset(0, -420));
      await rest(6);
      expect(at(), greaterThan(100), reason: name);
      final open = find.text(name).hitTestable();
      debugPrint('$name at ${at()} marks ${[for (final e in open.evaluate()) t.getCenter(find.byElementPredicate((x) => identical(x, e)))]} root ${rootTab.value} small ${BarRoutes.I.rootSmall.value}');
      await shot('press_$i');
      if (open.evaluate().isNotEmpty && t.getCenter(open.last).dy > 700) {
        await t.tap(open.last);
      } else {
        // the bar is a small circle now
        await t.tapAt(const Offset(393 - 46, 852 - 34 - 34));
        await t.pump(const Duration(milliseconds: 60));
        await t.tapAt(const Offset(393 - 46, 852 - 34 - 34));
      }
      await rest(8);
      expect(at(), lessThan(1), reason: '$name goes back to its head');
      expect(rootTab.value, i, reason: 'and stays the open one');
    }
    await shot('more_back');
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 90));
    t.takeException();
  });
}
