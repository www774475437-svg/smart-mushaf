// ignore_for_file: invalid_use_of_visible_for_testing_member
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide MaterialPageRoute;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_mushaf/data/layout.dart';
import 'package:smart_mushaf/data/quran.dart';
import 'package:smart_mushaf/services/settings.dart';
import 'package:smart_mushaf/services/store.dart';
import 'package:smart_mushaf/ui/books.dart';
import 'package:smart_mushaf/ui/common.dart';
import 'package:smart_mushaf/ui/glass_sheet.dart';
import 'package:smart_mushaf/ui/page_route.dart';
import 'package:smart_mushaf/ui/tasmee.dart';

/// The recitation page as the mushaf's own: its pages turn under the finger both ways, a touch in the middle hides
/// the bars and shows them, nothing covers the first line, and it is left by its cross alone. And the sheets: a pull
/// down takes them away in one move, from wherever they rest.
void main() {
  testWidgets('page after page: the summary counts down and goes if he goes on', (t) async {
    SharedPreferences.setMockInitialValues({'lang': 'ar', 'tasTourSeen': true, 'x_hint_tasmee_modes': 1});
    final bm = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    bm.allMessagesHandler = (channel, handler, message) {
      if (channel.startsWith('flutter/')) return handler != null ? handler(message) : bm.delegate.send(channel, message);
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
      for (final p in [525, 526, 527, 528]) {
        await MushafLayout.I.ensureFont(p);
      }
    });
    AppSettings.I.tasTourSeen = true;
    const size = Size(393, 852);
    t.view.physicalSize = size * 2;
    t.view.devicePixelRatio = 2;
    t.view.padding = const FakeViewPadding(top: 59 * 2, bottom: 34 * 2);
    addTearDown(t.view.reset);
    final key = GlobalKey();
    var n = 0;
    Future<void> shot(String name) => t.runAsync(() async {
          final img = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 1);
          final d = await img.toByteData(format: ui.ImageByteFormat.png);
          Directory('peek/onward').createSync(recursive: true);
          File('peek/onward/${(n++).toString().padLeft(2, '0')}_$name.png').writeAsBytesSync(d!.buffer.asUint8List());
        });
    Future<void> go(int ms) async {
      for (var i = 0; i < ms; i += 20) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 1)));
        await t.pump(const Duration(milliseconds: 20));
        final e = t.takeException();
        if (e != null && !'$e'.contains('ListTile background')) fail('$e');
      }
    }

    final nav = GlobalKey<NavigatorState>();
    await t.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(navigatorKey: nav, debugShowCheckedModeBanner: false, theme: buildTheme(false), home: const Directionality(textDirection: TextDirection.rtl, child: Scaffold(body: Text('الجذر')))),
    ));
    await go(100);
    // a page's words as they are said
    String said(int p) => [for (final g in QuranData.I.pageAyahs[p].map((a) => a is int ? a : (a as dynamic).g as int)) QuranData.I.ayahs[g].text].join(' ');
    List<String> w(int p) => said(p).split(' ').where((x) => x.trim().isNotEmpty).toList();
    Future<void> open(int p, {bool one = false}) async {
      TasmeeScreen.peekOn = true;
      nav.currentState!.push(MaterialPageRoute<void>(builder: (_) => TasmeeScreen(page: p, fromMushaf: !one, onePage: one)));
      await go(900);
    }
    Future<void> recite(int p, [int upto = 999]) async {
      final l = w(p);
      for (var i = 4; ; i += 4) {
        TasmeeScreen.peekHear!(l.take(i < upto ? i : upto).join(' '));
        await go(60);
        if (i >= l.length || i >= upto) break;
      }
    }
    Future<void> leave() async {
      while (nav.currentState!.canPop()) {
        nav.currentState!.pop();
        await go(500);
      }
      TasmeeScreen.peekOn = false;
      await go(1500);
    }

    // 1) he goes on: the summary stands three seconds and goes, and he is on the next page with his words counted
    AppSettings.I.tasNextSecs = 3; // the summary between pages is his to turn on; off from the start since 2027-01-01
    await open(526);
    await recite(526);
    await go(500);
    expect(find.text('ملخص التسميع'), findsOneWidget, reason: 'the summary comes at the end of the page');
    expect(find.text('ننتقل إلى الصفحة التالية إن واصلتَ القراءة'), findsOneWidget);
    expect(find.text('يمكنك تغييرها أو إيقافها من الإعدادات'), findsOneWidget);
    await shot('count');
    await recite(527, 8);
    expect(find.text('ملخص التسميع'), findsOneWidget, reason: 'not before its time');
    await go(3600);
    expect(find.text('ملخص التسميع'), findsNothing, reason: 'gone by itself');
    expect(find.text('تسميع صفحة 527'), findsOneWidget);
    await shot('next');
    // 2) the page after it too, by itself
    await recite(527);
    await go(500);
    expect(find.text('ملخص التسميع'), findsOneWidget);
    expect(find.textContaining('2 صفحات'), findsOneWidget, reason: 'the summary has the pages together');
    // 3) he stops: it stays
    await go(8000);
    expect(find.text('ملخص التسميع'), findsOneWidget, reason: 'stays when he does not go on');
    expect(find.text('أكمل القراءة من الصفحة التالية ليختفي الملخص'), findsOneWidget);
    await shot('stays');
    // and goes when he begins again
    await recite(528, 8);
    await go(900);
    expect(find.text('ملخص التسميع'), findsNothing);
    expect(find.text('تسميع صفحة 528'), findsOneWidget);
    await leave();

    // 4) «أعد الصفحة» brings back the page he finished, clean
    await open(526);
    await recite(526);
    await go(500);
    await t.tap(find.text('أعد الصفحة'));
    await go(1200);
    expect(find.text('تسميع صفحة 526'), findsOneWidget);
    expect(find.textContaining('صحيح 0'), findsOneWidget);
    await leave();

    // 5) one page asked for (the arena, the sheikh's page): no count, and it does not go on
    await open(526, one: true);
    await recite(526);
    await go(4500);
    // the end of what was asked: the result is a page of its own, not a sheet over the mushaf (asked 2027-01-01)
    expect(find.text('ملخص التسميع'), findsNothing);
    expect(find.text('نتيجة التسميع'), findsOneWidget);
    expect(find.text('يمكنك تغييرها أو إيقافها من الإعدادات'), findsNothing);
    expect(TasmeeScreen.lastDone, isTrue);
    await leave();

    // 6) turned off: as it was before
    AppSettings.I.tasAutoNext = false;
    await open(526);
    await recite(526);
    await go(4500);
    expect(find.text('ملخص التسميع'), findsNothing);
    expect(find.text('نتيجة التسميع'), findsOneWidget);
    expect(find.text('الصفحة التالية'), findsOneWidget, reason: 'the next page waits for his touch');
    await t.tap(find.text('الصفحة التالية'));
    await go(1200);
    expect(find.text('نتيجة التسميع'), findsNothing);
    expect(find.text('تسميع صفحة 527'), findsOneWidget, reason: 'and it opens');
    await leave();
    AppSettings.I.tasAutoNext = true;

    // 7) a minute of silence closes the microphone and the summary stays
    AppSettings.I.tasNextSecs = 10;
    await open(526);
    await recite(526);
    await go(300);
    expect(find.text('10'), findsWidgets);
    await go(71500);
    expect(find.text('توقف الاستماع لأنك لم تقرأ'), findsOneWidget);
    await leave();
  }, timeout: const Timeout(Duration(minutes: 5)));
}
