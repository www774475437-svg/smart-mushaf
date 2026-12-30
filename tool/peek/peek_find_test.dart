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
import 'package:smart_mushaf/data/tafsir.dart';
import 'package:smart_mushaf/main.dart';
import 'package:smart_mushaf/services/settings.dart';
import 'package:smart_mushaf/services/store.dart';
import 'package:smart_mushaf/ui/common.dart';
import 'package:smart_mushaf/ui/reader.dart' show MushafScreen;
import 'package:smart_mushaf/ui/search.dart';

/// «البحث»: what stands in it before a word is written, what it finds of every kind and marks, each kind alone,
/// a number written outright; and its coming down over the mushaf at a pull, and going at a pull.
void main() {
  testWidgets('the search', (t) async {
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
      await TafsirService.I.init();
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
    for (var i = 0; i < 60; i++) {
      await rest(2);
      navRequest.value = null;
      navRequest.value = kTabMushaf;
      if (navRequest.value == null) break;
    }
    await rest(16);
    mushafRequest.value = (3, null);
    await rest(10);
    // drawn down over the mushaf
    final f = await t.startGesture(const Offset(200, 300));
    for (var i = 0; i < 6; i++) {
      await f.moveBy(const Offset(0, 12));
      await t.pump(const Duration(milliseconds: 30));
    }
    await shot('find_pull');
    for (var i = 0; i < 6; i++) {
      await f.moveBy(const Offset(0, 14));
      await t.pump(const Duration(milliseconds: 30));
    }
    await f.up();
    await t.pump(const Duration(milliseconds: 120));
    await shot('find_drop');
    await rest(12);
    expect(find.byType(SearchScreen), findsOneWidget);
    await shot('find_home');
    // and it goes back at a pull
    await t.drag(find.byType(ListView).first, const Offset(0, 260));
    await rest(10);
    expect(find.byType(SearchScreen), findsNothing);
    expect(find.byType(MushafScreen), findsWidgets);

    BarRoutes.navKey.currentState!.push(DropRoute(builder: (_) => const SearchScreen()));
    await rest(12);
    Future<void> type(String s) async {
      await t.enterText(find.byType(TextField).first, s);
      await rest(4);
      for (var i = 0; i < 40; i++) {
        await rest(2);
        if (find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
      }
    }

    await type('الضحى');
    await shot('find_all1');
    final st = Stopwatch()..start();
    await type('الصبر');
    debugPrint('FIND took ${st.elapsedMilliseconds} ms');
    await shot('find_all2');
    for (final (n, name) in [('words', 'غريب القرآن'), ('roots', 'المعجم'), ('topics', 'موضوع الآيات'), ('tafsir', 'التفسير'), ('ayahs', 'نص القرآن'), ('books', 'الكتب')]) {
      final chip = find.text(name).hitTestable();
      if (chip.evaluate().isEmpty) {
        await t.drag(find.byType(ListView).at(1), const Offset(260, 0), warnIfMissed: false);
        await rest(4);
      }
      if (find.text(name).hitTestable().evaluate().isEmpty) {
        debugPrint('FIND no chip $name');
        continue;
      }
      await t.tap(find.text(name).hitTestable().first);
      await rest(6);
      await shot('find_$n');
    }
    await type('255');
    await shot('find_number');
    await type('زززز');
    await shot('find_none');
    // at night, and on the smallest screen
    await type('');
    AppSettings.I.theme = ReadTheme.night;
    await rest(6);
    await shot('find_night');
    AppSettings.I.theme = ReadTheme.day;
    t.view.physicalSize = const Size(320, 568) * 2;
    t.view.padding = const FakeViewPadding(top: 20 * 2);
    await rest(5);
    await type('الرحمن');
    await shot('find_small');
    BarRoutes.navKey.currentState!.pop();
    await rest(4);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(minutes: 11));
    t.takeException();
  }, timeout: const Timeout(Duration(minutes: 8)));
}
