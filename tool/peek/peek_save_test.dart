// ignore_for_file: invalid_use_of_visible_for_testing_member
// The row of saving in the player: its three cells fit a narrow phone in both languages, and each opens the page
// of sharing the surah on its own part.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Icon;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_mushaf/data/layout.dart';
import 'package:smart_mushaf/data/quran.dart';
import 'package:smart_mushaf/data/reciters.dart';
import 'package:smart_mushaf/services/settings.dart';
import 'package:smart_mushaf/services/store.dart';
import 'package:smart_mushaf/ui/common.dart';
import 'package:smart_mushaf/ui/player.dart';
import 'package:smart_mushaf/ui/surah_share.dart';

void main() {
  testWidgets('the row of saving', (t) async {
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
      try {
        await Reciters.I.init();
      } catch (_) {}
      Future<void> font(String f, List<String> l) async {
        final x = FontLoader(f);
        for (final p in l) {
          x.addFont(Future.value(ByteData.view(File(p).readAsBytesSync().buffer)));
        }
        await x.load();
      }

      await font('Tajawal', ['assets/fonts/Tajawal-Regular.ttf', 'assets/fonts/Tajawal-Bold.ttf']);
      await font('UthmanicHafs', ['assets/fonts/UthmanicHafs.ttf']);
      final cfg = jsonDecode(File('.dart_tool/package_config.json').readAsStringSync()) as Map;
      for (final p in cfg['packages'] as List) {
        if ((p as Map)['name'] == 'cupertino_icons') await font('packages/cupertino_icons/CupertinoIcons', ['${Uri.parse(p['rootUri'] as String).toFilePath()}/assets/CupertinoIcons.ttf']);
      }
    });
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final key = GlobalKey();
    Future<void> shot(String name) => t.runAsync(() async {
          final img = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 1);
          final d = await img.toByteData(format: ui.ImageByteFormat.png);
          Directory('peek/save').createSync(recursive: true);
          File('peek/save/$name.png').writeAsBytesSync(d!.buffer.asUint8List());
        });
    Future<void> go(int ms) async {
      for (var i = 0; i < ms; i += 20) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 1)));
        await t.pump(const Duration(milliseconds: 20));
      }
    }

    final errs = <String>[];
    final old = FlutterError.onError;
    FlutterError.onError = (d) => errs.add(d.exceptionAsString().split('\n').first);
    for (final w in [320.0, 393.0]) {
      for (final dark in [false, true]) {
        t.view.physicalSize = Size(w, 700) * 2;
        await t.pumpWidget(RepaintBoundary(
          key: key,
          child: MaterialApp(
              key: ValueKey('$w$dark'),
              debugShowCheckedModeBanner: false,
              theme: buildTheme(dark),
              home: Directionality(
                  textDirection: TextDirection.rtl,
                  child: Scaffold(body: ListView(padding: const EdgeInsets.fromLTRB(20, 80, 20, 20), children: const [SaveRow(18)])))),
        ));
        await go(200);
        await shot('row_${w.toInt()}_${dark ? 'dark' : 'light'}');
        // every cell stands whole inside the row, its word in one line
        for (final s in ['حفظ صورة', 'حفظ فيديو', 'حفظ الصوت']) {
          expect(find.text(s), findsOneWidget);
          final r = t.getRect(find.text(s));
          expect(r.left >= 20 && r.right <= w - 20, true, reason: '$s at $w');
        }
      }
    }
    // each opens the page of sharing on its own part
    var n = 0;
    for (final s in ['حفظ صورة', 'حفظ فيديو', 'حفظ الصوت']) {
      await t.tap(find.text(s));
      await go(700);
      final page = t.widget<ShareSurahScreen>(find.byType(ShareSurahScreen));
      expect(page.s, 18);
      expect(page.tab, n);
      if (n == 1) await shot('video_page');
      t.state<NavigatorState>(find.byType(Navigator).first).pop();
      await go(700);
      expect(find.byType(ShareSurahScreen), findsNothing);
      n++;
    }
    FlutterError.onError = old;
    expect(errs, isEmpty, reason: errs.join(' | '));
  });
}
