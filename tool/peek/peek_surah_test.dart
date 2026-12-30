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
import 'package:smart_mushaf/ui/about_screen.dart' show ShareAppScreen;
import 'package:smart_mushaf/ui/ayah_sheet.dart' show LibraryScreen, showAyahSheet;
import 'package:smart_mushaf/ui/common.dart';
import 'package:smart_mushaf/ui/mushaf_lines.dart' show SurahFrame;
import 'package:smart_mushaf/ui/reader.dart' show MushafScreen;
import 'package:smart_mushaf/ui/smart_tafsir.dart';
import 'package:smart_mushaf/ui/surah_card.dart';
import 'package:smart_mushaf/ui/surah_share.dart';
import 'package:smart_mushaf/ui/tasmee.dart';

/// The sheet of a surah: its name on the mushaf's plate, the app's buttons, its numbers in one card, and the reasons
/// of its revelation; each button leads where it says.
void main() {
  testWidgets('the sheet of a surah', (t) async {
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
    for (var i = 0; i < 60; i++) {
      await rest(2);
      navRequest.value = null;
      navRequest.value = 0;
      if (navRequest.value == null) break;
    }
    await rest(20);
    expect(QuranData.I.asbab.isNotEmpty, true);
    // «الأجر بالنشر» stands beside «المزيد», the two of one size
    await t.dragUntilVisible(find.text('الأجر بالنشر'), find.byType(Scrollable).first, const Offset(0, -300));
    await rest(4);
    await t.drag(find.byType(Scrollable).first, const Offset(0, -220), warnIfMissed: false);
    await rest(6);
    await shot('surah_doors');
    final a = t.getCenter(find.text('الأجر بالنشر')), b = t.getCenter(find.text('المزيد'));
    expect((a.dy - b.dy).abs() < 2, true);
    await t.tap(find.text('الأجر بالنشر'));
    await rest(8);
    expect(find.byType(ShareAppScreen), findsOneWidget);
    BarRoutes.navKey.currentState!.pop();
    await rest(5);
    Future<void> open(int s) async {
      showSurahCard(BarRoutes.navKey.currentContext!, s);
      await rest(8);
    }

    Future<void> up() async {
      await t.fling(find.byType(ListView).last, const Offset(0, -500), 1500, warnIfMissed: false);
      await rest(8);
    }

    // the sheet over the mushaf's own page, opened by one touch on the surah's name there
    AppSettings.I.theme = ReadTheme.day;
    MushafScreen.open(BarRoutes.navKey.currentContext!, 551);
    await rest(20);
    final plate = find.byType(SurahFrame).hitTestable();
    expect(plate, findsWidgets);
    await t.tap(plate.first);
    await rest(12);
    expect(find.text('تلاوة السورة كاملة'), findsOneWidget);
    await shot('surah_1');
    await up();
    await shot('surah_2');
    final more = find.text('اقرأ الباقي');
    if (more.evaluate().isNotEmpty) {
      await t.ensureVisible(more.first);
      await rest(3);
      await t.tap(more.first);
      await rest(4);
      expect(find.text('إخفاء الباقي'), findsOneWidget);
    }
    await shot('surah_3');
    BarRoutes.navKey.currentState!.pop();
    await rest(6);

    // its words with their marks and without them, at a touch
    String? clip;
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
      if (c.method == 'Clipboard.setData') clip = (c.arguments as Map)['text'] as String;
      return null;
    });
    for (final (label, marks) in [('بالتشكيل', true), ('بلا تشكيل', false)]) {
      await open(112);
      await t.tap(find.text('نسخ نص السورة'));
      await rest(6);
      await shot('surah_menu');
      await t.tap(find.text(label).last);
      await rest(4);
      expect(clip, isNotNull);
      debugPrint('SURAH TEXT: $clip');
      expect(clip!.contains('\u0651') || clip!.contains('\u064F'), marks);
      expect(clip!.contains('﴿4﴾'), true);
      clip = null;
      BarRoutes.navKey.currentState!.pop();
      await rest(5);
    }

    // the page of sharing: its picture, its video and its sound
    await open(61);
    await t.tap(find.text('مشاركة كصورة أو فيديو أو صوت'));
    await rest(14);
    expect(find.byType(ShareSurahScreen), findsOneWidget);
    await shot('surah_share0');
    await t.tap(find.text('فيديو'));
    await rest(10);
    await shot('surah_share1');
    await t.tap(find.text('صوت'));
    await rest(6);
    await shot('surah_share2');
    await t.tap(find.text('القارئ'));
    await rest(8);
    await shot('surah_reciter');
    BarRoutes.navKey.currentState!.pop();
    await rest(5);
    BarRoutes.navKey.currentState!.pop();
    await rest(5);

    // each row leads where it says
    await open(61);
    await t.tap(find.text('تفسير السورة').last);
    await rest(8);
    expect(find.byType(LibraryScreen), findsOneWidget);
    BarRoutes.navKey.currentState!.pop();
    await rest(5);
    await open(61);
    await up();
    await t.tap(find.text('سمِّع السورة من حفظك').last);
    await rest(8);
    expect(find.byType(TasmeeScreen), findsOneWidget);
    BarRoutes.navKey.currentState!.pop();
    await rest(5);
    await open(61);
    await up();
    await t.dragUntilVisible(find.text('كل أسباب النزول'), find.byType(ListView).last, const Offset(0, -260));
    await rest(3);
    await t.ensureVisible(find.text('كل أسباب النزول'));
    await rest(3);
    await t.tap(find.text('كل أسباب النزول'));
    await rest(8);
    expect(find.byType(AsbabScreen), findsOneWidget);
    await shot('surah_book');
    BarRoutes.navKey.currentState!.pop();
    await rest(5);

    // the ayah's own sheet stands on the same crystal
    showAyahSheet(BarRoutes.navKey.currentContext!, 262);
    await rest(12);
    expect(t.takeException(), isNull);
    await shot('surah_ayah');
    await up();
    expect(t.takeException(), isNull);
    await shot('surah_ayah2');
    BarRoutes.navKey.currentState!.pop();
    await rest(5);

    // a long surah with many reasons, and at night
    AppSettings.I.theme = ReadTheme.night;
    await rest(6);
    await open(2);
    await shot('surah_night');
    await up();
    await shot('surah_night2');
    BarRoutes.navKey.currentState!.pop();
    await rest(5);
    AppSettings.I.theme = ReadTheme.day;
    await rest(4);
    // the smallest screen
    t.view.physicalSize = const Size(320, 568) * 2;
    t.view.padding = const FakeViewPadding(top: 20 * 2);
    await rest(4);
    await open(4);
    expect(t.takeException(), isNull);
    await shot('surah_small');
    BarRoutes.navKey.currentState!.pop();
    await rest(3);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(minutes: 11));
    t.takeException();
  }, timeout: const Timeout(Duration(minutes: 6)));
}
