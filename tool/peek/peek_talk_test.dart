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
import 'package:smart_mushaf/services/ask.dart';
import 'package:smart_mushaf/services/settings.dart';
import 'package:smart_mushaf/services/store.dart';
import 'package:smart_mushaf/ui/ask.dart';
import 'package:smart_mushaf/ui/common.dart';

/// «اسأل تبيان» as a talk: the question rises to the head of the page and the keyboard goes down, what is being done
/// shows while the answer is on its way, the answer is written word after word with nothing moving over it, and the
/// square button stops it.
void main() {
  testWidgets('the talk writes its answers', (t) async {
    SharedPreferences.setMockInitialValues({'askName': 'أحمد', 'lang': 'ar'});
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
    });
    t.view.physicalSize = const Size(393, 852) * 2;
    t.view.devicePixelRatio = 2;
    t.view.padding = const FakeViewPadding(top: 59 * 2, bottom: 34 * 2);
    addTearDown(t.view.reset);
    final key = GlobalKey();
    var n = 0;
    Future<void> shot(String name) => t.runAsync(() async {
          final img = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 1);
          final d = await img.toByteData(format: ui.ImageByteFormat.png);
          Directory('peek/talk').createSync(recursive: true);
          File('peek/talk/${(n++).toString().padLeft(2, '0')}_$name.png').writeAsBytesSync(d!.buffer.asUint8List());
        });
    Future<void> go(int ms) async {
      for (var i = 0; i < ms; i += 20) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 2)));
        await t.pump(const Duration(milliseconds: 20));
        final e = t.takeException();
        if (e != null) fail('$e');
      }
    }

    final a = AskStore.I;
    await t.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(false), home: const Directionality(textDirection: TextDirection.rtl, child: AskScreen())),
    ));
    await go(600);
    await shot('hero');

    // the first question, a greeting: the app answers by itself
    await t.enterText(find.byType(TextField), 'السلام عليكم');
    t.view.viewInsets = const FakeViewPadding(bottom: 336 * 2);
    await go(200);
    await shot('typed');
    a.send('السلام عليكم');
    await go(60);
    t.view.viewInsets = FakeViewPadding.zero;
    await go(120);
    await shot('rising');
    expect(a.busy, isTrue);
    await go(400);
    await shot('dots');
    await go(160);
    expect(a.writing, isNotNull);
    await go(2600);
    expect(a.writing, isNull);
    await shot('greeted');

    // a word of the Quran, from the books inside the app: what is being opened shows while he waits
    a.send('معنى كلمة غاسق');
    await go(500);
    await shot('step');
    expect(a.busy, isTrue);
    expect(a.step, isNotEmpty);
    for (var i = 0; i < 60 && a.busy; i++) {
      await go(200);
    }
    await shot('word_in');
    // stopped while it is on its way: nothing comes after it but the app's own word
    await go(9000);
    await shot('word_whole');
    // nothing is written in the place of writing: the round button is the square that stops (with words in it, it sends them to wait)
    await t.enterText(find.byType(TextField), '');
    await go(60);
    a.send('ما معنى «ويل للمطففين»؟');
    await go(240);
    expect(a.busy, isTrue);
    await t.tap(find.byIcon(Sf.stop_rounded).hitTestable());
    await go(3000);
    expect(a.busy, isFalse);
    expect(a.msgs.last.text, 'أوقفتَ الجواب.');
    await shot('halted');

    // a long answer of the books, laid in by hand as one that came
    final long = 'كلمة «غِشَاوَة» في الآية [[2:7]]\n\nمعناها من «التبيان في تفسير غريب القرآن» لابن الهائم:\n${'الغشاوة الغطاء السابل على الشيء حتى لا يُرى ما وراءه. ' * 9}\n\n- **النقطة الأولى** في الجواب.\n- النقطة الثانية في الجواب.\n\nومعنى الآية من «التفسير الميسر»:\n${'طبع الله على قلوب هؤلاء وعلى سمعهم وجعل على أبصارهم غطاء. ' * 12}';
    a.msgs.add(AskMsg(true, 'معنى كلمة غشاوة', DateTime.now().millisecondsSinceEpoch + 5));
    final m = AskMsg(false, long, DateTime.now().millisecondsSinceEpoch + 6);
    a.layIn(m);
    await go(60);
    await shot('q2_a');
    await go(160);
    await shot('q2_b');
    await go(500);
    final q = find.text('معنى كلمة غشاوة');
    final top = t.getTopLeft(q).dy;
    await shot('w1');
    await go(1000);
    await shot('w2');
    expect((t.getTopLeft(q).dy - top).abs(), lessThan(0.6), reason: 'nothing moves while it is written');
    await go(2000);
    await shot('w3');
    expect((t.getTopLeft(q).dy - top).abs(), lessThan(0.6));
    await go(6500);
    expect(a.writing, isNull);
    await shot('whole');
    expect((t.getTopLeft(q).dy - top).abs(), lessThan(0.6));
    // the arrow leads to the end
    await t.tap(find.byIcon(Sf.arrow_downward_rounded).hitTestable());
    await go(700);
    await shot('end');
    // the keyboard comes up: the end of the answer stays over it
    for (var h = 0; h <= 336; h += 42) {
      t.view.viewInsets = FakeViewPadding(bottom: h * 2.0);
      await go(20);
    }
    await go(200);
    await shot('keyboard');
    t.view.viewInsets = FakeViewPadding.zero;
    await go(300);

    // stopped while it is being written: all of it is there at once
    a.msgs.add(AskMsg(true, 'مرة أخرى', DateTime.now().millisecondsSinceEpoch + 20));
    a.layIn(AskMsg(false, long, DateTime.now().millisecondsSinceEpoch + 21));
    await go(700);
    await shot('again');
    await t.tap(find.byIcon(Sf.stop_rounded).hitTestable());
    await go(100);
    expect(a.writing, isNull);
    await go(300);
    await shot('stopped');

    // the page opened again on the same talk: everything stands whole
    await t.pumpWidget(const SizedBox());
    await go(40);
    await t.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(true), home: const Directionality(textDirection: TextDirection.rtl, child: AskScreen())),
    ));
    await go(700);
    await shot('reopened');
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 30));
  });
}
