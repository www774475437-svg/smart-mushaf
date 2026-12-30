// ignore_for_file: invalid_use_of_visible_for_testing_member, avoid_print
// The lines of a page that did not change are kept while he recites (mushaf_lines.dart). Here a page goes through a
// recitation word by word, and at each step what stands on it is compared, point by point, with the same page made
// from nothing: a difference in one point fails.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Icon;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_mushaf/data/layout.dart';
import 'package:smart_mushaf/data/quran.dart';
import 'package:smart_mushaf/services/settings.dart';
import 'package:smart_mushaf/services/store.dart';
import 'package:smart_mushaf/ui/common.dart';
import 'package:smart_mushaf/ui/mushaf_lines.dart';

void main() {
  testWidgets('kept lines are the lines', (t) async {
    SharedPreferences.setMockInitialValues({'lang': 'ar'});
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
      for (final (f, p) in [('Tajawal', 'assets/fonts/Tajawal-Regular.ttf'), ('UthmanicHafs', 'assets/fonts/UthmanicHafs.ttf')]) {
        await (FontLoader(f)..addFont(Future.value(ByteData.view(File(p).readAsBytesSync().buffer)))).load();
      }
      for (final p in [50, 1, 582, 604]) {
        await MushafLayout.I.ensureFont(p);
      }
    });
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(393, 852);
    addTearDown(t.view.reset);
    final ka = GlobalKey(), kb = GlobalKey();
    Future<Uint8List> pic(GlobalKey k) async => (await t.runAsync(() async {
          final img = await (k.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 1);
          return (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!.buffer.asUint8List();
        }))!;
    // the letters of a page come in softly when it is first shown: what is compared is the page at rest
    Future<void> rest() async {
      for (var i = 0; i < 12; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 1)));
        await t.pump(const Duration(milliseconds: 60));
      }
    }

    var compared = 0;
    for (final page in [50, 1, 582, 604]) {
      final keys = <String>[];
      final lines = MushafLayout.I.pages[page - 1];
      for (var i = 0; i < lines.length; i++) {
        if (lines[i].kind != 'w') continue;
        for (var k = 0; k < lines[i].words.length; k++) {
          if (!lines[i].words[k].end) keys.add('$i:$k');
        }
      }
      for (final theme in [ReadTheme.day, ReadTheme.night]) {
        AppSettings.I.theme = theme;
        for (var step = 0; step <= keys.length; step += 14) {
          final st = <String, int>{for (var x = 0; x < step; x++) keys[x]: const [1, 1, 1, 2, 1, 4, 1, 3, 1, 5, 6][(x * 7 + step ~/ 21) % 11]};
          final start = step > 20 ? keys[14] : null;
          var tapped = '';
          Widget make(GlobalKey k, Key own) => RepaintBoundary(
              key: k,
              child: SizedBox(
                  width: 393,
                  height: 852,
                  child: MushafLinesPage(key: own, page: page, recite: st, reciteStart: start, onLongPress: (_) {}, onWordTap: (key, _) => tapped = key)));
          Future<void> put(Widget w) => t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(theme == ReadTheme.night), home: Directionality(textDirection: TextDirection.rtl, child: Material(child: w))));
          await put(make(ka, ValueKey('kept$page')));
          await rest();
          final a = await pic(ka);
          if (step == 21) {
            final at = t.getCenter(find.byType(MushafLinesPage));
            await t.tapAt(at);
            await t.pump(const Duration(milliseconds: 400));
            expect(tapped.isNotEmpty || page != 50, true, reason: 'a kept line answers the touch');
          }
          await t.pumpWidget(const SizedBox());
          await put(make(kb, UniqueKey()));
          await rest();
          final b = await pic(kb);
          // the kept page is made again from its own state on the next step: walk it through every step before this one
          var diff = 0;
          for (var x = 0; x < a.length; x++) {
            if (a[x] != b[x]) diff++;
          }
          expect(diff, 0, reason: 'page $page step $step $theme');
          compared++;
        }
      }
      // and the same walk with the page never taken down between the steps
      AppSettings.I.theme = ReadTheme.day;
      final own = ValueKey('walk$page');
      Map<String, int> at(int step) => {for (var x = 0; x < step; x++) keys[x]: const [1, 1, 1, 2, 1, 4, 1, 3, 1, 5, 6][(x * 7 + step ~/ 21) % 11]};
      Widget one(GlobalKey k, Key own, Map<String, int> st) =>
          RepaintBoundary(key: k, child: SizedBox(width: 393, height: 852, child: MushafLinesPage(key: own, page: page, recite: st, onLongPress: (_) {}, onWordTap: (_, __) {})));
      Widget app(List<Widget> l) => MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(false), home: Directionality(textDirection: TextDirection.rtl, child: Material(child: Stack(children: l))));
      for (var step = 0; step <= keys.length; step += 9) {
        await t.pumpWidget(app([one(ka, own, at(step))]));
        await rest();
        final a = await pic(ka);
        await t.pumpWidget(app([one(ka, own, at(step)), one(kb, UniqueKey(), at(step))]));
        await rest();
        final b = await pic(kb);
        var diff = 0;
        for (var x = 0; x < a.length; x++) {
          if (a[x] != b[x]) diff++;
        }
        expect(diff, 0, reason: 'walk page $page step $step');
        compared++;
      }
    }
    print('KEPT compared $compared pictures, no difference');
  });
}
