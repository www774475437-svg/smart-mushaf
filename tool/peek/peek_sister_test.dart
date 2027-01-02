// ignore_for_file: invalid_use_of_visible_for_testing_member
// «المقرأة» is one of the pages of «سمّع» (asked 2027-01-02): the big name and the section's top buttons, no way out
// at the top, its own three ways inside the page; and the bar of the section follows the developer's order.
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
import 'package:smart_mushaf/services/hifz_store.dart';
import 'package:smart_mushaf/ui/hifz_method.dart';
import 'package:smart_mushaf/services/day_store.dart';
import 'package:smart_mushaf/services/settings.dart';
import 'package:smart_mushaf/services/store.dart';
import 'package:smart_mushaf/ui/common.dart';
import 'package:smart_mushaf/ui/hifz.dart';
import 'package:smart_mushaf/ui/majlis.dart';
import 'package:smart_mushaf/ui/browse_kit.dart';
import 'package:smart_mushaf/services/majlis_store.dart';
import 'package:smart_mushaf/ui/hifz_plan.dart';
import 'package:smart_mushaf/ui/hifz_voice.dart';
import 'package:smart_mushaf/ui/memorize.dart';
import 'package:smart_mushaf/ui/quiz.dart';
import 'package:smart_mushaf/ui/search.dart';
import 'package:smart_mushaf/ui/voice_kit.dart';
import 'package:smart_mushaf/ui/tasmee.dart';
import 'package:smart_mushaf/ui/tasmee_modes.dart';

void main() {
  testWidgets('«المقرأة» among the pages of «سمّع»', (t) async {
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
      await HifzStore.I.load();
      Future<void> font(String f, List<String> l) async {
        final x = FontLoader(f);
        for (final p in l) {
          x.addFont(Future.value(ByteData.view(File(p).readAsBytesSync().buffer)));
        }
        await x.load();
      }

      await font('Tajawal', ['assets/fonts/Tajawal-Regular.ttf', 'assets/fonts/Tajawal-Bold.ttf']);
      await font('UthmanicHafs', ['assets/fonts/UthmanicHafs.ttf']);
      await AppFonts.init();
      if (File('assets/fonts/AmiriQuran.ttf').existsSync()) await font('AmiriQuran', ['assets/fonts/AmiriQuran.ttf']);
      final mi = File('/home/claude/sdk/flutter/bin/cache/dart-sdk/bin/resources/devtools/assets/fonts/MaterialIcons-Regular.otf');
      if (mi.existsSync()) await font('MaterialIcons', [mi.path]);
      final cfg = jsonDecode(File('.dart_tool/package_config.json').readAsStringSync()) as Map;
      for (final p in cfg['packages'] as List) {
        if ((p as Map)['name'] == 'cupertino_icons') await font('packages/cupertino_icons/CupertinoIcons', ['${Uri.parse(p['rootUri'] as String).toFilePath()}/assets/CupertinoIcons.ttf']);
      }
    });

    final bad = <String>[];
    void must(bool ok, String what) {
      if (!ok) bad.add(what);
    }

    final errs = <String>[];
    final old = FlutterError.onError;
    FlutterError.onError = (d) => errs.add(d.exceptionAsString().split('\n').take(2).join(' '));
    addTearDown(() => FlutterError.onError = old);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final key = GlobalKey();
    Future<void> shot(String name) => t.runAsync(() async {
          final img = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 1.2);
          final d = await img.toByteData(format: ui.ImageByteFormat.png);
          Directory('peek/sister').createSync(recursive: true);
          File('peek/sister/$name.png').writeAsBytesSync(d!.buffer.asUint8List());
        });
    Future<void> show(String name, Widget w, Size size, {bool dark = false}) async {
      t.view.physicalSize = size * 2;
      await t.pumpWidget(RepaintBoundary(
          key: key, child: MaterialApp(key: UniqueKey(), debugShowCheckedModeBanner: false, theme: buildTheme(dark), home: Directionality(textDirection: TextDirection.rtl, child: w))));
      for (var i = 0; i < 16; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 2)));
        await t.pump(const Duration(milliseconds: 60));
      }
      await shot(name);
    }

    Widget bar() => Scaffold(
        body: Align(alignment: Alignment.bottomCenter, child: Padding(padding: const EdgeInsets.only(bottom: 20), child: NavPill(selected: kTabHifz, onTap: (_) {}, onSearch: () {}))));

    Widget folded() => Scaffold(
        body: Align(
            alignment: Alignment.bottomCenter,
            child: Padding(padding: const EdgeInsets.only(bottom: 20), child: NavPill(selected: kTabHifz, collapsed: true, onSub: (i) => hifzTab.value = i, onTap: (_) {}, onSearch: () {}))));

    AppSettings.I.majIntro = true;
    majlisVisible.value = true;
    hifzOrder.value = const [0, 1, 2, 3];
    must(hifzPlaces == 4, 'four places: $hifzPlaces');
    Widget page() => Stack(children: [
          HifzScreen(onTab: (_) {}),
          Positioned(left: 50, right: 50, bottom: 30, child: HifzBar(onTap: (i) => hifzTab.value = i)),
        ]);
    double mark() {
      final p = t.widget<AnimatedPositionedDirectional>(find.descendant(of: find.byType(HifzBar), matching: find.byType(AnimatedPositionedDirectional)));
      return p.start! / p.width!;
    }

    hifzTab.value = 0;
    await show('recite', page(), const Size(393, 852));
    must(find.byType(MajlisScreen).evaluate().isEmpty, 'not made before it is opened');
    // a press on its place: the same page turns to it, nothing is pushed
    await t.tap(find.descendant(of: find.byType(HifzBar), matching: find.text('المقرأة')));
    for (var i = 0; i < 14; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 2)));
      await t.pump(const Duration(milliseconds: 60));
    }
    must(hifzTab.value == kHifzMajlis, 'tab ${hifzTab.value}');
    must((mark() - 3).abs() < 0.02, 'mark ${mark()}');
    must(find.byType(MajlisScreen).evaluate().length == 1, 'one page');
    must(find.byType(BackButton).evaluate().isEmpty && find.byTooltip('رجوع').evaluate().isEmpty, 'no way out at the top');
    must(find.byType(AppBar).evaluate().isEmpty, 'no bar of its own');
    must(find.descendant(of: find.byType(MajlisScreen), matching: find.byType(BigHead)).evaluate().length == 1, 'the big head');
    must(find.descendant(of: find.byType(MajlisScreen), matching: find.byType(HeadPane)).evaluate().isNotEmpty, 'the same top buttons');
    for (final w in ['الدروس العامة', 'تحقق من شهادة', 'حسابي', 'سمِّع على شيخ متقن']) {
      must(find.text(w).evaluate().isNotEmpty, 'in the page: $w');
    }
    await shot('majlis');
    await show('majlis_dark', page(), const Size(393, 852), dark: true);
    await show('majlis_small', page(), const Size(320, 700));
    await show('majlis_long', page(), const Size(393, 1700));
    // the top buttons stand where the sisters' stand
    final a = t.getRect(find.descendant(of: find.byType(MajlisScreen), matching: find.byType(HeadPane)).first);
    hifzTab.value = 2;
    await show('slips', page(), const Size(393, 1700));
    final panes = find.byType(HeadPane).hitTestable();
    must(panes.evaluate().isNotEmpty, 'the sister has its pane');
    if (panes.evaluate().isNotEmpty) {
      final b = t.getRect(panes.first);
      must((a.top - b.top).abs() < 0.6 && (a.left - b.left).abs() < 0.6 && (a.width - b.width).abs() < 0.6, 'panes apart: $a / $b');
    }

    // the developer's order: «المقرأة» second, «أخطائي» out of the bar
    hifzOrder.value = hifzOrderOf('0,3,1');
    must(hifzShown.join(',') == '0,3,1', 'shown ${hifzShown.join(',')}');
    hifzTab.value = 3;
    await show('order', page(), const Size(393, 852));
    must((mark() - 1).abs() < 0.02, 'mark in the order ${mark()}');
    must(find.descendant(of: find.byType(HifzBar), matching: find.text('أخطائي')).evaluate().isEmpty, 'the hidden place is out of the bar');
    // a page taken out of the bar is not opened from a place kept from before
    hifzTab.value = 2;
    await show('hidden_kept', page(), const Size(393, 852));
    must((mark() - 0).abs() < 0.02, 'mark falls to the first ${mark()}');
    // the order as it is read: unknown and repeated things dropped, «تسميع» put back
    must(hifzOrderOf('3,3,9,x,1').join(',') == '0,3,1', 'read ${hifzOrderOf('3,3,9,x,1')}');
    must(hifzOrderOf(null).join(',') == '0,1,2,3' && hifzOrderOf('').join(',') == '0,1,2,3', 'the first order');
    // while it is in the app's own bar it is not in this one
    hifzOrder.value = const [0, 1, 2, 3];
    barExtra.value = (true, true);
    must(hifzShown.join(',') == '0,1,2', 'in the app bar: ${hifzShown.join(',')}');
    hifzTab.value = 3;
    await show('in_app_bar', page(), const Size(393, 852));
    must(find.byType(MajlisScreen).hitTestable().evaluate().isEmpty, 'not shown here while it is in the app bar');
    barExtra.value = (false, true);
    hifzTab.value = 0;

    // the developer's page of the bars: the four places with their arrows, and the hidden one with its way back
    hifzOrder.value = hifzOrderOf('0,3,1');
    await show('bar_dev', const BarDevScreen(), const Size(393, 1500));
    must(find.text('شريط «سمّع»').evaluate().isNotEmpty && find.text('أظهرها').evaluate().length == 1, 'the order card');
    must(find.byTooltip('أخفِها من الشريط').evaluate().length == 2, 'تسميع is never hidden');
    await show('bar_dev_small_dark', const BarDevScreen(), const Size(320, 1600), dark: true);
    hifzOrder.value = const [0, 1, 2, 3];

    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 2));
    if (errs.isNotEmpty) bad.addAll(errs.toSet().map((e) => 'ERR $e'));
    expect(bad, isEmpty, reason: bad.join('\n'));
  });
}
