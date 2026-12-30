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
  testWidgets('the recitation turns like the mushaf, and sheets go in one move', (t) async {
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
          Directory('peek/turn').createSync(recursive: true);
          File('peek/turn/${(n++).toString().padLeft(2, '0')}_$name.png').writeAsBytesSync(d!.buffer.asUint8List());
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
    nav.currentState!.push(MaterialPageRoute<void>(builder: (_) => const TasmeeScreen(page: 526, fromMushaf: true)));
    await go(900);
    await shot('open');
    expect(find.text('تسميع صفحة 526'), findsOneWidget);
    // drawn to the right: the next page; to the left: back again
    await t.flingFrom(const Offset(120, 400), const Offset(180, 0), 900);
    await go(900);
    expect(find.text('تسميع صفحة 527'), findsOneWidget);
    await shot('next');
    await t.flingFrom(const Offset(280, 400), const Offset(-180, 0), 900);
    await go(900);
    expect(find.text('تسميع صفحة 526'), findsOneWidget);
    // from the very edge too: the page turns, and the recitation is not taken away
    await t.flingFrom(const Offset(389, 400), const Offset(-200, 0), 900);
    await go(900);
    expect(find.byType(TasmeeScreen), findsOneWidget);
    expect(find.text('تسميع صفحة 525'), findsOneWidget);
    await t.flingFrom(const Offset(4, 400), const Offset(200, 0), 900);
    await go(900);
    expect(find.text('تسميع صفحة 526'), findsOneWidget);
    // a touch in the middle hides the bars, another brings them back
    await t.tapAt(const Offset(200, 420));
    await go(700);
    await shot('hidden');
    expect(find.text('ذكّرني').hitTestable(), findsNothing);
    await t.tapAt(const Offset(200, 420));
    await go(700);
    expect(find.text('ذكّرني').hitTestable(), findsOneWidget);
    expect(find.byType(TasmeeScreen), findsOneWidget);
    // a word uncovered by «ذكّرني» is there again when he comes back to its page
    await t.tap(find.text('ذكّرني'));
    await t.pump();
    await t.tap(find.text('ذكّرني'));
    await go(300);
    expect(find.textContaining('خطأ 2'), findsOneWidget);
    await t.flingFrom(const Offset(120, 400), const Offset(180, 0), 900);
    await go(900);
    expect(find.textContaining('خطأ 0'), findsOneWidget);
    await t.flingFrom(const Offset(280, 400), const Offset(-180, 0), 900);
    await go(900);
    expect(find.textContaining('خطأ 2'), findsOneWidget);
    await shot('kept');
    await t.flingFrom(const Offset(120, 400), const Offset(180, 0), 900);
    await go(900);
    // left by the cross: the mushaf is told the page he ended at
    TasmeeScreen.left.value = null;
    await t.tap(find.byIcon(Sf.close_rounded).hitTestable().first);
    await go(600);
    expect(find.byType(TasmeeScreen), findsNothing);
    expect(TasmeeScreen.left.value, 527);
    await go(1200);

    // as it stands while he recites
    TasmeeScreen.peekOn = true;
    nav.currentState!.push(MaterialPageRoute<void>(builder: (_) => const TasmeeScreen(page: 526, fromMushaf: true)));
    await go(900);
    await shot('reciting');
    await go(5200);
    await shot('reciting_whole');
    expect(find.text('ذكّرني').hitTestable(), findsNothing);
    await t.tapAt(const Offset(200, 420));
    await go(700);
    expect(find.text('ذكّرني').hitTestable(), findsOneWidget);
    TasmeeScreen.peekOn = false;
    nav.currentState!.pop();
    await go(1200);

    // the sheets
    final c = nav.currentContext!;
    Future<List<double>> fall(Offset from, Offset by, double speed) async {
      final out = <double>[];
      await t.flingFrom(from, by, speed);
      for (var i = 0; i < 40; i++) {
        await t.pump(const Duration(milliseconds: 16));
        final f = find.byType(OneSheet);
        if (f.evaluate().isEmpty) break;
        out.add(t.getTopLeft(f).dy);
      }
      return out;
    }

    showRiwayaChoice(c);
    await go(700);
    expect(find.byType(OneSheet), findsOneWidget);
    await shot('riwaya');
    var tops = await fall(const Offset(200, 300), const Offset(0, 260), 1500);
    expect(find.byType(OneSheet), findsNothing, reason: 'one pull takes it away');
    debugPrint('fall ${tops.map((e) => e.round()).toList()}');
    showBookPicker(c);
    await go(700);
    await shot('books');
    tops = await fall(const Offset(200, 420), const Offset(0, 260), 1500);
    expect(find.byType(OneSheet), findsNothing);
    debugPrint('fall ${tops.map((e) => e.round()).toList()}');
    // a small pull lets it go back to its place
    showRiwayaChoice(c);
    await go(700);
    final before = t.getTopLeft(find.byType(OneSheet)).dy;
    final g = await t.startGesture(const Offset(200, 300));
    for (var i = 0; i < 10; i++) {
      await g.moveBy(const Offset(0, 8));
      await t.pump(const Duration(milliseconds: 40));
    }
    await t.pump(const Duration(milliseconds: 300));
    await g.up();
    await go(900);
    expect(find.byType(OneSheet), findsOneWidget);
    expect((t.getTopLeft(find.byType(OneSheet)).dy - before).abs(), lessThan(1));
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 60));
  });
}
